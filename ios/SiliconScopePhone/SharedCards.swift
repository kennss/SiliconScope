//
//  File:      SharedCards.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The cards more than one kind of machine has: CPU and RAM, sensors, storage, containers, and its AI runtimes.
//  Notes:     A card draws nothing when the machine does not report its subject (nil), which is not the same as
//             reporting that there is none (empty).
//
import SwiftUI
import SiliconScopeFleet
import SiliconScopeUI

/// Two readings over time under a caption that names both, in the colours of their bars.
struct DualChart: View {
    struct Series {
        let label: String
        let value: String
        let color: Color
        let values: [Double]
    }

    let title: String
    let first: Series
    let second: Series

    var body: some View {
        Card(title) {
            caption(first)
            caption(second)
            chart(first)
            chart(second)
        }
    }

    private func caption(_ s: Series) -> some View {
        (Text(s.label + " ").bold().foregroundColor(s.color) + Text(s.value).foregroundColor(Theme.dim))
            .font(Theme.font(.detail))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
    }

    private func chart(_ s: Series) -> some View {
        WellChart(values: s.values, color: s.color).frame(height: Sizes.Meter.wellDropdown)
    }
}

/// CPU and memory of a machine whose cores are all alike. A Mac has its own cards.
struct HostCard: View {
    let m: MachineMetrics
    let history: [FleetSample]

    var body: some View {
        DualChart(title: "CPU / RAM",
                  first: .init(label: "CPU",
                               value: FleetReadout.cpu(m),
                               color: Palette.pCPU.color, values: history.map { $0.cpu / 100 }),
                  second: .init(label: "RAM",
                                value: FleetReadout.ram(m),
                                color: Palette.eCPU.color, values: history.map(\.memFrac)))
    }
}

/// How warm it runs: a Mac's thermal state and fans, and each group of sensors over time. A group opens to
/// its sensors.
struct SensorsCard: View {
    let temperature: TemperatureSample
    let thermal: ThermalSample
    let history: [FleetSample]
    @State private var expanded: Set<SensorCategory> = []

    var body: some View {
        Card("Sensors") {
            // Only a Mac says either.
            if thermal.pressure != .unknown || thermal.hasFans {
                HStack(spacing: Space.page) {
                    reading("Thermal", thermal.pressure.rawValue, thermal.pressure.color)
                    reading("Fans", thermal.fansText, Theme.text)
                    Spacer(minLength: 0)
                }
                Divider().overlay(Theme.border)
            }
            if temperature.groups.isEmpty { Note("no sensor readings") }
            ForEach(temperature.groups) { group in
                row(group)
                // One scale for every group, so a taller bar is a hotter group.
                WellChart(values: history.sensorMax(group.category).map { $0.scaledToCeiling(Theme.hotCelsius) },
                          color: group.category.color)
                    .frame(height: Sizes.Meter.sparkline)
                if expanded.contains(group.category) { sensors(group) }
            }
        }
    }

