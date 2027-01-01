//
//  File:      FleetGrid.swift
//  Created:   2026-07-22
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Every machine at once, an adaptive grid of compact tiles: the Mac app's Fleet pane and the iPad app's first
//             page. Each tile charts its machine the way the dashboard does: a row per pair (GPU | VRAM, CPU | RAM, and on a
//             Mac ANE | Mem BW), each row two wells of bars side by side, one bar per sample. The caption's metric word is
//             tinted its chart's colour, so it doubles as the legend. A tile of a box running Docker ends with its container
//             count, and how many were restarted. A box with two GPUs charts each; with more, each card gets one caption line
//             (four at most, then a count), as their charts would no longer fit the tile.
//  Notes:     Every series is a 0…1 fraction, each in its own well. GPU green, VRAM sky, CPU blue, RAM amber. `local` is the
//             machine the app itself runs on, first and with a laptop glyph; the iPad app has none. The iPhone app has tiles
//             of its own (ios/, FleetTile): gauges to read from a distance.
//
import SwiftUI
import SiliconScopeFleet

@available(iOS 17, *)
public struct FleetGrid: View {
    let entries: [FleetEntry]
    let history: [String: [FleetSample]]
    let local: (metrics: MachineMetrics, history: [FleetSample])?
    let onSelect: (FleetEntry) -> Void
    let onSelectLocal: () -> Void
    let onArrange: (([FleetEntry]) -> Void)?   // nil → tiles can't be moved

    public init(entries: [FleetEntry], history: [String: [FleetSample]],
                local: (metrics: MachineMetrics, history: [FleetSample])? = nil,
                onSelect: @escaping (FleetEntry) -> Void, onSelectLocal: @escaping () -> Void = {},
                onArrange: (([FleetEntry]) -> Void)? = nil) {
        self.entries = entries; self.history = history; self.local = local
        self.onSelect = onSelect; self.onSelectLocal = onSelectLocal; self.onArrange = onArrange
    }

    public var body: some View {
        Arranging(entries, slots: slots, onArrange: onArrange, tile: { entry, _ in tile(entry) }) { entries in
            LazyVGrid(columns: [GridItem(.adaptive(minimum: leastWidth), spacing: Space.section)], spacing: Space.section) {
                if let local {
                    FleetChartTile(hostname: local.metrics.hostname, metrics: local.metrics, history: local.history,
                                   status: .live, problem: nil, isLocal: true, onTap: onSelectLocal)
                }
                ForEach(entries) { entry in tile(entry).arranged(entry.id) }
            }
        }
        .padding(Space.page)
    }

    private var leastWidth: CGFloat { UIScale.scaled(260) }

    /// Where the adaptive columns above put the entries' tiles: as many as fit at their least width, sharing it all.
    private func slots(in size: CGSize) -> [CGRect] {
        let gap = Space.section
        let columns = max(Int((size.width + gap) / (leastWidth + gap)), 1)
        let width = (size.width - gap * CGFloat(columns - 1)) / CGFloat(columns), height = FleetChartTile.height
        let first = local == nil ? 0 : 1
        return entries.indices.map {
            let (row, column) = ($0 + first).quotientAndRemainder(dividingBy: columns)
            return CGRect(x: CGFloat(column) * (width + gap), y: CGFloat(row) * (height + gap), width: width, height: height)
        }
    }

    private func tile(_ entry: FleetEntry) -> some View {
        FleetChartTile(hostname: entry.displayName,
                       metrics: entry.metrics, history: history[entry.id] ?? [],
                       status: entry.status, problem: entry.problemText(),
                       isLocal: false, onTap: { onSelect(entry) })
    }
}

