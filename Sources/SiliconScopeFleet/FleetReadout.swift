//
//  File:      FleetReadout.swift
//  Created:   2026-10-18
//  Updated:   2027-01-01
//  Developer: SiliconScope contributors
//  Overview:  How a remote machine's readings are worded, in the Mac app's Fleet views and on the iPhone,
//             so a value the machine could not measure is left out instead of printed as 0.
//  Notes:     Pure functions, no SwiftUI. The wire format is unchanged: a Mac still sends 0 for an
//             unknown value, and `FleetApple` is what tells that apart from a real reading.
//             Watts go through `watts(_:)`: an Apple GPU busy at its lowest clock draws well under
//             1 W (0.5 W at 65–78 % on an M1 Max, macOS 27), and whole-watt truncation printed that
//             as "0W" beside a busy GPU.
//
import Foundation

/// One line of a detail card: what it is, what it reads, and whether it is worth a second look.
public struct FleetReading: Sendable, Equatable, Identifiable {
    public enum Level: Sendable { case normal, warn, critical }

    public let key: String
    public let value: String
    public var level: Level = .normal
    public var id: String { key }
}

/// Wording for readings a Fleet tile or row can't always vouch for.
public enum FleetReadout {
    /// A GPU's watts as "12W", or nil when they are unknown.
    /// - Apple (`apple` present): unknown while the macOS 27 energy window is pending
    ///   (`PowerSample.gpuKnown`) — the wire carries 0 then, which must not read as a reading.
    ///   A span longer than a tick is prefixed "~", as everywhere else.
    /// - NVIDIA/Linux: shown as sent. The Go agent turns an unsupported `nvidia-smi` value into 0
    ///   (atof, agent/collect/collector.go) and the wire has no validity flag, so unknown can't be
    ///   told from a true 0 W there.
    public static func gpuWatts(_ g: FleetGPU, apple: FleetApple?) -> String? {
        guard let apple else { return watts(g.powerDrawW) + "W" }
        let p = apple.powerSample
        guard p.gpuKnown else { return nil }
        return (p.gpuAveraged ? "~" : "") + watts(g.powerDrawW) + "W"
    }

    /// A wattage as a number without its unit: one decimal below 10 W, whole watts above, rounded.
    /// Whole watts alone read a 0.5 W GPU as 0 — a claim the machine never made. Above 10 W the
    /// decimal is noise in a caption (an RTX 3090 at "387.6").
    public static func watts(_ w: Double) -> String {
        String(format: w < 9.95 ? "%.1f" : "%.0f", w)
    }

    /// A GPU's temperature as "45°C", or nil. The Mac encoder sends 0 for "no GPU sensor"
    /// (`TemperatureSample.hasGPU`), so on Apple 0 means absent; elsewhere shown as sent (see above).
    public static func gpuTemperature(_ g: FleetGPU, apple: FleetApple?) -> String? {
        if apple != nil && g.temperatureC <= 0 { return nil }
        return "\(Int(g.temperatureC))°C"
    }

    /// A server's processor: "12% · load 0.48 · 35°C". The temperature only from a machine that sends one.
    public static func cpu(_ m: MachineMetrics) -> String {
        ([percent(m.cpu.usagePercent), String(format: "load %.2f", m.cpu.loadAvg1)] + temperature(m.celsius(.cpu))).joined(separator: " · ")
    }

    /// A server's memory: "4.9 GB / 62.7 GB · 41°C", the warmest of its modules.
    public static func ram(_ m: MachineMetrics) -> String {
        (["\(gigabytes(m.memory.usedBytes)) / \(gigabytes(m.memory.totalBytes))"] + temperature(m.celsius(.memory))).joined(separator: " · ")
    }

    private static func temperature(_ celsius: Double?) -> [String] { celsius.map { [String(format: "%.0f°C", $0)] } ?? [] }

    // MARK: - An NVIDIA card's page

    /// "120 / 350 W", or the draw alone where the card reports no limit.
    public static func gpuPower(_ g: FleetGPU) -> String {
        g.powerLimitW > 0 ? "\(watts(g.powerDrawW)) / \(watts(g.powerLimitW)) W" : "\(watts(g.powerDrawW)) W"
    }

