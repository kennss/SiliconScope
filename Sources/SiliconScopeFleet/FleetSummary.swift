//
//  File:      FleetSummary.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The few readings that answer "is it busy, is it hot" for one machine, for a viewer with room
//             for one line per machine.
//  Notes:     The choice depends on the machine: a box with an NVIDIA card is its card, a Mac is its CPU,
//             GPU and memory, anything else its CPU and its fullest disk. A reading the machine did not send
//             is left out, never shown as zero. The decode rate comes first while it is fresh: on a box that
//             serves models it is the answer, and GPU % is a poor one. A stale rate is dropped, as a line
//             has no room for its age.
//
import Foundation

public struct FleetSummary: Sendable, Equatable {
    public enum Kind: Sendable { case tokens, gpu, cpu, temperature, vram, ram, disk }

    public struct Item: Sendable, Equatable, Identifiable {
        public let kind: Kind
        public let value: String
        /// The reading itself, for a temperature, so it can be coloured.
        public let celsius: Double?
        public var id: Kind { kind }

        init(_ kind: Kind, _ value: String, celsius: Double? = nil) {
            self.kind = kind; self.value = value; self.celsius = celsius
        }
    }

    public let items: [Item]

    /// Seconds for which a finished decode's rate still describes the present.
    static let freshRate: TimeInterval = 120

    public init(_ m: MachineMetrics) {
        var items: [Item] = []
        if let r = m.llm?.rate, r.age < Self.freshRate {
            items.append(Item(.tokens, String(format: "%.0f tok/s", r.tokensPerSec)))
        }
        // Every card's load in order, but one temperature (the hottest) and one VRAM total.
        let load = m.gpus.map { Self.percent($0.utilizationPercent) }.joined(separator: " / ")
        if m.kind == "mac" {
            items.append(Item(.cpu, Self.percent(m.cpu.usagePercent)))
            if !m.gpus.isEmpty { items.append(Item(.gpu, load)) }
            // The hottest CPU reading, as the throttle detector takes it (MetricsEngine.dieCelsius).
            items += Self.temperature([m.thermal?.cpuMaxCelsius, m.thermal?.cpuCelsius])
            items += Self.share(.ram, used: m.memory.usedBytes, total: m.memory.totalBytes)
        } else if !m.gpus.isEmpty {
            items.append(Item(.gpu, load))
            items += Self.temperature(m.gpus.map(\.temperatureC))
            items += Self.share(.vram, used: m.gpus.map(\.vramUsedBytes).reduce(0, +),
                                total: m.gpus.map(\.vramTotalBytes).reduce(0, +))
        } else {
            items.append(Item(.cpu, Self.percent(m.cpu.usagePercent)))
            if let fullest = m.disks?.map(\.usedFraction).max() {
                items.append(Item(.disk, Self.percent(fullest * 100)))
            } else {
                items += Self.share(.ram, used: m.memory.usedBytes, total: m.memory.totalBytes)
            }
        }
        self.items = items
    }

    private static func percent(_ v: Double) -> String { String(format: "%.0f%%", v) }

    /// The hottest of the readings; 0 is how an agent says it has no such sensor.
    private static func temperature(_ readings: [Double?]) -> [Item] {
        guard let hottest = readings.compactMap({ $0 }).max(), hottest > 0 else { return [] }
        return [Item(.temperature, String(format: "%.0f°C", hottest), celsius: hottest)]
    }

    private static func share(_ kind: Kind, used: Int64, total: Int64) -> [Item] {
        guard total > 0 else { return [] }
        let gb = 1_073_741_824.0
        return [Item(kind, String(format: "%.0f/%.0f GB", Double(used) / gb, Double(total) / gb))]
    }
}