@available(iOS 17, *)
private struct FleetChartTile: View {
    let hostname: String
    let metrics: MachineMetrics?
    let history: [FleetSample]
    let status: FleetStatus
    let problem: String?                 // why there are no readings; nil while there is nothing wrong
    let isLocal: Bool                    // This Mac: a laptop glyph instead of a pairing lock
    let onTap: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.row) {
            HStack(spacing: Space.row) {
                Circle().fill(status.color).frame(width: Sizes.Dot.status, height: Sizes.Dot.status)
                Text(hostname)
                    .font(Theme.mono(12).bold()).lineLimit(1)
                Spacer()
                cornerGlyph
            }

            if let m = metrics {
                // A GPU is optional — a Raspberry Pi, CPU-only server or VM has none, and requiring
                // one here left such a machine stuck on "Connecting…" even though it was reporting
                // fine (#33). CPU/RAM is what every machine has, so that's the row that always draws.
                if m.gpus.count <= 2 {
                    ForEach(m.gpus) { g in
                        gpuCaption(g, numbered: m.gpus.count > 1, apple: m.apple)
                        miniPair(history.gpuUtil(g), Palette.gpu.color,
                                 history.vramFrac(g), Palette.vram.color)
                    }
                } else {
                    ForEach(m.gpus.prefix(Self.gpuLines)) { g in gpuCaption(g, numbered: true, apple: m.apple) }
                    if m.gpus.count > Self.gpuLines {
                        Text("+\(m.gpus.count - Self.gpuLines) more GPUs")
                            .font(Theme.font(.caption)).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                cpuCaption(m)
                miniPair(history.map { $0.cpu / 100 }, Palette.pCPU.color,
                         history.map { $0.memFrac }, Palette.eCPU.color)
                if let a = m.apple {   // Apple-only signature metrics: ANE + memory bandwidth
                    aneCaption(a)
                    miniPair(history.map { $0.aneFrac }, Palette.ane.color,
                             history.map { $0.bwFrac }, Palette.flowOut.color)
                }
                if let o = m.llm?.ollama, o.running {
                    let loaded = o.loaded.first?.name
                    Text(loaded.map { "● \($0)" } ?? "\(o.models.count) model(s)")
                        .font(Theme.font(.caption)).foregroundStyle(loaded != nil ? .green : .secondary).lineLimit(1)
                }
                // On a box that runs services, the containers are its state: how many, and whether
                // Docker has had to bring any back. Amber only for that — it exited on its own.
                if let cs = m.containers, !cs.isEmpty {
                    let restarted = cs.filter(\.hasRestarted).count
                    HStack(spacing: 0) {
                        Text("\(cs.count) container\(cs.count == 1 ? "" : "s")").foregroundStyle(.secondary)
                        if restarted > 0 {
                            Text(" · \(restarted) restarted").foregroundStyle(Palette.State.warn.color)
                        }
                    }
                    .font(Theme.font(.caption)).lineLimit(1)
                }
                // The decode rate is what "how is this box performing" actually means for an LLM
                // host, so it belongs on the tile rather than one level down. Dimmed once it stops
                // describing the present — the number stays readable, its authority does not.
                if let r = m.llm?.rate {
                    Text(String(format: "%.0f tok/s · %@", r.tokensPerSec,
                                FleetReadout.age(r.age)))
                        .font(Theme.font(.caption))
                        .foregroundStyle(r.age < 120 ? Theme.text : Theme.faint)
                        .lineLimit(1)
                }
            } else if let problem {
                spacerText(problem, status.color)
            } else {
                spacerText("Connecting…", .secondary)
            }
        }
        .padding(Space.section)
        .frame(height: Self.height, alignment: .top)
        .background(RoundedRectangle(cornerRadius: Radius.card).fill(.quaternary.opacity(0.4)))
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
    }

    /// All tiles share one height; the charts flex to fill, so a 2-chart (Linux) and a 3-chart
    /// (Apple, incl. ANE/Bandwidth) tile are the same size with no dead space.
    static var height: CGFloat { UIScale.scaled(246) }
    /// GPU caption lines a tile has room for on a box with more than two cards.
    private static let gpuLines = 4

    @ViewBuilder private var cornerGlyph: some View {
        if isLocal {
            Image(systemName: "laptopcomputer").font(.system(size: Icon.small)).foregroundStyle(.secondary)
        } else {
            let unpaired = status == .pairingRequired
            Image(systemName: unpaired ? "lock.slash" : "lock.fill")
                .font(.system(size: Icon.small)).foregroundStyle(unpaired ? .orange : .secondary)
        }
    }

    // MARK: - captions (the tinted metric word doubles as the chart legend)

    private func gpuCaption(_ g: FleetGPU, numbered: Bool, apple: FleetApple?) -> some View {
        // Watts and °C the machine can't vouch for are left out, not printed as 0 (FleetReadout).
        let parts = [FleetReadout.percent(g.utilizationPercent), FleetReadout.gpuWatts(g, apple: apple),
                     FleetReadout.gpuTemperature(g, apple: apple)].compactMap { $0 }
        return (tag(numbered ? "GPU\(g.index)" : "GPU", Palette.gpu.color)
         + dim(" " + parts.joined(separator: " · ") + " · ")
         + tag("VRAM", Palette.vram.color)
         + dim(" \(gb(g.vramUsedBytes))/\(gb(g.vramTotalBytes))"))
            .font(Theme.font(.caption)).lineLimit(1)
    }

    private func cpuCaption(_ m: MachineMetrics) -> some View {
        (tag("CPU", Palette.pCPU.color)
         + dim(" \(FleetReadout.percent(m.cpu.usagePercent)) · \(m.cpu.cores) cores · ")
         + tag("RAM", Palette.eCPU.color)
         + dim(" \(gb(m.memory.usedBytes))/\(gb(m.memory.totalBytes))"))
            .font(Theme.font(.caption)).lineLimit(1)
    }

    private func aneCaption(_ a: FleetApple) -> some View {
        (tag("ANE", Palette.ane.color)
         + dim(" " + (a.aneActiveFraction.map { String(format: "%.0f%%", $0 * 100) }
                      ?? a.powerSample.text(a.aneWatts, format: "%.1fW")) + " · ")
         // "Mem BW", not "BW": beside the ANE figure a bare "BW" read as the ANE's own traffic,
         // when it is the whole chip's memory bandwidth (a GPU LLM pushes it to ~270 GB/s while
         // the ANE sits at 0%).
         + tag("Mem BW", Palette.flowOut.color)
         + dim(" " + a.bandwidth.totalText))
            .font(Theme.font(.caption)).lineLimit(1)
    }

    private func tag(_ s: String, _ c: Color) -> Text { Text(s).foregroundStyle(c).bold() }
    private func dim(_ s: String) -> Text { Text(s).foregroundStyle(.secondary) }

    /// Two series as bars, each in its own well on 0…1 (values pre-normalized by the caller), side
    /// by side because bars cannot be overlaid without hiding each other. Flexes to fill the
    /// tile's spare height so 2-row and 3-row tiles stay the same size.
    private func miniPair(_ a: [Double], _ ca: Color, _ b: [Double], _ cb: Color) -> some View {
        Group {
            if history.isEmpty {
                Color.clear
            } else {
                HStack(spacing: Space.tight) {
                    WellChart(values: a, color: ca, ceiling: 1)
                    WellChart(values: b, color: cb, ceiling: 1)
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: Sizes.Control.tileMinHeight, maxHeight: .infinity)
    }

    private func spacerText(_ text: String, _ color: Color) -> some View {
        VStack {
            Spacer()
            Text(text).font(Theme.font(.caption)).foregroundStyle(color)
                .multilineTextAlignment(.center).lineLimit(4)
            Spacer()
        }.frame(maxWidth: .infinity)
    }

    private func gb(_ bytes: Int64) -> String { String(format: "%.1f GB", Double(bytes) / 1_073_741_824) }
}
