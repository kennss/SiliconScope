//
//  File:      FleetEntry.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  One machine as a viewer holds it: where it is fetched from, its latest readings, and
//             its status — the one place that decides whether a machine is live, silent, unpaired or
//             refusing. The Mac app and the iPhone app both read it, so they can't disagree. Also the
//             rolling-history sample the charts are drawn from.
//  Notes:     `metrics` is non-nil only while the readings may be shown as current. A machine that
//             stops answering keeps them for `FleetEntry.grace(interval:)` seconds (one dropped poll is not an
//             outage) and then loses them: an instrument may not keep showing a value it can no longer
//             read. Status changes happen only in `received`, `failed`, `forgotten` and `resumed`, and
//             each takes the time as an argument, so the rules are testable without waiting.
//
import Foundation

/// What a viewer may say about a machine right now.
public enum FleetStatus: Sendable, Equatable {
    /// Waiting for an answer: never asked yet, or asked again after polling was paused.
    case connecting
    /// Answering. The readings are at most `FleetEntry.grace(interval:)` old.
    case live
    /// Not answering.
    case noResponse
    /// It answered 401: it needs this viewer to have its token.
    case pairingRequired
    /// Its TLS certificate is not the pinned one: the agent was reinstalled, or something is
    /// answering in its place. Never accepted automatically.
    case certificateChanged
}

public struct FleetEntry: Identifiable, Sendable {
    /// How long after its last answer a machine's readings still count as current, when it is asked
    /// every `interval` seconds: until the next poll has had time to time out (6 s) and then some, so one
    /// lost request does not blank a working machine.
    public static func grace(interval: TimeInterval) -> TimeInterval { interval + 12 }

    public internal(set) var source: any FleetSource
    public var id: String { source.id }
    public private(set) var status: FleetStatus = .connecting
    public private(set) var metrics: MachineMetrics?
    /// When it last answered. Survives a launch through FleetLastSeenStore.
    public private(set) var lastSeen: Date?
    /// The transport's own words for the last failure, for diagnosis.
    public private(set) var error: String?
    /// Kept apart from `metrics`, so a machine keeps its name and its place in the list when its
    /// readings are dropped.
    private(set) var hostname: String?

    public init(source: any FleetSource, lastSeen: Date? = nil, hostname: String? = nil) {
        self.source = source; self.lastSeen = lastSeen; self.hostname = hostname
    }

    /// The machine's pairing key — its mDNS instance name, or a manual entry's name. Identity,
    /// not presentation: `FleetPairingStore` keys the token and the TOFU pin by it, and
    /// `FleetPoller.unpair(name:)` takes it. A rename must never change this.
    public var pairingKey: String { source.label }

    /// The one name to show AND to sort by: a nickname the user set, else the hostname the
    /// machine reports, else its pairing key. Views used to show the hostname while the list
    /// sorted on the pairing key, so the order looked random (#55).
    public var displayName: String {
        FleetNicknameStore.displayName(nicknameKey: source.label, hostname: hostname)
    }

    /// What adds this machine to another viewer, from what this one knows about it. nil while it isn't paired here or
    /// its certificate is in doubt, since the other viewer would trust whatever answers; and for one reached by a
    /// way only this device has (an SSH tunnel's local port), unless it is on Tailscale too.
    public var pairingLink: PairingLink? {
        guard status != .pairingRequired, status != .certificateChanged,
              let source = source as? HTTPFleetSource, let token = source.token, !token.isEmpty,
              let host = source.endpoint.host else { return nil }
        let reported = metrics?.tailnetAddress
        let onTailnet = reported.flatMap(Tailnet.endpoint)
        let here = (host: host, port: source.endpoint.port ?? 7799)
        guard let at = Self.isLoopback(host) ? onTailnet : here else { return nil }
        return PairingLink(name: pairingKey, host: at.host, port: at.port, token: token,
                           tailnetAddress: onTailnet == nil ? nil : reported)
    }

    private static func isLoopback(_ host: String) -> Bool {
        host.lowercased() == "localhost" || host == "::1" || host.hasPrefix("127.")
    }

    // MARK: - Transitions

    mutating func received(_ m: MachineMetrics, at now: Date) {
        metrics = m
        hostname = m.hostname
        status = .live
        lastSeen = now
        error = nil
    }

