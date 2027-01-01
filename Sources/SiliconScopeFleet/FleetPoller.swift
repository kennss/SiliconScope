//
//  File:      FleetPoller.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The fleet aggregator behind both viewers: owns mDNS discovery (FleetDiscovery), holds
//             the set of machines, and polls each on an interval for its latest MachineMetrics. It
//             consumes the source-agnostic MachineMetrics boundary, so the transport is swappable
//             without touching this or any view.
//  Notes:     No UI framework and no observation here: `@Observable` needs iOS 17 and the iPhone app
//             runs on iOS 15, so this reports through `onChange` and each app wraps it in what its
//             views observe (the Mac's is FleetMonitor).
//             Sources are DYNAMIC — discovery adds/removes them as agents appear/vanish, preserving
//             a machine's last metrics across a source refresh. `fetch()` is a nonisolated async
//             function, so it runs OFF the main actor and no transport stalls the UI.
//             One clock asks every machine at once, so answers land together and the views redraw
//             once, but no machine waits for another: a silent one is still being asked when the next
//             tick comes, and that tick skips only it. (Up to v4.9.7 a tick waited for every answer,
//             so one dead machine slowed all the others to its 6 s timeout.)
//             Polling runs only while `watching`, the same rule the local monitor follows (#13):
//             with no view showing fleet data it costs the agents nothing (#71). Discovery keeps
//             running — it is local mDNS and cheap, and keeps the list ready for when the view
//             returns. On resume each history gets a gap sample, so a chart doesn't join two readings
//             an hour apart as if adjacent.
//             Each GPU has its own trace, keyed by FleetGPU.historyKey (its UUID when the agent sends
//             one): a box with several cards charts each, and a card missing from a sample is a gap.
//
import Foundation

@MainActor
public final class FleetPoller {
    /// Which of the poller's values changed.
    public enum Change: Sendable { case entries, history, local, localNetworkBlocked }

    /// Called on the main actor after each change.
    public var onChange: ((Change) -> Void)?

    public private(set) var entries: [FleetEntry] = []
    public private(set) var history: [String: [FleetSample]] = [:]   // machine id → rolling samples

    // This Mac — always the first tile in the Fleet overview (before any remote agent). Sampled
    // locally each tick from `localProvider` (the app wires it to the live monitor), so it's on the
    // same cadence and history shape as remote agents. Unset in the iPhone app.
    public private(set) var localMetrics: MachineMetrics?
    public private(set) var localHistory: [FleetSample] = []
    public var localProvider: (() -> MachineMetrics?)?

    /// Whether the system refuses this app the local network, so no machine on it can be found.
    public private(set) var localNetworkBlocked = false

    /// Seconds between ticks. A change takes effect at once, not after a wait of the old length.
    public var interval: TimeInterval {
        didSet { if interval != oldValue, ticker != nil { startTicking() } }
    }

    /// As many samples as a dashboard draws of this Mac: 7.5 min at 3 s.
    private static let historyLimit = MetricsEngine.History.capacity
    private static let lastSeenSaveInterval: TimeInterval = 60

    private let now: () -> Date
    private let lastSeenStore: FleetLastSeenStore
    private let orderStore: FleetOrderStore
    private let remembersMachines: Bool
    private var lastSeenSaved: [String: Date] = [:]          // pairing key → the time last written
    private var sampleSeq = 0
    private var ticker: Task<Void, Never>?
    private var inFlight: [String: Task<Void, Never>] = [:]  // machine id → the poll it hasn't answered
    private var discovery: FleetDiscovery?

    /// `remembersMachines`: list a paired machine when it isn't advertised here, at the Tailscale
    /// address it reported or else its last one on the LAN — for a viewer that is opened for a moment and carried away from the network.
    public init(interval: TimeInterval = 3, lastSeenStore: FleetLastSeenStore = FleetLastSeenStore(),
                orderStore: FleetOrderStore = FleetOrderStore(), remembersMachines: Bool = false, now: @escaping () -> Date = { Date() }) {
        self.interval = interval
        self.lastSeenStore = lastSeenStore
        self.orderStore = orderStore
        self.remembersMachines = remembersMachines
        self.now = now
    }

