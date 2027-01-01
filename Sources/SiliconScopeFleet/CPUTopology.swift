//
//  File:      CPUTopology.swift
//  Created:   2026-06-08
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The chip a dashboard is about: its name, how many cores of each level, and the clock steps they can run at.
//             This Mac's is read by CPUTopology.detect() in SiliconScopeCore; a remote Mac sends its own.
//  Notes:     ⚠️ The two slots are **perf LEVELS**, not "P and E": level 0 (the `p` fields) is the fastest, "Performance"
//             on M1–M4 but "Super" on M5 Max, whose level 1 (the `e` fields) is called "Performance". The field names
//             are kept because they cross the fleet wire (FleetCPU); read `eLabel`/`pLabel` for display.
//             Clock tables are MHz, ascending, and empty where unknown: every reader treats that as "ceiling unknown".
//
import Foundation

public struct CPUTopology: Sendable, Codable {
    public let chipName: String         // e.g. "Apple M1 Max"
    public let eCoreCount: Int
    public let pCoreCount: Int
    public let eFreqsMHz: [Double]      // ascending DVFS steps
    public let pFreqsMHz: [Double]
    public let gpuFreqsMHz: [Double]    // GPU DVFS steps (voltage-states9)

    /// What macOS calls each perf level — the UI's labels, instead of a hardcoded "P-cores" /
    /// "E-cores". `hw.perflevel0.name` is "Performance" on M1–M4 and **"Super"** on M5 Max, whose
    /// second level is called "Performance" and whose Efficiency level does not exist.
    ///
    /// ⚠️ Optional because a REMOTE Mac does not send them: the fleet agent is a separately
    /// installed binary, so an older one reports core counts with no names. `nil` then means
    /// "unknown", and the UI falls back to E/P rather than inventing a label.
    public let pLevelName: String?
    public let eLevelName: String?

    private var levels: CoreLevels {
        CoreLevels(pCount: pCoreCount, eCount: eCoreCount, pName: pLevelName, eName: eLevelName)
    }
    /// How the levels are labelled and summed up on screen (CoreLevels, shared with the iPhone app).
    public var pLabel: String { levels.pLabel }
    public var eLabel: String { levels.eLabel }
    public var coreSummary: String { levels.summary }

    public init(chipName: String, eCoreCount: Int, pCoreCount: Int,
                eFreqsMHz: [Double], pFreqsMHz: [Double], gpuFreqsMHz: [Double],
                pLevelName: String? = nil, eLevelName: String? = nil) {
        self.chipName = chipName
        self.eCoreCount = eCoreCount
        self.pCoreCount = pCoreCount
        self.eFreqsMHz = eFreqsMHz
        self.pFreqsMHz = pFreqsMHz
        self.gpuFreqsMHz = gpuFreqsMHz
        self.pLevelName = pLevelName
        self.eLevelName = eLevelName
    }
}
