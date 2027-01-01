//
//  File:      DiskSample.swift
//  Created:   2026-06-08
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What the disks are doing and how full the boot volume is, with the internal SSD's own counters and SMART
//             values. Value types; DiskSampler in SiliconScopeCore fills them.
//  Notes:     freeBytes counts purgeable space as free. Byte counters are nil where the drive does not report them.
//
import Foundation

public struct DiskSample: Sendable, Equatable, Codable {
    public var readBytesPerSec: Double = 0
    public var writeBytesPerSec: Double = 0
    public var totalBytes: UInt64 = 0
    public var freeBytes: UInt64 = 0

    /// Internal SSD host I/O counters; nil means unavailable (including old recordings).
    public var ssdBootReadBytes: UInt64?
    public var ssdBootWriteBytes: UInt64?
    public var ssdLifetimeReadBytes: UInt64?
    public var ssdLifetimeWriteBytes: UInt64?
    public var ssdSMART: [SSDSMARTSample]?

    public init() {}

    private static let gb = 1024.0 * 1024.0 * 1024.0
    public var totalGB: Double { Double(totalBytes) / Self.gb }
    public var freeGB: Double { Double(freeBytes) / Self.gb }
    public var usedFraction: Double {
        totalBytes > 0 ? Double(totalBytes - min(freeBytes, totalBytes)) / Double(totalBytes) : 0
    }
}

/// Device-reported NVMe SMART values, independent of the OS boot counters.
public struct SSDSMARTSample: Sendable, Equatable, Codable, Identifiable {
    public var id: UInt64
    public var deviceName: String?
    public var enduranceUsedPercent: UInt8
    public var temperatureCelsius: Double?
    public var availableSparePercent: UInt8?
    public var spareThresholdPercent: UInt8?
    public var criticalWarning: UInt8
    public var mediaErrors: UInt64?

    public init(id: UInt64, deviceName: String?, enduranceUsedPercent: UInt8, temperatureCelsius: Double?,
                availableSparePercent: UInt8?, spareThresholdPercent: UInt8?, criticalWarning: UInt8, mediaErrors: UInt64?) {
        self.id = id; self.deviceName = deviceName
        self.enduranceUsedPercent = enduranceUsedPercent
        self.temperatureCelsius = temperatureCelsius
        self.availableSparePercent = availableSparePercent
        self.spareThresholdPercent = spareThresholdPercent
        self.criticalWarning = criticalWarning; self.mediaErrors = mediaErrors
    }

    /// Remaining rated endurance, not a prediction of failure or a SMART pass score.
    public var remainingEndurancePercent: Int { max(0, 100 - Int(enduranceUsedPercent)) }

    /// Each reported NVMe warning bit has its own meaning; do not fold them into a health score.
    public var criticalWarnings: [String] {
        let meanings: [(UInt8, String)] = [
            (1, "Spare capacity below threshold"),
            (2, "Temperature outside limits"),
            (4, "Device reliability degraded"),
            (8, "Drive is read-only"),
            (16, "Memory backup failed"),
            (32, "Persistent memory warning")
        ]
        var warnings = meanings.filter { criticalWarning & $0.0 != 0 }.map { $0.1 }
        if criticalWarning & 0xC0 != 0 { warnings.append("Other device warning") }
        return warnings
    }
}
