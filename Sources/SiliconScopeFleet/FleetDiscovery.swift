//
//  File:      FleetDiscovery.swift
//  Created:   2026-07-21
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Finds the machines and hands FleetPoller an https HTTPFleetSource for each. Browses
//             "_sscope-agent._tcp" on the LAN and resolves each service to host:port — no hardcoded
//             IP/port — and folds in the addresses the user added (FleetManualStore: Tailscale / VPN /
//             cloud, which mDNS can't reach). One source per machine, whichever address it is asked at
//             (FleetAddress). Security is the same for all: the stored bearer token and TOFU cert pin
//             (keyed by name) are injected on every (re)build, and the first-seen cert is remembered
//             via onObservedFingerprint.
//  Notes:     iOS, and macOS 15+, gate local-network access behind a privacy prompt; each app declares
//             NSLocalNetworkUsageDescription + NSBonjourServices (the Mac's are in package.sh, the
//             iPhone's in ios/project.yml). Resolution forces IPv4 (see resolve()) because Bonjour
//             otherwise yields a zone-less IPv6 link-local that URLSession can't route. NWBrowser
//             doesn't reliably deliver TXT, so we don't rely on it — the cert pin is learned on first
//             connect (TOFU) rather than read from a TXT record.
//             Each machine is resolved on its own, with a limit, and tried again while it stays
//             advertised. (Up to v4.9.7 they were resolved one after another without a limit, so one
//             machine that was off but still advertised kept all the others out of the list.)
//             An address found here can go stale while the machine stays advertised (a new DHCP lease, the
//             cable between a phone and a Mac unplugged), so one that doesn't answer is looked up again.
//
import Foundation
import Network
import dnssd

@MainActor
final class FleetDiscovery {
    private let serviceType: String
    private let remembers: Bool
    private let resolveLimit: TimeInterval
    private let retryDelay: TimeInterval
    private let onChange: ([any FleetSource]) -> Void
    private let onBlocked: (Bool) -> Void

    private var browser: NWBrowser?
    private var path: NWPathMonitor?
    private var advertised: [String: NWEndpoint] = [:]    // instance name → its service on this network now
    private var resolved: [String: FleetAddress] = [:]    // instance name → its address here
    private var doubted: Set<String> = []                 // resolved, but no longer found there
    private var resolving: [String: Task<Void, Never>] = [:]
    /// This Mac's own Bonjour name — skipped in discovery since it's already listed as "This Mac"
    /// (when share mode is on, the local agent would otherwise self-discover as a duplicate).
    /// Empty on iOS: a phone runs no agent, so there is nothing of its own to skip.
    #if os(macOS)
    private static let localComputerName = Host.current().localizedName ?? ""
    #else
    private static let localComputerName = ""
    #endif

    /// Set while a `tokenLoaded` rebuild is already scheduled, so a burst of token reads coalesces
    /// into one emit rather than one per machine.
    private var rebuildScheduled = false

