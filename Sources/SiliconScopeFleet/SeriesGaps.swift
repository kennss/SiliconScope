//
//  File:      SeriesGaps.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Arithmetic over a history series that has gaps.
//  Notes:     A gap is `.nan`: a tick that was not measured (MetricDemand.swift, FleetSample.gap).
//
import Foundation

public extension Double {
    /// Normalises one history sample against a ceiling, PRESERVING a gap.
    ///
    /// ⚠️ `min(1, .nan)` returns 1 in Swift — every comparison with NaN is false, so the clamp
    /// keeps whichever side is not NaN. Mapped naively over a series, an unmeasured tick would
    /// draw a full-scale spike for a reading that was never taken: the loudest possible way to
    /// render "we did not look".
    func scaledToCeiling(_ ceiling: Double) -> Double {
        isFinite ? Swift.min(1, self / ceiling) : .nan
    }
}

public extension Array where Element == Double {
    /// A history series with its gaps removed.
    ///
    /// ⚠️ Any aggregation over a history series must go through this. A gap is `.nan`, and NaN
    /// does not behave: every comparison with it is false, so `max()` returns whichever side the
    /// implementation happened to keep, and a sum or average is NaN outright. Plotting a NaN is
    /// fine — `Sparkline` breaks the line there, which is the whole point — but reducing one is
    /// how a gap turns into a wrong number on screen.
    var withoutGaps: [Double] { filter(\.isFinite) }
}
