//
//  File:      FleetReadout.swift
//  Created:   2026-10-18
//  Updated:   2026-12-03
//  Developer: SiliconScope contributors
//  Overview:  How a remote machine's GPU watts and temperature are worded in the Fleet views, so a
//             value the machine could not measure is left out instead of printed as 0.
//  Notes:     Pure functions, no SwiftUI. The wire format is unchanged: a Mac still sends 0 for an
//             unknown value, and `FleetApple` is what tells that apart from a real reading.
//             Watts go through `watts(_:)`: an Apple GPU busy at its lowest clock draws well under
//             1 W (0.5 W at 65–78 % on an M1 Max, macOS 27), and whole-watt truncation printed that
//             as "0W" beside a busy GPU.
//
import Foundation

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
}