    mutating func failed(_ failure: any Error, at now: Date, interval: TimeInterval = 3) {
        switch failure {
        case FleetFetchError.unauthorized:
            forgotten()
        case FleetFetchError.certMismatch:
            metrics = nil
            status = .certificateChanged
            error = String(describing: failure)
        default:
            error = String(describing: failure)
            if metrics != nil, let lastSeen, now.timeIntervalSince(lastSeen) <= Self.grace(interval: interval) { return }
            metrics = nil
            status = .noResponse
        }
    }

    /// This viewer no longer has the right to read the machine, so the readings go at once.
    mutating func forgotten() {
        metrics = nil
        status = .pairingRequired
        error = nil
    }

    /// Polling starts again after a pause. Readings from before it are not current any more; they
    /// stay on screen (so a reopened window doesn't flash empty) but no longer count as live.
    mutating func resumed(at now: Date, interval: TimeInterval = 3) {
        guard status == .live, let lastSeen, now.timeIntervalSince(lastSeen) > Self.grace(interval: interval) else { return }
        status = .connecting
    }

    // MARK: - Words

    /// Why there are no readings, or nil when there is nothing to report.
    public func problemText(now: Date = Date()) -> String? {
        switch status {
        case .live, .connecting: return nil
        case .pairingRequired: return "Pairing required"
        case .certificateChanged:
            return "Certificate changed. If you reinstalled this machine's agent, remove the machine and add it again."
        case .noResponse:
            // A machine that never answered is usually set up wrong, and the error says how.
            guard let seen = lastSeenText(now: now) else { return error ?? "No response" }
            return "No response · last seen \(seen)"
        }
    }

    /// The time it last answered, with the date when that was not today.
    public func lastSeenText(now: Date = Date()) -> String? {
        lastSeen.map {
            Calendar.current.isDate($0, inSameDayAs: now)
                ? $0.formatted(date: .omitted, time: .shortened)
                : $0.formatted(.dateTime.month(.abbreviated).day().hour().minute())
        }
    }
}

// MARK: - History

/// One point in a machine's rolling history, for the charts.
public struct FleetSample: Identifiable, Sendable {
    public let id: Int          // monotonic sequence (stable chart identity)
    public let t: Date
    public let cpu: Double      // 0..100
    public let memFrac: Double  // 0..1 (RAM used / total)
    public let gpus: [String: FleetGPUPoint]   // FleetGPU.historyKey → that card's reading; [] in a gap
    public let aneFrac: Double  // 0..1 (ANE watts / peak; Apple only, 0 on Linux)
    public let bwFrac: Double   // 0..1 (memory bandwidth / peak; Apple only, 0 on Linux)
    public let mac: FleetMacPoint?   // what only a Mac reports; nil on Linux and in a gap
    public let sensorMax: [SensorCategory: Double]   // °C, the hottest sensor of each group

    /// A sample that draws as a break in every trace (the charts skip non-finite values).
    static func gap(id: Int, at t: Date) -> FleetSample {
        FleetSample(id: id, t: t, cpu: .nan, memFrac: .nan, gpus: [:], aneFrac: .nan, bwFrac: .nan, mac: nil, sensorMax: [:])
    }

    var isGap: Bool { !cpu.isFinite }
}

/// A Mac's readings that no other machine has, in a history sample. NaN = not reported.
public struct FleetMacPoint: Sendable {
    public let eUsage: Double       // 0..1, per core level
    public let pUsage: Double
    public let mediaFrac: Double    // 0..1 (Media Engine traffic / its observed peak)
    public let mediaGBs: Double
    public let bandwidthGBs: Double // all of the memory's traffic
    public let aneWatts: Double
    public let downBytesPerSec: Double
    public let upBytesPerSec: Double
    public let readBytesPerSec: Double
    public let writeBytesPerSec: Double

