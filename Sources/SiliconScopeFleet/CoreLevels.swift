//
//  File:      CoreLevels.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  How a Mac's two core levels are named on screen, from what macOS calls them.
//  Notes:     "Performance" + "Efficiency" on M1–M4, "Super" + "Performance" on M5 Max. nil = a remote agent too old
//             to send the names, which reads as the familiar P and E rather than inventing a label.
//
import Foundation

public struct CoreLevels: Sendable, Equatable {
    public let pCount: Int
    public let eCount: Int
    public let pName: String?
    public let eName: String?

    public init(pCount: Int, eCount: Int, pName: String?, eName: String?) {
        self.pCount = pCount; self.eCount = eCount; self.pName = pName; self.eName = eName
    }

    /// Display labels, e.g. "Super" / "Performance" on M5 Max, "P-cores" / "E-cores" elsewhere.
    public var pLabel: String { pName ?? "P-cores" }
    public var eLabel: String { eName ?? "E-cores" }

    /// Compact core breakdown for a header: "2E+8P" when the levels are the familiar
    /// Efficiency/Performance pair, "6 Super + 12 Performance" when they are not — a chip whose
    /// levels have other names must not be described with letters that mean something else.
    public var summary: String {
        guard let p = pName, let e = eName else { return "\(eCount)E+\(pCount)P" }
        let classic = p.lowercased().hasPrefix("perf") && e.lowercased().hasPrefix("eff")
        return classic ? "\(eCount)E+\(pCount)P" : "\(pCount) \(p) + \(eCount) \(e)"
    }
}

public extension FleetCPU {
    /// nil on a machine without two core levels (Linux, an Intel Mac).
    var levels: CoreLevels? {
        guard let pCores, let eCores, eCores > 0 else { return nil }
        return CoreLevels(pCount: pCores, eCount: eCores, pName: pLevelName, eName: eLevelName)
    }
}
