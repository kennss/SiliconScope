//
//  File:      ANEReading.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The Neural Engine's reading for this app's views, from a whole snapshot or history: as a bar's 0…1, as
//             a row of text, as a menu-bar glyph, and as a trend.
//  Notes:     The wording itself is ANEText in SiliconScopeFleet (PowerText.swift), shared with the iPhone app.
//
import Foundation
import SiliconScopeCore

extension SystemSnapshot {
    /// 0…1 for an ANE bar: the engine's MEASURED residency where the machine has it, otherwise its
    /// power against the observed peak (the only evidence there was before residency was found).
    /// One rule for every surface — the menu bar and the dashboard must not disagree on how busy
    /// the ANE is.
    func aneFraction(peakWatts: Double) -> Double {
        if let a = ane { return a.activeFraction }
        return min(1, power.aneWatts / max(peakWatts, 0.1))
    }

    /// The ANE's ACTIVITY as text, for the rows that say what the engine is doing.
    func aneText(format: String = "%.1f W") -> String {
        ANEText.activity(ane: ane, bandwidth: bandwidth, power: power, format: format)
    }

    /// For a menu-bar glyph, where a single short value fits: the watts when they are a reading,
    /// otherwise the measured activity — on macOS 27 the watts can be unknown for an hour (#65)
    /// while the engine's activity is known every second.
    var aneGlyphText: String {
        if power.railsKnown { return power.text(power.aneWatts) }
        return ane.map { String(format: "%.0f%%", $0.activeFraction * 100) } ?? "—"
    }
}

extension MetricsEngine.History {
    /// The ANE trend on a 0…1 axis: residency where measured, else power scaled to its peak.
    func aneSeries(measured: Bool, peakWatts: Double) -> [Double] {
        measured ? aneActive : ane.map { $0.scaledToCeiling(max(peakWatts, 0.1)) }
    }
}
