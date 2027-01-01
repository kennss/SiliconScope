//
//  File:      UnitText.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Temperatures, bytes and transfer rates as text, one way for both apps.
//  Notes:     Disks and transfers count in powers of 1000, as macOS and disk makers do; memory in powers of 1024.
//             Process memory therefore has its own function.
//
import Foundation

/// Human-readable transfer rate (B/s, KB/s, MB/s, GB/s).
public func formatRate(_ bytesPerSec: Double) -> String {
    let v = max(0, bytesPerSec)
    if v >= 1_000_000_000 { return String(format: "%.1f GB/s", v / 1_000_000_000) }
    if v >= 1_000_000     { return String(format: "%.1f MB/s", v / 1_000_000) }
    if v >= 1_000         { return String(format: "%.0f KB/s", v / 1_000) }
    return String(format: "%.0f B/s", v)
}

/// A process's memory in the table: MB under a gigabyte, one-decimal GB above ("10.8 GB", not
/// "11107 MB"), so the column stays narrow enough to leave the NAME column its width.
public func formatProcessMemory(_ bytes: UInt64) -> String {
    let mb = Double(bytes) / (1024 * 1024)
    return mb >= 1024 ? String(format: "%.1f GB", mb / 1024) : String(format: "%.0f MB", mb)
}

/// Human-readable byte size (MB, GB, TB).
public func formatBytes(_ bytes: UInt64) -> String {
    let v = Double(bytes)
    if v >= 1_000_000_000_000 { return String(format: "%.2f TB", v / 1_000_000_000_000) }
    if v >= 1_000_000_000     { return String(format: "%.0f GB", v / 1_000_000_000) }
    if v >= 1_000_000         { return String(format: "%.0f MB", v / 1_000_000) }
    return "\(bytes) B"
}

/// "2.39 / 4.00 TB" — a part and its whole, sharing ONE unit, scaled by the WHOLE so the two
/// numbers are directly comparable. The same shape as the Memory card's "37.8 / 64 GB".
///
/// Formatting each side separately ("2.39 TB / 4.00 TB") repeats the unit and is what pushed the
/// Disk row past its column and into a truncation (§5.2's type change made the row wider).
public func formatBytesOfTotal(_ part: UInt64, _ total: UInt64) -> String {
    let t = Double(total)
    let (scale, unit, decimals): (Double, String, Int) =
        t >= 1_000_000_000_000 ? (1_000_000_000_000, "TB", 2)
        : t >= 1_000_000_000   ? (1_000_000_000, "GB", 0)
        : t >= 1_000_000       ? (1_000_000, "MB", 0)
        : (1, "B", 0)
    return String(format: "%.\(decimals)f / %.\(decimals)f %@", Double(part) / scale, t / scale, unit)
}

/// Formats a Celsius value in the user's chosen unit.
public func formatTemperature(_ celsius: Double, fahrenheit: Bool) -> String {
    fahrenheit
        ? String(format: "%.0f°F", celsius * 9.0 / 5.0 + 32.0)
        : String(format: "%.0f°C", celsius)
}