    // MARK: - Running

    /// Whether anyone can see fleet data. Off → no poll runs and every agent connection is closed;
    /// on → a gap in each chart, then an immediate poll.
    public var watching = false {
        didSet {
            guard watching != oldValue else { return }
            if watching { resume() } else { pause() }
        }
    }

    public func start() {
        if discovery == nil {
            discovery = FleetDiscovery(
                remembers: remembersMachines,
                onBlocked: { [weak self] in self?.setLocalNetworkBlocked($0) },
                onChange: { [weak self] in self?.setSources($0) })
        }
        discovery?.start()
    }

    private func setLocalNetworkBlocked(_ blocked: Bool) {
        guard blocked != localNetworkBlocked else { return }
        localNetworkBlocked = blocked
        onChange?(.localNetworkBlocked)
    }

    public func stop() {
        discovery?.stop()
        watching = false
    }

    private func resume() {
        let at = now()
        for i in entries.indices { entries[i].resumed(at: at, interval: interval) }
        for id in Array(history.keys) { markGap(id) }
        if let last = localHistory.last, !last.isGap { localHistory.append(.gap(id: nextSampleID(), at: at)) }
        onChange?(.entries)
        onChange?(.history)
        onChange?(.local)
        startTicking()
    }

    private func startTicking() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                self?.tick()
                let seconds = self?.interval ?? 3
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            }
        }
    }

    private func pause() {
        ticker?.cancel()
        ticker = nil
        for poll in inFlight.values { poll.cancel() }
        inFlight = [:]
        for entry in entries where entry.status == .live { saveLastSeen(entry) }
        FleetSessionPool.shared.closeAll()
    }

    private func tick() {
        for entry in entries where inFlight[entry.id] == nil { poll(entry) }
        sampleLocal()
    }

    /// Ask one machine now, dropping whatever it was still being asked.
    private func poll(_ entry: FleetEntry) {
        let id = entry.id, source = entry.source
        inFlight[id]?.cancel()
        inFlight[id] = Task { [weak self] in
            let result: Result<MachineMetrics, any Error>
            do { result = .success(try await source.fetch()) } catch { result = .failure(error) }
            // Cancelled means superseded or no longer watched: its answer is about a question
            // nobody is asking, and `inFlight` already belongs to someone else.
            guard !Task.isCancelled, let self else { return }
            self.inFlight[id] = nil
            self.apply(result, to: id)
        }
    }

    private func apply(_ result: Result<MachineMetrics, any Error>, to id: String) {
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        let at = now()
        var entry = entries[i]
        let hadReadings = entry.metrics != nil
        var historyChanged = false
        switch result {
        case .success(let m):
            entry.received(m, at: at)
            appendHistory(id: id, .init(id: nextSampleID(), at: at, m))
            historyChanged = true
            if at.timeIntervalSince(lastSeenSaved[entry.pairingKey] ?? .distantPast) >= Self.lastSeenSaveInterval {
                saveLastSeen(entry)
            }
        case .failure(let e):
            entry.failed(e, at: at, interval: interval)
            if hadReadings, entry.metrics == nil {
                markGap(id)
                historyChanged = true
                saveLastSeen(entry)
            }
            lookAgain(for: entry, after: e)
        }
        // Sorted here because a machine's hostname arrives with its first answer, and the list is
        // ordered by the name on screen.
        var updated = entries
        updated[i] = entry
        entries = sorted(updated)
        onChange?(.entries)
        if historyChanged { onChange?(.history) }
        if case .success(let m) = result, learnTailnetAddress(m.tailnetAddress, name: entry.pairingKey) {
            discovery?.rebuild()
        }
    }

    /// Nothing, or a stranger, answered at a machine's address on this network: it may have moved.
    private func lookAgain(for entry: FleetEntry, after error: any Error) {
        switch error as? FleetFetchError {
        case .httpFailed, .certMismatch:
            guard let host = (entry.source as? HTTPFleetSource)?.endpoint.host else { return }
            discovery?.didNotAnswer(entry.pairingKey, at: host)
        default:
            return   // it answered: unpaired, or something we can't read
        }
    }

    /// Keep the Tailscale address a machine gives for itself, for when this device is away from its network, and say
    /// whether it is new. One that no longer gives any keeps the last: nothing better is known, and a wrong one
    /// costs nothing (the certificate is checked before the token is sent).
    @discardableResult
    private func learnTailnetAddress(_ address: String?, name: String) -> Bool {
        guard remembersMachines, let at = address.flatMap(Tailnet.endpoint) else { return false }
        return FleetRememberedStore.tailnet.set(ManualEndpoint(name: name, host: at.host, port: at.port))
    }

    // MARK: - Machines

    /// Replace the source set (from discovery), keeping what is known about machines that persist.
    func setSources(_ sources: [any FleetSource]) {
        let known = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var askNow: Set<String> = []
        entries = sorted(sources.map { source in
            guard var entry = known[source.id] else {
                askNow.insert(source.id)
                markGap(source.id)   // back after an absence: its chart must not join up across it
                return FleetEntry(source: source, lastSeen: lastSeenStore.lastSeen(for: source.label),
                                  hostname: lastSeenStore.hostname(for: source.label))
            }
            if Self.asksDifferently(entry.source, source) { askNow.insert(source.id) }
            entry.source = source
            return entry
        })
        for (id, poll) in inFlight where !entries.contains(where: { $0.id == id }) {
            poll.cancel()
            inFlight[id] = nil
        }
        onChange?(.entries)
        guard watching else { return }   // it waits for the view to come back
        FleetSessionPool.shared.retainOnly(sources.compactMap { $0 as? HTTPFleetSource })
        for entry in entries where askNow.contains(entry.id) { poll(entry) }
    }

    /// Whether a rebuilt source would get a different answer, so a poll in flight is out of date: a
    /// token that has just been read or entered, or a new address. A newly learned certificate pin
    /// is not one — the poll that learned it is the one about to answer.
    static func asksDifferently(_ old: any FleetSource, _ new: any FleetSource) -> Bool {
        guard let old = old as? HTTPFleetSource, let new = new as? HTTPFleetSource else { return false }
        return old.token != new.token || old.endpoint != new.endpoint
    }

    /// In the order the user gave them; one without a place comes after those, by the name on screen. The id settles
    /// equal names, so two of them can't trade places.
    private func sorted(_ list: [FleetEntry]) -> [FleetEntry] {
        let places = Dictionary(zip(orderStore.names, 0...), uniquingKeysWith: { first, _ in first })
        return list.sorted {
            let (a, b) = (places[$0.pairingKey] ?? .max, places[$1.pairingKey] ?? .max)
            if a != b { return a < b }
            let order = $0.displayName.localizedCaseInsensitiveCompare($1.displayName)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }
    }

    /// Keep the machines in this order, on this device only. The Mac app doesn't offer it.
    public func arrange(_ machines: [FleetEntry]) {
        orderStore.arrange(machines.map(\.pairingKey))
        entries = sorted(entries)
        onChange?(.entries)
    }

    /// Give a machine a name of your own, or pass nil/blank to go back to the one it reports.
    /// Stored against the pairing key, so the token and the pinned certificate are untouched.
    public func rename(_ nickname: String?, forPairingKey key: String) {
        FleetNicknameStore.setNickname(nickname, for: key)
        entries = sorted(entries)
        onChange?(.entries)
    }

    /// Store a machine's pairing token; its source is rebuilt with it and asked at once.
    public func pair(name: String, token: String) {
        FleetPairingStore.setToken(token, for: name)
        discovery?.rebuild()
    }

    /// Forget a machine's pairing token (it reverts to "pairing required").
    public func unpair(name: String) {
        FleetPairingStore.removeToken(for: name)
        // Drop the last snapshot too. Without this the machine keeps displaying the readings it
        // had a moment ago — numbers we are no longer entitled to fetch — until the next poll
        // happens to fail.
        FleetRememberedStore.forget(name: name)   // only paired machines are remembered
        for i in entries.indices where entries[i].pairingKey == name { entries[i].forgotten() }
        onChange?(.entries)
        discovery?.rebuild()
    }

    /// Add an endpoint by address (Tailscale / VPN / cloud, which mDNS can't reach). It appears
    /// alongside discovered machines and pairs the same way (token + TOFU).
    public func addManual(name: String, host: String, port: Int) {
        FleetManualStore.add(ManualEndpoint(name: name, host: host, port: port))
        discovery?.rebuild()
    }

    /// Apply a pairing link from an agent installer: store its token under the machine's own name, so
    /// a machine already found by mDNS pairs on the spot. The link's address is kept too, unless it is
    /// just the one the machine has here: a Tailscale address entered at home is what reaches it from
    /// elsewhere. Adding a machine also undoes an earlier removal.
    public func applyPairingLink(_ link: PairingLink) {
        FleetPairingStore.setToken(link.token, for: link.name)
        FleetHiddenStore.unhide(link.name)
        if discovery?.hostHere(link.name) != link.host {
            FleetManualStore.add(ManualEndpoint(name: link.name, host: link.host, port: link.port))
        }
        learnTailnetAddress(link.tailnetAddress, name: link.name)
        discovery?.rebuild()
    }

    /// Take a machine off the list and forget its address, token and certificate pin, so adding it
    /// again starts clean. One found on the LAN keeps advertising itself, so for those this also
    /// records "don't list it" — reversible via `restoreHidden`, see FleetHiddenStore.
    public func remove(name: String) {
        if discovery?.isAdvertised(name) == true || FleetRememberedStore.lan.all().contains(where: { $0.name == name }) {
            FleetHiddenStore.hide(name)
        }
        FleetManualStore.remove(name: name)
        FleetRememberedStore.forget(name: name)
        orderStore.remove(name)
        forget(name)
        history[name] = nil
        onChange?(.history)
        discovery?.rebuild()
    }

    private func forget(_ name: String) {
        FleetPairingStore.removeToken(for: name)
        FleetPairingStore.removeFingerprint(for: name)
        lastSeenStore.remove(for: name)
        lastSeenSaved[name] = nil
    }

    /// Whether this machine isn't answering and only Tailscale would reach it: it is asked at a tailnet
    /// address, or it has one and no machine at all is found on this network.
    public func waitsForTailnet(_ entry: FleetEntry) -> Bool {
        guard entry.status != .live else { return false }
        if let host = (entry.source as? HTTPFleetSource)?.endpoint.host, Tailnet.contains(host) { return true }
        return entry.status == .noResponse && discovery?.findsNothingHere == true
            && FleetRememberedStore.tailnet.all().contains { $0.name == entry.pairingKey }
    }

    /// Machines currently hidden from the list, so the UI can offer them back.
    public var hiddenMachines: [String] { FleetHiddenStore.all() }

    public func restoreHidden(_ name: String) {
        FleetHiddenStore.unhide(name)
        discovery?.rebuild()
    }

    public func restoreAllHidden() {
        FleetHiddenStore.unhideAll()
        discovery?.rebuild()
    }

    private func saveLastSeen(_ entry: FleetEntry) {
        guard let seen = entry.lastSeen else { return }
        lastSeenStore.set(seen, hostname: entry.hostname, for: entry.pairingKey)
        lastSeenSaved[entry.pairingKey] = seen
    }

    // MARK: - History

    private func nextSampleID() -> Int {
        sampleSeq += 1
        return sampleSeq
    }

    private func appendHistory(id: String, _ sample: FleetSample) {
        Self.append(sample, to: &history[id, default: []])
    }

    private static func append(_ sample: FleetSample, to buffer: inout [FleetSample]) {
        buffer.append(sample)
        if buffer.count > historyLimit { buffer.removeFirst(buffer.count - historyLimit) }
    }

    /// Break a machine's history where its readings stopped, unless it already ends in a break.
    private func markGap(_ id: String) {
        guard let last = history[id]?.last, !last.isGap else { return }
        appendHistory(id: id, .gap(id: nextSampleID(), at: now()))
    }

    /// Sample This Mac from the live monitor (via localProvider) into localMetrics/localHistory.
    private func sampleLocal() {
        guard let m = localProvider?() else { return }
        localMetrics = m
        Self.append(.init(id: nextSampleID(), at: now(), m), to: &localHistory)
        onChange?(.local)
    }
}
