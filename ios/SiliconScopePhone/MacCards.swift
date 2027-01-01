//
//  File:      MacCards.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  A Mac's readings in full, card for card the Mac app's dashboard: the two core levels, the GPU with the
//             engines beside it, memory and the traffic to it, processes, network and disk.
//  Notes:     Shown from a tile of its dashboard (TileDetailView). Readings come from the sample types the Mac app
//             shows (MachineMetrics+Samples.swift), so the same moment reads the same on both. An Intel Mac sends
//             no Apple block: it has one CPU chart, and no engines or bandwidth.
//
import SwiftUI
import SiliconScopeFleet
import SiliconScopeUI

struct CPUCard: View {
    let m: MachineMetrics
    let history: [FleetSample]

    var body: some View {
        Card("CPU", alert: m.cpuThrottling ? Palette.State.critical.color : nil) {
            if m.cpuThrottling {
                Bar(label: "P ceiling", value: (m.cpu.pFreqMHz ?? 0) / max(m.cpuClockMaxMHz, 1),
                    detail: ThrottleVerdict.ceilingText(clockMHz: m.cpu.pFreqMHz ?? 0, clockMaxMHz: m.cpuClockMaxMHz),
                    encoding: .identity(Theme.dim))
            }
            if let levels = m.cpu.levels {
                Well(label: levels.eLabel, value: level(m.cpu.eUsagePercent, m.cpu.eFreqMHz),
                     color: Palette.eCPU.color, values: history.mac(\.eUsage))
                Well(label: levels.pLabel, value: level(m.cpu.pUsagePercent, m.cpu.pFreqMHz),
                     color: Palette.pCPU.color, values: history.mac(\.pUsage))
            } else {
                Well(label: "CPU", value: FleetReadout.percent(m.cpu.usagePercent),
                     color: Palette.pCPU.color, values: history.map { $0.cpu / 100 })
            }
        }
    }

    private func level(_ percent: Double?, _ mhz: Double?) -> String {
        [percent.map { FleetReadout.percent($0) }, mhz.map { String(format: "%.0f MHz", $0) }]
            .compactMap { $0 }.joined(separator: "  ")
    }
}

struct AcceleratorCard: View {
    let m: MachineMetrics
    let gpu: FleetGPU
    let history: [FleetSample]

    var body: some View {
        Card(m.apple == nil ? "GPU" : "GPU / Media / Neural Engine",
             alert: m.gpuThrottling ? Palette.State.critical.color : nil) {
            Well(label: "GPU",
                 value: [FleetReadout.percent(gpu.utilizationPercent), m.apple?.powerSample.gpuText(),
                         gpu.freqMHz.map { String(format: "%.0f MHz", $0) }].compactMap { $0 }.joined(separator: "  "),
                 color: Palette.gpu.color, values: history.gpuUtil(gpu))
            // The GPU's share of the machine's one memory. The Mac has it in one row with the engines; a phone is
            // too narrow for three.
            Well(label: "VRAM", value: FleetReadout.gigabytes(gpu.vramUsedBytes),
                 color: Palette.vram.color, values: history.vramFrac(gpu))
            if let apple = m.apple {
                HStack(spacing: Space.tight) {
                    // Measured residency where there is one; otherwise its power against its peak.
                    if let ane = apple.aneSample {
                        Well(label: "ANE", value: FleetReadout.percent(ane.activeFraction * 100),
                             color: Palette.ane.color, values: history.map(\.aneFrac))
                    } else {
                        Well(label: "ANE est.", value: apple.powerSample.text(apple.powerSample.aneWatts),
                             color: Palette.ane.color, values: history.map(\.aneFrac))
                    }
                    Well(label: "Media", value: apple.bandwidth.sample.mediaText,
                         color: Palette.flowOut.color, values: history.mac(\.mediaFrac))
                }
            }
        }
    }
}

/// What the memory is made of and how tight it is, and the traffic to it. macOS's own pressure
/// level outlines the card.
struct MemoryBandwidthCard: View {
    let memory: FleetMemory
    let apple: FleetApple?
    let history: [FleetSample]

    var body: some View {
        let s = memory.sample
        Card(apple == nil ? "Memory" : "Memory & Bandwidth", alert: s.pressure.alert) {
            if let apple {
                TwoSections { memorySection(s) } second: { bandwidthSection(apple, s) }
            } else {
                memorySection(s)
                memoryTrend(s)
            }
        }
    }

    private func memorySection(_ s: MemorySample) -> some View {
        VStack(alignment: .leading, spacing: Space.tight) {
            if apple != nil { SectionLabel("Memory") }
            HStack {
                Text(String(format: "%.1f / %.0f GB", s.usedGB, s.totalGB)).font(Theme.font(.headline, .strong))
                Spacer()
                Text(FleetReadout.percent(s.usedPercent)).font(Theme.font(.body)).foregroundStyle(Theme.dim)
            }
            if memory.hasBreakdown {
                StackedBar(segments: [(s.wiredFraction, Palette.Memory.wired.color),
                                      (s.activeFraction, Palette.Memory.active.color),
                                      (s.compressedFraction, Palette.Memory.compressed.color),
                                      (s.freeFraction, Palette.Memory.free)])
                LegendRow(color: Palette.Memory.wired.color, key: "Wired", value: gb(s.wiredGB))
                LegendRow(color: Palette.Memory.active.color, key: "Active", value: gb(s.activeGB))
                LegendRow(color: Palette.Memory.compressed.color, key: "Compressed", value: gb(s.compressedGB))
                LegendRow(color: Palette.Memory.free, key: "Free", value: gb(s.freeGB))
                Bar(label: "Pressure", value: s.pressurePercent / 100, detail: FleetReadout.percent(s.pressurePercent),
                    encoding: .identity(s.pressure.color))
                if memory.appMemoryBytes != nil { KV(key: "App Memory", value: gb(s.appMemoryGB)) }
                if memory.cachedFilesBytes != nil { KV(key: "Cached", value: gb(s.cachedFilesGB)) }
                if memory.swapUsedBytes != nil { KV(key: "Swap", value: gb(s.swapUsedGB)) }
            }
        }
    }

