//
//  File:      BatteryInfo.swift
//  Created:   2026-06-08
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The machine's own battery and those of its accessories. Value types; BatterySampler and
//             PeripheralBatterySampler in SiliconScopeCore fill them.
//  Notes:     percent is 0...100. hasBattery is false on a desktop.
//
import Foundation

public struct BatteryInfo: Sendable, Equatable, Codable {
    public var hasBattery: Bool = false
    public var percent: Double = 0
    public var isCharging: Bool = false     // actively charging
    public var isPluggedIn: Bool = false    // on AC power
    public var isCharged: Bool = false      // full and on AC
    public var cycleCount: Int = 0
    public var healthPercent: Double = 0    // max / design capacity
    public var maxCapacity: Int = 0         // mAh (current full-charge capacity)
    public var designCapacity: Int = 0      // mAh (factory)
    public var condition: String = ""       // "Normal" / "Service Recommended"

    public init() {}

    /// One-word charge state for display ("Charging" / "Not Charging" / "On Battery").
    public var stateLabel: String {
        if !hasBattery { return "No Battery" }
        if isCharged { return "Charged" }
        if isCharging { return "Charging" }
        if isPluggedIn { return "Not Charging" }
        return "On Battery"
    }
}

public enum PeripheralKind: String, Sendable, Codable {
    case mouse, keyboard, trackpad, headphones, gamepad, other

    /// Fallback label when the device exposes no Product string.
    public var defaultName: String {
        switch self {
        case .mouse:      return "Mouse"
        case .keyboard:   return "Keyboard"
        case .trackpad:   return "Trackpad"
        case .headphones: return "Headphones"
        case .gamepad:    return "Game Controller"
        case .other:      return "Device"
        }
    }
}

public struct PeripheralBattery: Sendable, Equatable, Identifiable, Codable {
    public var name: String
    public var kind: PeripheralKind
    public var percent: Int            // 0–100 (headline; for buds = lower of L/R)
    public var address: String         // Bluetooth address, e.g. "3c-a6-f6-c3-33-f6"
    public var leftPercent: Int?       // multi-cell devices (AirPods) only
    public var rightPercent: Int?
    public var casePercent: Int?

    public var id: String { address.isEmpty ? name : address }

    /// Per-cell breakdown for display, e.g. "L 9% · R 99% · Case 21%" (nil for single-cell).
    public var detail: String? {
        var parts: [String] = []
        if let l = leftPercent  { parts.append("L \(l)%") }
        if let r = rightPercent { parts.append("R \(r)%") }
        if let c = casePercent  { parts.append("Case \(c)%") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    public init(name: String, kind: PeripheralKind, percent: Int, address: String,
                leftPercent: Int? = nil, rightPercent: Int? = nil, casePercent: Int? = nil) {
        self.name = name
        self.kind = kind
        self.percent = percent
        self.address = address
        self.leftPercent = leftPercent
        self.rightPercent = rightPercent
        self.casePercent = casePercent
    }
}