    /// The card beyond utilisation and VRAM: bandwidth-bound? boosting? held back, and by what?
    /// Each line is there only when the card reports it.
    public static func gpuDetail(_ g: FleetGPU) -> [FleetReading] {
        var lines: [FleetReading] = []
        if let mem = g.memUtilPercent {
            lines.append(FleetReading(key: "Memory bandwidth", value: String(format: "%.0f%% busy", mem)))
        }
        if let sm = g.smClockMHz {
            lines.append(FleetReading(key: "Core clock",
                                      value: clock(sm, g.smClockMaxMHz) + (g.pstate.map { " · \($0)" } ?? "")))
        } else if let p = g.pstate {
            lines.append(FleetReading(key: "P-state", value: p))
        }
        if let mc = g.memClockMHz {
            lines.append(FleetReading(key: "Memory clock", value: clock(mc, g.memClockMaxMHz)))
        }
        if let fan = g.fanPercent {
            lines.append(FleetReading(key: "Fan", value: percent(fan)))
        }
        if g.encoderPercent != nil || g.decoderPercent != nil {
            lines.append(FleetReading(key: "NVENC / NVDEC",
                                      value: "\(percent(g.encoderPercent)) / \(percent(g.decoderPercent))"))
        }
        if let reasons = g.throttleReasons {
            lines.append(FleetReading(key: "Clocks held by",
                                      value: reasons.isEmpty ? "nothing" : reasons.joined(separator: ", "),
                                      level: throttleLevel(reasons)))
        }
        return lines
    }

    /// A power cap under load is the card working at its configured limit — stated, not flagged.
    /// Heat is worth attention; a hardware slowdown or power brake means something is wrong.
    static func throttleLevel(_ reasons: [String]) -> FleetReading.Level {
        if reasons.contains(where: { $0.hasPrefix("hardware") || $0.hasPrefix("power brake") }) { return .critical }
        return reasons.contains(where: { $0.hasPrefix("thermal") }) ? .warn : .normal
    }

    /// Everything about a GPU process but its name: "pid 4121 · kennt · train.py · comfyui".
    public static func processDetail(_ p: FleetGPUProc) -> String {
        ["pid \(p.pid)", p.kindLabel, p.user, p.script, p.container].compactMap { $0 }.joined(separator: " · ")
    }

    // MARK: - Machines

    /// The machine's shape: "24 cores · 62 GB RAM · RTX 3090 24 GB", or "Apple M1 Max · 10 cores 2E+8P ·
    /// 64 GB RAM". One without a GPU (a Pi, a CPU-only server, a VM) says nothing about one.
    public static func hardware(_ m: MachineMetrics, namingChip: Bool = true) -> String {
        if let chip = m.apple?.chip {
            // On Apple Silicon the chip is the GPU too, and its memory is the machine's.
            let cores = "\(m.cpu.cores) cores" + (m.cpu.levels.map { " " + $0.summary } ?? "")
            return ((namingChip ? [chip] : []) + [cores, "\(wholeGigabytes(m.memory.totalBytes)) RAM"]).joined(separator: " · ")
        }
        var parts = ["\(m.cpu.cores) cores", "\(wholeGigabytes(m.memory.totalBytes)) RAM"]
        if let gpus = FleetGPU.inventoryLabel(m.gpus, memory: wholeGigabytes) { parts.append(gpus) }
        return parts.joined(separator: " · ")
    }

    /// ComfyUI's queue: prompts executing now and waiting behind them.
    public static func comfyUIQueue(_ c: FleetComfyUI) -> String {
        c.running + c.pending == 0 ? "idle" : "\(c.running) running · \(c.pending) queued"
    }

    /// "just now" / "3 min ago" / "2 h ago" — coarse on purpose. The point is whether a decode rate
    /// still describes what the machine is doing, not the exact second it was taken.
    public static func age(_ age: TimeInterval) -> String {
        switch age {
        case ..<45:     return "just now"
        case ..<3600:   return "\(Int(age / 60)) min ago"
        case ..<86_400: return "\(Int(age / 3600)) h ago"
        default:        return "\(Int(age / 86_400)) d ago"
        }
    }

    // MARK: - Units

    /// Memory, in GB of 1024³ with one decimal.
    public static func gigabytes(_ bytes: Int64) -> String { String(format: "%.1f GB", Double(bytes) / 1_073_741_824) }
    public static func wholeGigabytes(_ bytes: Int64) -> String {
        "\(Int((Double(bytes) / 1_073_741_824).rounded())) GB"
    }

    public static func percent(_ v: Double?) -> String { v.map { String(format: "%.0f%%", $0) } ?? "—" }

    private static func clock(_ now: Double, _ max: Double?) -> String {
        max.map { String(format: "%.0f / %.0f MHz", now, $0) } ?? String(format: "%.0f MHz", now)
    }
}
