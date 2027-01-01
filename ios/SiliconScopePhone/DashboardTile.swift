//
//  File:      DashboardTile.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  One subject of a machine as a gauge: its number, large, and under it the charts or lines behind it.
//  Notes:     What the number is and which lines there are is MachineTile's, shared and tested; the charts are the
//             Mac app's wells, with the readings the Mac puts in them.
//
import SwiftUI
import SiliconScopeFleet
import SiliconScopeUI

struct DashboardTile: View {
    let tile: MachineTile
    let m: MachineMetrics
    let history: [FleetSample]
    let size: CGSize

    /// On its side the phone gives a tile width instead of height, so the number moves up beside the title.
    private var isLow: Bool { size.width > size.height * 1.2 }
    private var numberSize: CGFloat { min(56, max(30, size.height * (isLow ? 0.23 : 0.22))) }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.tight) {
            if isLow, tile.value.isEmpty {
                title
            } else if isLow {
                HStack(alignment: .firstTextBaseline, spacing: Space.card) {
                    title
                    if tile.celsius != nil { temperature }
                    Spacer(minLength: 0)
                    number
                }
                .frame(height: numberSize * 1.2, alignment: .bottom)   // a number that shrank leaves the row its height
            } else {
                HStack(alignment: .firstTextBaseline) {
                    title
                    Spacer(minLength: 0)
                    temperature
                }
                if !tile.value.isEmpty { number }
            }
            // A stack of its own: a frame on several views would give each the same height, and leave the shorter a gap.
            VStack(spacing: Space.tight) { content }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .padding(.vertical, Space.hair)
        .cardSurface(alert: alert)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// First to its room: a shorter number still reads, half a title doesn't.
    private var title: some View { CardTitle(tile.title).lineLimit(1).layoutPriority(1) }

    private var number: some View {
        BigNumber(value: tile.value, unit: tile.unit, size: numberSize, color: tile.value.contains(where: \.isNumber) ? Theme.text : Theme.dim)
    }

    /// A part without a sensor keeps the line's height, so the numbers of a row of tiles stay level.
    private var temperature: some View {
        Text(tile.celsius.map { String(format: "%.0f°C", $0) } ?? " ").font(Theme.font(.headline))
            .foregroundStyle(Palette.text(celsius: tile.celsius ?? 0))
            .fixedSize()
    }

    /// The same outlines as the Mac app's cards.
    private var alert: Color? {
        switch tile.kind {
        case .cpu:    return m.cpuThrottling ? Palette.State.critical.color : nil
        case .gpu:    return m.gpuThrottling ? Palette.State.critical.color : nil
        case .memory: return m.memory.sample.pressure.alert
        default:      return nil
        }
    }

    @ViewBuilder private var content: some View {
        switch tile.kind {
        case .cpu:                          cpu
        case .gpu:                          gpu
        case .memory:                       memory
        case .storage:                      storage
        case .processes, .containers, .ai: lines
        }
    }

    private func well(_ label: String, _ value: String?, _ color: Color, _ values: [Double]) -> some View {
        Well(label: label, value: value, color: color, values: values, height: nil)
    }

    @ViewBuilder private var cpu: some View {
        if let levels = m.cpu.levels {
            well(levels.eLabel, m.cpu.eUsagePercent.map { FleetReadout.percent($0) }, Palette.eCPU.color, history.mac(\.eUsage))
            well(levels.pLabel, m.cpu.pUsagePercent.map { FleetReadout.percent($0) }, Palette.pCPU.color, history.mac(\.pUsage))
        } else {
            well("CPU", String(format: "load %.2f", m.cpu.loadAvg1), Palette.pCPU.color, history.map { $0.cpu / 100 })
        }
    }

    /// Every card, as far as the tile goes. On a Mac, the chip's other engines share a row under it.
    @ViewBuilder private var gpu: some View {
        ForEach(m.gpus.prefix(4)) { g in
            if m.gpus.count > 1 {
                well("GPU \(g.index)", FleetReadout.percent(g.utilizationPercent), Palette.gpu.color, history.gpuUtil(g))
            } else {
                // One size for the three readings of a Mac's tile: the one that fits the halves.
                Well(label: "GPU", value: m.apple?.powerSample.gpuText() ?? FleetReadout.gpuPower(g), color: Palette.gpu.color,
                     values: history.gpuUtil(g), height: nil, valueRole: m.apple == nil ? .detail : .caption)
            }
        }
        if let apple = m.apple { engines(apple) }
    }

    @ViewBuilder private var memory: some View {
        let s = m.memory.sample
        well("RAM", share(s.usedGB, s.totalGB),
             m.kind == "mac" ? Palette.memory.color : Palette.eCPU.color, history.map(\.memFrac))
        if let apple = m.apple {
            well("BW", apple.bandwidth.totalText, Palette.bandwidth.color, history.map(\.bwFrac))
        } else if let g = m.gpus.max(by: { $0.vramFraction < $1.vramFraction }) {
            well(m.gpus.count > 1 ? "VRAM \(g.index)" : "VRAM",
                 share(Double(g.vramUsedBytes) / 1_073_741_824, Double(g.vramTotalBytes) / 1_073_741_824),
                 Palette.vram.color, history.vramFrac(g))
        }
    }

    /// "4.9 / 63 GB", "35 / 64 GB": no more digits than leave the label its room.
    private func share(_ used: Double, _ total: Double) -> String {
        String(format: used < 9.95 ? "%.1f / %.0f GB" : "%.0f / %.0f GB", used, total)
    }

    /// Half a tile is too narrow for a name and its reading, so they stack and the row is taller for it.
    private func engines(_ apple: FleetApple) -> some View {
        HStack(spacing: Space.tight) {
            Well(label: apple.aneSample == nil ? "ANE est." : "ANE",
                 value: apple.aneSample.map { FleetReadout.percent($0.activeFraction * 100) }
                     ?? apple.powerSample.text(apple.powerSample.aneWatts),
                 color: Palette.ane.color, values: history.map(\.aneFrac), height: nil, isStacked: true, valueRole: .caption)
            Well(label: "Media", value: apple.bandwidth.sample.mediaText,
                 color: Palette.flowOut.color, values: history.mac(\.mediaFrac), height: nil, isStacked: true, valueRole: .caption)
        }
        .frame(height: size.height * (isLow ? 0.31 : 0.27))
    }

    /// A Mac's disk and, as on its card, the network over time; anything else has only its disks.
    @ViewBuilder private var storage: some View {
        let disks = m.disks ?? []
        VStack(alignment: .leading, spacing: isLow ? Space.tight : Space.row) {
            if let io = m.io {
                // A low tile keeps the height for the chart; the number above already says how full it is.
                if let disk = disks.first { bar("", disk, isLow ? "" : size(of: disk)) }
                HStack {
                    rate("↓", io.netDownBytesPerSec, Palette.flowIn.color)
                    Spacer(minLength: Space.tight)
                    rate("↑", io.netUpBytesPerSec, Palette.flowOut.color)
                }
                MirroredWellChart(up: history.mac(\.upBytesPerSec), down: history.mac(\.downBytesPerSec),
                                  upColor: Palette.flowOut.color, downColor: Palette.flowIn.color)
            } else {
                ForEach(disks.sorted { $0.usedFraction > $1.usedFraction }.prefix(rows(of: 34)), id: \.mount) { disk in
                    bar(disk.mount, disk, disks.count == 1 ? size(of: disk) : FleetReadout.percent(disk.usedFraction * 100))
                }
            }
        }
    }

    private func bar(_ label: String, _ disk: FleetDisk, _ detail: String) -> some View {
        Bar(label: label, value: disk.usedFraction, detail: detail, encoding: .state)
    }

    private func size(of disk: FleetDisk) -> String {
        formatBytesOfTotal(UInt64(max(0, disk.usedBytes)), UInt64(max(0, disk.totalBytes)))
    }

    private func rate(_ arrow: String, _ bytesPerSec: Double?, _ color: Color) -> some View {
        Text(arrow + " " + (bytesPerSec.map(formatRate) ?? "—"))
            .font(Theme.font(.detail)).foregroundStyle(color)
            .lineLimit(1).minimumScaleFactor(0.7)
    }

    private var lines: some View {
        VStack(alignment: .leading, spacing: Space.tight) {
            ForEach(Array(tile.lines.prefix(rows(of: 24)).enumerated()), id: \.offset) { _, line in
                KV(key: line.key, value: line.value, valueColor: line.level.color)
            }
        }
    }

    /// How many rows of a height fit under the number: a line cut in half is worse than one left out.
    private func rows(of height: CGFloat) -> Int {
        let header = tile.value.isEmpty ? 42 : numberSize * 1.25 + (isLow ? 20 : 42)
        return max(1, Int((size.height - header) / height))
    }
}