    /// `remembers`: keep listing a paired machine when it isn't advertised here, at the address it
    /// reported on Tailscale or last had on this network (FleetRememberedStore). `onBlocked` says whether the system refuses local-network access.
    init(serviceType: String = "_sscope-agent._tcp", remembers: Bool = false,
         resolveLimit: TimeInterval = 5, retryDelay: TimeInterval = 2,
         onBlocked: @escaping (Bool) -> Void = { _ in },
         onChange: @escaping ([any FleetSource]) -> Void) {
        self.serviceType = serviceType
        self.remembers = remembers
        self.resolveLimit = resolveLimit
        self.retryDelay = retryDelay
        self.onBlocked = onBlocked
        self.onChange = onChange
        // A token now arrives asynchronously (FleetPairingStore reads the Keychain off the main
        // thread so it can never stall the UI or the launch). Rebuild when one lands, the same way
        // the TOFU fingerprint already triggers a rebuild on first connect.
        // Not removed: this object is owned by the app-lifetime FleetPoller, and the block holds
        // `self` weakly, so there is neither a cycle nor a dangling observer to clean up.
        NotificationCenter.default.addObserver(
            forName: FleetPairingStore.tokenLoaded, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !self.rebuildScheduled else { return }
                self.rebuildScheduled = true
                Task { @MainActor [weak self] in
                    self?.rebuildScheduled = false
                    self?.rebuild()
                }
            }
        }
    }

    func start() {
        guard browser == nil else { return }
        let params = NWParameters()
        params.includePeerToPeer = false
        let b = NWBrowser(for: .bonjour(type: serviceType, domain: "local."), using: params)
        // Both handlers run on the main queue (`start` below), so they are on the main actor.
        b.browseResultsChangedHandler = { [weak self] results, _ in
            MainActor.assumeIsolated { self?.handle(results) }
        }
        b.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed(let e):  NSLog("[Fleet] browser failed: \(e)")
            case .waiting(let e): NSLog("[Fleet] browser waiting: \(e)")
            default: break
            }
            MainActor.assumeIsolated { self?.onBlocked(Self.isBlocked(state)) }
        }
        b.start(queue: .main)
        browser = b
        if remembers { watchNetwork() }
        emit()   // surface known addresses immediately, before any mDNS result arrives
    }

    /// Which address is best depends on whether Tailscale is up, so choose again when this device's
    /// network changes: leaving the Wi-Fi, or Tailscale connecting after the app was opened.
    private func watchNetwork() {
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                for name in self.advertised.keys { self.startResolving(name) }
                self.rebuild()
            }
        }
        monitor.start(queue: .main)
        path = monitor
    }

    /// Stops browsing and forgets what was found: by the next `start` this device may be on another
    /// network, where an address from this one leads nowhere or to someone else's machine.
    func stop() {
        browser?.cancel()
        browser = nil
        path?.cancel()
        path = nil
        for task in resolving.values { task.cancel() }
        resolving = [:]
        advertised = [:]
        resolved = [:]
        doubted = []
    }

    /// The user refused local-network access, or hasn't answered the prompt yet: the browser waits
    /// with a policy error instead of ever producing results.
    private static func isBlocked(_ state: NWBrowser.State) -> Bool {
        if case .waiting(.dns(let code)) = state { return Int(code) == kDNSServiceErr_PolicyDenied }
        return false
    }

    /// Re-emit sources from what is known, re-reading token + pin. Call after pairing/TOFU changes.
    func rebuild() { emit() }

    /// Whether a machine of this name is advertised on this network now.
    func isAdvertised(_ name: String) -> Bool { advertised[name] != nil }

    /// Whether no machine at all is advertised here: most likely this isn't the network they are on.
    var findsNothingHere: Bool { advertised.isEmpty }

    /// The host a machine of this name has on this network now.
    func hostHere(_ name: String) -> String? { resolved[name]?.host }

    private func handle(_ results: Set<NWBrowser.Result>) {
        var endpoints: [String: NWEndpoint] = [:]
        for r in results {
            guard case let .service(name, _, _, _) = r.endpoint else { continue }
            if name == Self.localComputerName { continue }   // skip ourselves; This Mac is already listed
            endpoints[name] = r.endpoint
        }
        advertised = endpoints
        for (name, task) in resolving where endpoints[name] == nil {
            task.cancel()
            resolving[name] = nil
        }
        resolved = resolved.filter { endpoints[$0.key] != nil }
        doubted = doubted.filter { endpoints[$0] != nil }
        for name in endpoints.keys where resolved[name] == nil && resolving[name] == nil { startResolving(name) }
        emit()
    }

    /// A machine was asked at `host` and didn't answer. If that is where it was found here, look it up
    /// again: it may have moved. It keeps being asked there until something better is known.
    func didNotAnswer(_ name: String, at host: String) {
        guard resolving[name] == nil, hostHere(name) == host else { return }
        startResolving(name)
    }

    private func startResolving(_ name: String) {
        guard let endpoint = advertised[name] else { return }
        resolving[name]?.cancel()
        resolving[name] = Task { [weak self] in await self?.keepResolving(name, endpoint) }
    }

    /// Resolve one machine, trying again until it answers or is no longer advertised. Soon at first,
    /// as what failed is usually one lost packet, then ever more rarely, up to every five minutes: a
    /// machine that is off may stay advertised for hours, and the Mac app runs all day.
    private func keepResolving(_ name: String, _ endpoint: NWEndpoint) async {
        var delay = retryDelay
        while !Task.isCancelled {
            let found = await Self.resolve(endpoint, within: resolveLimit)
            guard !Task.isCancelled else { return }   // `resolving[name]` may already be another task
            if let (host, port) = found {
                let address = FleetAddress(name: name, host: host, port: port)
                let changed = resolved[name] != address || doubted.contains(name)
                resolving[name] = nil
                resolved[name] = address
                doubted.remove(name)
                if changed { emit() }
                return
            }
            if resolved[name] != nil, doubted.insert(name).inserted { emit() }
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            delay = min(delay * 2, 300)
        }
    }

    /// Build one https FleetSource per machine, injecting the stored token + TOFU pin each time and
    /// wiring the first-connect cert callback.
    private func emit() {
        let hidden = Set(FleetHiddenStore.all())
        if remembers {
            for a in resolved.values where !hidden.contains(a.name) && !Self.isLinkLocal(a.host)
                && FleetPairingStore.token(for: a.name) != nil {
                FleetRememberedStore.lan.set(ManualEndpoint(name: a.name, host: a.host, port: a.port))
            }
        }
        // One that isn't found where it was ranks below any other address it has, and is still better than
        // none: a machine that was switched off stays on the list, as "No response".
        let found = resolved.values.filter { !doubted.contains($0.name) }
        let stale = resolved.values.filter { doubted.contains($0.name) }
            .map { ManualEndpoint(name: $0.name, host: $0.host, port: $0.port) }
        let addresses = FleetAddress.list(discovered: found, added: FleetManualStore.all(),
                                          reported: remembers ? FleetRememberedStore.tailnet.all() : [],
                                          remembered: stale + (remembers ? FleetRememberedStore.lan.all() : []),
                                          hidden: hidden, tailnetIsUp: remembers && Tailnet.isUp)
        onChange(addresses.compactMap { source(for: $0) })
    }

    /// An address on a cable or an unconfigured network: good while it lasts, never worth remembering.
    private static func isLinkLocal(_ host: String) -> Bool { host.hasPrefix("169.254.") }

    /// The https source for one machine. Its name is its id, its label and its security key, so it
    /// stays the same machine, with its history, when its address changes.
    private func source(for a: FleetAddress) -> (any FleetSource)? {
        let host = (a.host.contains(":") && !a.host.hasPrefix("[")) ? "[\(a.host)]" : a.host   // bracket bare IPv6
        guard let url = URL(string: "https://\(host):\(a.port)/metrics") else { return nil }
        let name = a.name
        return HTTPFleetSource(
            id: name, label: name, endpoint: url,
            token: FleetPairingStore.token(for: name),
            pinnedFingerprint: FleetPairingStore.fingerprint(for: name),
            onObservedFingerprint: { [weak self] fp in
                Task { @MainActor in
                    FleetPairingStore.setFingerprint(fp, for: name)
                    self?.rebuild()   // re-emit so the pin is enforced from now on
                }
            }
        )
    }

    /// Resolve a Bonjour service endpoint to a concrete host:port by briefly connecting to it
    /// (connecting forces resolution) and reading the resolved remote endpoint.
    ///
    /// Gives up after `seconds`. A machine that is off can still be advertised (a cached record, or a
    /// Bonjour sleep proxy answering for a sleeping Mac), and connecting to it never ends by itself:
    /// the connection stays in `.preparing` and reports nothing.
    private static func resolve(_ endpoint: NWEndpoint, within seconds: TimeInterval) async -> (String, Int)? {
        // Force IPv4. Bonjour resolution otherwise tends to yield an IPv6 link-local address
        // (fe80::…) whose zone id (%enN) is absent from the resolved endpoint, so URLSession can't
        // route to it and fails immediately with ENETDOWN/-1009. Fleet machines on a LAN are always
        // reachable over IPv4, so pinning the address family gives a stable, connectable host.
        let params = NWParameters.tcp
        if let ip = params.defaultProtocolStack.internetProtocol as? NWProtocolIP.Options {
            ip.version = .v4
        }
        let conn = NWConnection(to: endpoint, using: params)
        let result: (String, Int)? = await withCheckedContinuation { cont in
            let once = ResumeOnce(cont)
            conn.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    if case let .hostPort(host, port) = conn.currentPath?.remoteEndpoint {
                        var h = "\(host)"
                        if let pct = h.firstIndex(of: "%") { h = String(h[..<pct]) }  // strip %interface zone
                        once.resume((h, Int(port.rawValue)))
                    } else {
                        once.resume(nil)
                    }
                case .failed, .cancelled:
                    once.resume(nil)
                default:
                    break
                }
            }
            conn.start(queue: .global())
            DispatchQueue.global().asyncAfter(deadline: .now() + seconds) { once.resume(nil) }
        }
        conn.cancel()
        return result
    }

    /// Resumes a checked continuation at most once, safely across the connection's callback queue.
    private final class ResumeOnce: @unchecked Sendable {
        private var cont: CheckedContinuation<(String, Int)?, Never>?
        private let lock = NSLock()
        init(_ cont: CheckedContinuation<(String, Int)?, Never>) { self.cont = cont }
        func resume(_ value: (String, Int)?) {
            lock.lock(); defer { lock.unlock() }
            cont?.resume(returning: value)
            cont = nil
        }
    }
}
