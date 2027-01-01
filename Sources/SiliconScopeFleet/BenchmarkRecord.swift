//
//  File:      BenchmarkRecord.swift
//  Created:   2026-06-18
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The result of one local-LLM speed benchmark, as it is kept and shown. BenchmarkClient in SiliconScopeCore
//             measures it.
//  Notes:     avgWatts is 0 when the power could not be measured live; there is no efficiency figure then.
//
import Foundation

/// A persisted per-model result (the "this model on this machine" log).
public struct BenchmarkRecord: Sendable, Equatable, Codable, Identifiable {
    public let model: String
    public let runtime: String        // AIRuntimeKind.displayName
    public let chip: String           // e.g. "Apple M1 Max"
    public let tokensPerSec: Double
    public let avgWatts: Double        // mean SoC package power during the run
    public let timestamp: Date

    /// Efficiency in tokens per watt-hour (the familiar battery unit): tok/s ÷ W × 3600.
    /// E.g. ~4,800 tok/Wh ⇒ a 70 Wh MacBook battery ≈ 340k tokens on a full charge.
    public var tokensPerWattHour: Double { avgWatts > 0 ? tokensPerSec / avgWatts * 3600 : 0 }
    public var id: String { "\(runtime)|\(model)|\(timestamp.timeIntervalSince1970)" }

    public init(model: String, runtime: String, chip: String,
                tokensPerSec: Double, avgWatts: Double, timestamp: Date) {
        self.model = model
        self.runtime = runtime
        self.chip = chip
        self.tokensPerSec = tokensPerSec
        self.avgWatts = avgWatts
        self.timestamp = timestamp
    }
}
