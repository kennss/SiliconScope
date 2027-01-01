//
//  File:      MachineTile.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  One machine's dashboard as tiles: which ones it gets, in what order, the one number each leads with,
//             and the lines of the tiles that are text.
//  Notes:     The places are the same for every kind of machine, so a tile is found by where it is: CPU, GPU,
//             memory, storage, what is running (a Mac's processes, a server's containers), and AI runtime last.
//             A subject the machine does not report gets no tile. The charts are the view's.
//
import Foundation

public struct MachineTile: Identifiable, Sendable, Equatable {
    public enum Kind: String, Sendable, CaseIterable { case cpu, gpu, memory, storage, processes, containers, ai }

    public let kind: Kind
    public let title: String
    /// Empty for a tile that is only its lines.
    public let value: String
    public let unit: String
    /// How hot the part is that the tile is about, where it has a sensor.
    public var celsius: Double? = nil
    public var lines: [FleetReading] = []
    public var id: Kind { kind }

    public static func all(for m: MachineMetrics) -> [MachineTile] {
        [cpu(m), gpu(m), memory(m), storage(m), m.kind == "mac" ? processes(m) : containers(m), ai(m)].compactMap { $0 }
    }

    private static func percent(_ kind: Kind, _ title: String, _ value: Double, celsius: Double? = nil) -> MachineTile {
        MachineTile(kind: kind, title: title, value: String(format: "%.0f", value), unit: "%", celsius: celsius)
    }

    private static func cpu(_ m: MachineMetrics) -> MachineTile {
        percent(.cpu, "CPU", m.cpu.usagePercent, celsius: m.celsius(.cpu))
    }

    /// With several cards, the busiest. A Mac's tile also has the chip's other engines under the GPU.
    private static func gpu(_ m: MachineMetrics) -> MachineTile? {
        m.gpus.map(\.utilizationPercent).max().map {
            percent(.gpu, m.apple == nil ? "GPU" : "GPU / ANE", $0, celsius: m.celsius(.gpu))
        }
    }

    private static func memory(_ m: MachineMetrics) -> MachineTile? {
        m.memory.totalBytes > 0 ? percent(.memory, "Memory", m.memory.sample.usedPercent, celsius: m.celsius(.memory)) : nil
    }

    /// The busiest first. How many there are says nothing, so the tile has no number.
    private static func processes(_ m: MachineMetrics) -> MachineTile? {
        guard let all = m.processes, !all.isEmpty else { return nil }
        return MachineTile(kind: .processes, title: "Processes", value: "", unit: "",
                           lines: all.sorted { $0.cpuPercent > $1.cpuPercent }.prefix(12)
                               .map { FleetReading(key: $0.name, value: FleetReadout.percent($0.cpuPercent)) })
    }

    /// What the machine's AI runtimes are doing. A Mac and a GPU box always have the tile, since running models
    /// is what they are watched for; another machine only when it reports a runtime.
    private static func ai(_ m: MachineMetrics) -> MachineTile? {
        let rate = m.llm?.rate, ollama = m.llm?.ollama.flatMap { $0.running ? $0 : nil }, runtimes = m.aiRuntime?.sample
        guard m.kind == "mac" || !m.gpus.isEmpty || rate != nil || ollama != nil || m.comfyui != nil else { return nil }
        var lines: [FleetReading] = []
        if let rate { lines.append(FleetReading(key: rate.model ?? rate.sourceLabel, value: FleetReadout.age(rate.age))) }
        if let c = m.comfyui { lines.append(FleetReading(key: "ComfyUI", value: FleetReadout.comfyUIQueue(c))) }
        let models = (ollama?.loaded.map { ($0.name, $0.sizeBytes) } ?? [])
            + (m.aiRuntime?.api?.models.map { ($0.name, $0.sizeBytes) } ?? [])
        if let ollama, ollama.loaded.isEmpty { lines.append(FleetReading(key: "Ollama", value: "no model")) }
        lines += models.map { FleetReading(key: $0.0, value: $0.1 > 0 ? FleetReadout.gigabytes($0.1) : "") }
        // A Mac's runtimes by what they hold in memory, the largest first.
        if let runtimes {
            lines += Set(runtimes.processes.map(\.kind)).map { ($0.displayName, Int64(clamping: runtimes.memoryBytes(of: $0))) }
                .sorted { ($0.1, $1.0) > ($1.1, $0.0) }
                .map { FleetReading(key: $0.0, value: FleetReadout.gigabytes($0.1)) }
        }
        let (value, unit): (String, String)
        if let fresh = m.freshTokensPerSec {
            (value, unit) = (String(format: "%.0f", fresh), "tok/s")
        } else if let c = m.comfyui, c.running > 0 {
            (value, unit) = ("\(c.running)", "running")
        } else if !models.isEmpty {
            (value, unit) = ("\(models.count)", "loaded")
        } else if !lines.isEmpty {
            (value, unit) = ("idle", "")
        } else {
            (value, unit) = ("—", "")
            lines = [FleetReading(key: runtimes == nil ? "no runtime reported" : "no runtime running", value: "")]
        }
        // Who holds the cards' memory, the most first: often a runtime nobody asks by name.
        // One line for a name, whichever cards it is on; under 100 MB it is a window, not a workload.
        let held = Dictionary(m.gpus.flatMap(\.processes).map { ($0.displayName, $0.vramBytes) }, uniquingKeysWith: +)
        lines += held.filter { name, bytes in bytes >= 100 << 20 && !lines.contains { $0.key == name } }
            .sorted { ($0.value, $1.key) > ($1.value, $0.key) }.prefix(3)
            .map { FleetReading(key: $0.key, value: FleetReadout.gigabytes($0.value)) }
        return MachineTile(kind: .ai, title: "AI Runtime", value: value, unit: unit, lines: lines)
    }

    /// The fullest disk. A Mac's tile also has its network, and says so.
    private static func storage(_ m: MachineMetrics) -> MachineTile? {
        m.disks?.map(\.usedFraction).max().map { percent(.storage, m.io == nil ? "Storage" : "SSD / Network", $0 * 100) }
    }

    /// How many run, and their names, the ones that came back after a crash first.
    private static func containers(_ m: MachineMetrics) -> MachineTile? {
        guard let all = m.containers else { return nil }
        let lines = all.filter(\.hasRestarted).map { FleetReading(key: $0.name, value: "restarted", level: .warn) }
            + all.filter { !$0.hasRestarted }.map { FleetReading(key: $0.name, value: "") }
        return MachineTile(kind: .containers, title: "Containers", value: "\(all.count)", unit: "running", lines: lines)
    }
}