    init(_ m: MachineMetrics) {
        eUsage = (m.cpu.eUsagePercent ?? .nan) / 100
        pUsage = (m.cpu.pUsagePercent ?? .nan) / 100
        if let apple = m.apple, apple.bandwidth.sample.hasRequestorSplit {
            mediaFrac = apple.bandwidth.mediaGBs.scaledToCeiling(max(apple.mediaPeakGBs, 0.5))
            mediaGBs = apple.bandwidth.mediaGBs
        } else {
            mediaFrac = .nan
            mediaGBs = .nan
        }
        // A bound ("below 1 GB/s") is not a value to draw, and power not yet known is not idle.
        bandwidthGBs = m.apple.flatMap { $0.bandwidth.sample.belowGBs == nil ? $0.bandwidth.totalGBs : nil } ?? .nan
        aneWatts = m.apple.flatMap { $0.powerSample.railsKnown ? $0.aneWatts : nil } ?? .nan
        downBytesPerSec = m.io?.netDownBytesPerSec ?? .nan
        upBytesPerSec = m.io?.netUpBytesPerSec ?? .nan
        readBytesPerSec = m.io?.diskReadBytesPerSec ?? .nan
        writeBytesPerSec = m.io?.diskWriteBytesPerSec ?? .nan
    }
}

/// One GPU's reading in a history sample.
public struct FleetGPUPoint: Sendable {
    public let util: Double     // 0..100
    public let vramFrac: Double // 0..1 (VRAM used / total)
}

public extension Array where Element == FleetSample {
    /// One GPU's utilisation trace, 0…1. A sample without that card (a gap, or the agent didn't
    /// read it) is NaN, which a chart draws as a break rather than as an idle card.
    func gpuUtil(_ gpu: FleetGPU) -> [Double] { map { ($0.gpus[gpu.historyKey]?.util).map { $0 / 100 } ?? .nan } }

    /// One GPU's VRAM trace, 0…1, with the same gaps as `gpuUtil`.
    func vramFrac(_ gpu: FleetGPU) -> [Double] { map { $0.gpus[gpu.historyKey]?.vramFrac ?? .nan } }

    /// One of a Mac's own traces, with the same gaps.
    func mac(_ reading: KeyPath<FleetMacPoint, Double>) -> [Double] { map { $0.mac?[keyPath: reading] ?? .nan } }

    /// A sensor group's hottest reading over time, °C.
    func sensorMax(_ group: SensorCategory) -> [Double] { map { $0.sensorMax[group] ?? .nan } }
}

extension FleetSample {
    /// One rolling-history sample from a machine's current metrics (shared by local and remote).
    init(id: Int, at t: Date, _ m: MachineMetrics) {
        // No total = memory not read yet (This Mac's first tick, before the monitor's first sample):
        // a gap, not 0 % used, which drew the RAM line rising from the floor on every launch.
        let memFrac = m.memory.totalBytes > 0 ? Double(m.memory.usedBytes) / Double(m.memory.totalBytes) : .nan
        // Apple-only extras (nil on Linux → 0): ANE and memory bandwidth, each scaled to the
        // engine's decaying observed peak so a flat-near-zero series isn't amplified to full height.
        // Unknown power (macOS 27's slow counters before their first window, #65) is a gap in the
        // tile's trace, not a stretch of idle.
        let aneFrac = m.apple.map {
            // Measured residency first — live even where the ANE's watts are not (#65).
            if let active = $0.aneActiveFraction { return active }
            guard $0.powerSample.railsKnown else { return Double.nan }
            return $0.anePeakWatts > 0 ? min(1, $0.aneWatts / $0.anePeakWatts) : 0
        } ?? 0
        let bwFrac: Double = m.apple.map {
            let peak = $0.bandwidth.totalPeakGBs ?? $0.bandwidth.totalGBs
            return peak > 0 ? min(1, $0.bandwidth.totalGBs / peak) : 0
        } ?? 0
        let gpus = Dictionary(m.gpus.map { ($0.historyKey, FleetGPUPoint(util: $0.utilizationPercent,
                                                                         vramFrac: $0.vramFraction)) },
                              uniquingKeysWith: { first, _ in first })
        self.init(id: id, t: t, cpu: m.cpu.usagePercent, memFrac: memFrac, gpus: gpus,
                  aneFrac: aneFrac, bwFrac: bwFrac, mac: m.kind == "mac" ? FleetMacPoint(m) : nil,
                  sensorMax: Dictionary(m.temperatureSample.groups.map { ($0.category, $0.maximum) }, uniquingKeysWith: max))
    }
}