    private func reading(_ key: String, _ value: String, _ color: Color) -> some View {
        HStack(spacing: Space.row) {
            Text(key).font(Theme.font(.body)).foregroundStyle(Theme.dim)
            Text(value).font(Theme.font(.body, .strong)).foregroundStyle(color)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .accessibilityElement(children: .combine)
    }

    private func row(_ group: SensorGroup) -> some View {
        let isOpen = expanded.contains(group.category)
        return Button {
            if isOpen { expanded.remove(group.category) } else { expanded.insert(group.category) }
        } label: {
            HStack(spacing: Space.row) {
                Image(systemName: isOpen ? "chevron.down" : "chevron.right")
                    .font(.system(size: Icon.small, weight: .semibold)).foregroundStyle(Theme.dim)
                    .frame(width: Icon.large)
                RoundedRectangle(cornerRadius: Radius.swatch).fill(group.category.color)
                    .frame(width: Sizes.Dot.swatch, height: Sizes.Dot.swatch)
                Text(group.category.rawValue).font(Theme.font(.body, .strong)).foregroundStyle(Theme.text)
                Text("(\(group.count))").font(Theme.font(.detail)).foregroundStyle(Theme.faint)
                Spacer(minLength: 0)
                Text(String(format: "avg %.0f°C · max %.0f°C", group.average, group.maximum))
                    .font(Theme.font(.detail)).foregroundStyle(Theme.heat(celsius: group.maximum))
                    .layoutPriority(1)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.top, Space.tight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
        .accessibilityHint("Show or hide this group's sensors")
    }

    private func sensors(_ group: SensorGroup) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Space.section)], alignment: .leading,
                  spacing: Space.tight) {
            ForEach(group.sensors) { sensor in
                HStack(spacing: Space.row) {
                    Text(sensor.name).font(Theme.font(.detail)).foregroundStyle(Theme.dim)
                        .lineLimit(1).minimumScaleFactor(0.75)
                    Spacer(minLength: 0)
                    Text(String(format: "%.0f°C", sensor.celsius))
                        .font(Theme.font(.detail, .strong)).foregroundStyle(Theme.heat(celsius: sensor.celsius))
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

struct StorageCard: View {
    let m: MachineMetrics

    var body: some View {
        if let disks = m.disks, !disks.isEmpty {
            Card("Storage") { DiskBars(disks: disks) }
        }
    }
}

/// A disk has no colour of its own: how full it is, is the reading.
struct DiskBars: View {
    let disks: [FleetDisk]
    /// What to call a machine's only disk, where its mount point says nothing.
    var onlyLabel: String? = nil

    var body: some View {
        ForEach(disks, id: \.mount) { disk in
            Bar(label: disks.count == 1 ? onlyLabel ?? disk.mount : disk.mount, value: disk.usedFraction,
                detail: formatBytesOfTotal(UInt64(max(0, disk.usedBytes)), UInt64(max(0, disk.totalBytes))),
                encoding: .state)
        }
    }
}

/// Running containers, the ones Docker had to bring back first: such a container exited on its own,
/// which "running" alone would never tell.
struct ContainersCard: View {
    let m: MachineMetrics

    var body: some View {
        if let containers = m.containers {
            Card("Containers") {
                if containers.isEmpty {
                    Note("none running")
                } else {
                    ExpandingList(items: containers.filter(\.hasRestarted) + containers.filter { !$0.hasRestarted },
                                  shown: 5) { c in
                        NamedRow(name: c.name, detail: c.status,
                                 flag: c.hasRestarted ? c.restartCount.map { "restarted \($0)×" } : nil)
                    }
                }
            }
        }
    }
}

/// The models a machine serves and how fast: the last decode rate with its age, ComfyUI's queue, a
/// Mac's runtime with its loaded models, and Ollama's models.
struct RuntimeCard: View {
    let m: MachineMetrics

    private var ollama: FleetOllama? { m.llm?.ollama.flatMap { $0.running ? $0 : nil } }
    private var isReported: Bool {
        m.llm?.rate != nil || m.comfyui != nil || ollama != nil || m.aiRuntime != nil
    }

    var body: some View {
        Card("AI Runtime") {
            if isReported {
                if let rate = m.llm?.rate { rateRows(rate) }
                if let c = m.comfyui {
                    KV(key: "ComfyUI" + (c.version.map { " " + $0 } ?? ""), value: FleetReadout.comfyUIQueue(c))
                }
                if let runtime = m.aiRuntime { runtimeRows(runtime) }
                if let ollama { ollamaRows(ollama) }
            } else {
                Note("not reported by this machine")
            }
        }
    }

    /// The rate and its age are one fact: without the age, a rate from an hour ago reads as live.
    private func rateRows(_ r: FleetTokenRate) -> some View {
        VStack(alignment: .leading, spacing: Space.hair) {
            HStack(alignment: .firstTextBaseline, spacing: Space.row) {
                Text(String(format: "%.1f", r.tokensPerSec))
                    .font(Theme.font(.emphasis, .strong))
                    .foregroundStyle(r.age < FleetSummary.freshRate ? Theme.text : Theme.dim)
                Text("tok/s")
                Spacer(minLength: 0)
                Text(FleetReadout.age(r.age))
            }
            Text([r.sourceLabel, r.model, r.ttftSec.flatMap { $0 > 0 ? String(format: "first token %.2fs", $0) : nil }]
                    .compactMap { $0 }.joined(separator: " · "))
        }
        .font(Theme.font(.detail))
        .foregroundStyle(Theme.dim)
    }

    @ViewBuilder private func runtimeRows(_ runtime: FleetAIRuntime) -> some View {
        let running = runtime.sample, api = runtime.apiSample
        if let kind = running.primaryKind {
            HStack(spacing: Space.card) {
                Image(systemName: kind.symbol).font(.system(size: Icon.large)).foregroundStyle(kind.color)
                Text(kind.displayName).font(Theme.font(.headline, .strong)).foregroundStyle(Theme.text)
                Text(String(format: "RAM %.1f GB · CPU %.0f%%",
                            Double(running.primaryMemoryBytes) / 1_073_741_824, running.cpuPercent(of: kind)))
                    .font(Theme.font(.detail)).foregroundStyle(Theme.dim)
                Spacer(minLength: 0)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            if api.status == .ok, !api.loadedModels.isEmpty {
                ForEach(Array(api.loadedModels.enumerated()), id: \.offset) { model in
                    NamedRow(name: model.element.name,
                             value: model.offset == 0 ? api.tokensPerSec.map { String(format: "%.0f tok/s", $0) } ?? "" : "",
                             detail: [model.element.detail, model.element.processorLabel ?? ""]
                                .filter { !$0.isEmpty }.joined(separator: " · "))
                }
            } else {
                Note(api.note(for: kind, gpuBusyElsewhere: false, isRemote: true))
            }
        } else {
            HStack(spacing: Space.card) {
                Image(systemName: "brain").font(.system(size: Icon.large)).foregroundStyle(Theme.faint)
                Text("No local AI runtime detected").font(Theme.font(.emphasis)).foregroundStyle(Theme.dim)
            }
        }
    }

    @ViewBuilder private func ollamaRows(_ o: FleetOllama) -> some View {
        let loaded = Set(o.loaded.map(\.name))
        KV(key: "Ollama", value: o.loaded.isEmpty ? "no model loaded" : "\(o.loaded.count) loaded",
           valueColor: o.loaded.isEmpty ? Theme.dim : Theme.text)
        ExpandingList(items: o.models.filter { loaded.contains($0.name) } + o.models.filter { !loaded.contains($0.name) },
                      shown: loaded.count, openLabel: { "Show all \($0) models" }) { model in
            let isLoaded = loaded.contains(model.name)
            HStack(spacing: Space.row) {
                Circle().fill(isLoaded ? Color.green : Theme.faint)
                    .frame(width: Sizes.Dot.linux, height: Sizes.Dot.linux)
                NamedRow(name: model.name, value: FleetReadout.gigabytes(model.sizeBytes),
                         nameColor: isLoaded ? .green : Theme.text)
            }
            .accessibilityElement(children: .combine)
            .accessibilityValue(isLoaded ? "loaded" : "")
        }
    }
}