    private func bandwidthSection(_ apple: FleetApple, _ s: MemorySample) -> some View {
        let bandwidth = apple.bandwidth.sample
        return VStack(alignment: .leading, spacing: Space.tight) {
            SectionLabel("Bandwidth")
            // Against its own observed peak, so a full bar is its recent maximum, not a warning.
            Bar(label: "Total", value: bandwidth.totalGBs / max(apple.bandwidth.totalPeakGBs ?? 0, 1), detail: bandwidth.totalText,
                encoding: .identity(Palette.bandwidth.color))
            KV(key: "CPU", value: bandwidth.laneText(bandwidth.cpuGBs))
            KV(key: "GPU", value: bandwidth.laneText(bandwidth.gpuGBs))
            KV(key: "Media", value: bandwidth.laneText(bandwidth.mediaGBs))
            if let ane = bandwidth.aneGBs { KV(key: "ANE", value: bandwidth.laneText(ane)) }
            KV(key: "Other", value: bandwidth.laneText(bandwidth.otherGBs))
            Well(label: "BW", color: Palette.bandwidth.color, values: history.map(\.bwFrac))
            memoryTrend(s)
        }
    }

    private func memoryTrend(_ s: MemorySample) -> some View {
        Well(label: "Mem", value: FleetReadout.percent(s.usedPercent), color: Palette.memory.color,
             values: history.map(\.memFrac))
    }

    private func gb(_ v: Double) -> String { String(format: "%.1f GB", v) }
}

/// The Mac app's table, busiest first. Upright, the PID gives its width to the name.
struct ProcessCard: View {
    let processes: [FleetProcess]
    @Environment(\.verticalSizeClass) private var height

    var body: some View {
        let showsPID = height == .compact
        Card("Processes") {
            row(pid: showsPID ? Text("PID") : nil, cpu: Text("CPU%"), memory: Text("MEMORY"), name: Text("NAME"))
                .font(Theme.font(.sectionMinor))
                .foregroundStyle(Theme.faint)
                .accessibilityHidden(true)
            ExpandingList(items: processes.sorted { $0.cpuPercent > $1.cpuPercent }, shown: 8) { p in
                row(pid: showsPID ? Text(verbatim: String(p.pid)).font(Theme.font(.caption)).foregroundColor(Theme.faint) : nil,
                    cpu: Text(String(format: "%.1f", p.cpuPercent))
                        .foregroundColor(Theme.heat(min(1, p.cpuPercent / 100))),
                    memory: Text(formatProcessMemory(UInt64(max(0, p.memoryBytes)))).foregroundColor(Theme.dim),
                    name: Text(p.name).foregroundColor(Theme.text))
                    .font(Theme.font(.body))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(p.name)
                    .accessibilityValue(String(format: "%.1f%% CPU, ", p.cpuPercent)
                                        + formatProcessMemory(UInt64(max(0, p.memoryBytes))))
            }
        }
    }

    private func row(pid: Text?, cpu: Text, memory: Text, name: Text) -> some View {
        HStack {
            if let pid { pid.frame(width: Sizes.Column.processPID, alignment: .leading) }
            cpu.frame(width: Sizes.Column.processCPU, alignment: .trailing)
            memory.frame(width: Sizes.Column.processMemory, alignment: .trailing)
            name.truncationMode(.middle).frame(maxWidth: .infinity, alignment: .leading)
        }
        .lineLimit(1)
    }
}

/// Upload and write above the line, download and read below it, each against its own printed peak.
struct NetworkDiskCard: View {
    let io: FleetIO?
    let disks: [FleetDisk]
    let history: [FleetSample]

    var body: some View {
        Card("Network & Disk") {
            TwoSections {
                VStack(alignment: .leading, spacing: Space.tight) {
                    SectionLabel("Network")
                    rate("↓ Download", io?.netDownBytesPerSec, Palette.flowIn.color)
                    rate("↑ Upload", io?.netUpBytesPerSec, Palette.flowOut.color)
                    trend(up: \.upBytesPerSec, down: \.downBytesPerSec)
                }
            } second: {
                VStack(alignment: .leading, spacing: Space.tight) {
                    SectionLabel("Disk")
                    rate("Read", io?.diskReadBytesPerSec, Palette.flowIn.color)
                    rate("Write", io?.diskWriteBytesPerSec, Palette.flowOut.color)
                    DiskBars(disks: disks, onlyLabel: "Used")
                    trend(up: \.writeBytesPerSec, down: \.readBytesPerSec)
                }
            }
        }
    }

    private func rate(_ key: String, _ bytesPerSec: Double?, _ color: Color) -> some View {
        KV(key: key, value: bytesPerSec.map(formatRate) ?? "—", valueColor: color)
    }

    private func trend(up: KeyPath<FleetMacPoint, Double>, down: KeyPath<FleetMacPoint, Double>) -> some View {
        MirroredWellChart(up: history.mac(up), down: history.mac(down),
                          upColor: Palette.flowOut.color, downColor: Palette.flowIn.color)
            .frame(height: Sizes.Meter.mirrored)
    }
}
