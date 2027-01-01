//
//  File:      FleetSummary.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The few readings that answer "is it busy, is it hot" for one machine, for a viewer that shows every
//             machine at once: two gauges, a temperature, and the decode rate while it is fresh.
//  Notes:     The choice depends on the machine: a box with an NVIDIA card is its card, a Mac is its CPU and GPU,
//             anything else its CPU and its fullest disk. The same two every time, never the busier of several:
//             at similar loads that would change what the number means from one answer to the next. With several
//             cards, each gauge is the card closest to its limit.
//             A reading the machine did not send is left out, never shown as zero.
//
import Foundation

public struct FleetSummary: Sendable, Equatable {
    public struct Gauge: Sendable, Equatable, Identifiable {
        public enum Kind: Sendable { case cpu, gpu, vram, ram, disk }

        public let kind: Kind
        public let percent: Double   // 0...100
        public var id: Kind { kind }

        public var label: String {
            switch kind {
            case .cpu:  return "CPU"
            case .gpu:  return "GPU"
            case .vram: return "VRAM"
            case .ram:  return "RAM"
            case .disk: return "DISK"
            }
        }
    }

    public let gauges: [Gauge]
    /// °C: the hotter of its CPU and GPU.
    public let celsius: Double?
    /// The last decode rate, while it still describes the present. A stale one is dropped, as there is no
    /// room for its age.
    public let tokensPerSec: Double?

    /// Seconds for which a finished decode's rate still describes the present.
    public static let freshRate: TimeInterval = 120

    public init(_ m: MachineMetrics) {
        let cpu = Gauge(kind: .cpu, percent: m.cpu.usagePercent)
        let gpu = m.gpus.map(\.utilizationPercent).max().map { Gauge(kind: .gpu, percent: $0) }
        if m.kind == "mac" {
            gauges = [cpu] + (gpu.map { [$0] } ?? [Self.ram(m)].compactMap { $0 })
        } else if let gpu {
            gauges = [gpu] + (m.gpus.map(\.vramFraction).max().map { [Gauge(kind: .vram, percent: $0 * 100)] } ?? [])
        } else if let fullest = m.disks?.map(\.usedFraction).max() {
            gauges = [cpu, Gauge(kind: .disk, percent: fullest * 100)]
        } else {
            gauges = [cpu] + [Self.ram(m)].compactMap { $0 }
        }
        celsius = [m.celsius(.cpu), m.celsius(.gpu)].compactMap { $0 }.max()
        tokensPerSec = m.freshTokensPerSec
    }

    private static func ram(_ m: MachineMetrics) -> Gauge? {
        m.memory.totalBytes > 0
            ? Gauge(kind: .ram, percent: Double(m.memory.usedBytes) / Double(m.memory.totalBytes) * 100) : nil
    }
}

public extension MachineMetrics {
    /// The decode rate that still describes the present: the last one seen finishing, else what a Mac's
    /// runtime says of itself.
    var freshTokensPerSec: Double? {
        if let rate = llm?.rate { return rate.age < FleetSummary.freshRate ? rate.tokensPerSec : nil }
        return aiRuntime?.api?.tokensPerSec.flatMap { $0 > 0 ? $0 : nil }
    }

    /// The hottest reading of the processor, the cards or the memory modules in °C; nil where there is no
    /// such sensor, which an nvidia-smi without one says with 0.
    func celsius(_ part: SensorCategory) -> Double? {
        let sensors = thermal?.sensors.filter { $0.category == part.rawValue }.flatMap { $0.sensors.map(\.celsius) } ?? []
        let readings: [Double]
        switch part {
        // The agent's own pick first: which of a Mac's sensors are on the die is for it to say.
        case .cpu: readings = [thermal?.cpuMaxCelsius, thermal?.cpuCelsius].compactMap { $0 }
        case .gpu: readings = sensors.isEmpty ? gpus.map(\.temperatureC) + [thermal?.gpuCelsius].compactMap { $0 } : sensors
        default:   readings = sensors
        }
        return (readings.isEmpty ? sensors : readings).max().flatMap { $0 > 0 ? $0 : nil }
    }
}

public extension Array where Element == FleetSample {
    /// A gauge's trace, 0…1, or nil for a reading the history does not keep: a disk fills over days.
    func trace(_ gauge: FleetSummary.Gauge.Kind) -> [Double]? {
        switch gauge {
        case .cpu:  return map { $0.cpu / 100 }
        case .ram:  return map(\.memFrac)
        case .gpu:  return map { ($0.gpus.values.map(\.util).max()).map { $0 / 100 } ?? .nan }
        case .vram: return map { $0.gpus.values.map(\.vramFrac).max() ?? .nan }
        case .disk: return nil
        }
    }
}
