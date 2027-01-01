//
//  File:      GPUCards.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  An NVIDIA box's cards in full, as on the Mac app's page for it (LinuxServerView).
//  Notes:     With several cards, the chips at the top choose the one the rest describes. The wording of the
//             readings is FleetReadout's, shared with the Mac app.
//
import SwiftUI
import SiliconScopeFleet
import SiliconScopeUI

/// The chosen card: load and VRAM over time, what it reports beyond them, and who is using it.
struct GPUCards: View {
    let m: MachineMetrics
    let history: [FleetSample]
    /// The chosen card's `historyKey`; the first card until one is picked, or once it is gone.
    @State private var chosen: String?

    var body: some View {
        if let gpu = m.gpus.first(where: { $0.historyKey == chosen }) ?? m.gpus.first {
            let name = m.gpus.count > 1 ? "GPU \(gpu.index)" : "GPU"
            if m.gpus.count > 1 { chips(selected: gpu) }
            DualChart(title: "\(name) / VRAM",
                      first: .init(label: "GPU",
                                   value: [FleetReadout.percent(gpu.utilizationPercent), FleetReadout.gpuPower(gpu),
                                           FleetReadout.gpuTemperature(gpu, apple: nil)].compactMap { $0 }.joined(separator: " · "),
                                   color: Palette.gpu.color, values: history.gpuUtil(gpu)),
                      second: .init(label: "VRAM", value: vram(gpu), color: Palette.vram.color,
                                    values: history.vramFrac(gpu)))
            if gpu.hasExtendedDetail {
                Card("\(name) Detail") {
                    ForEach(FleetReadout.gpuDetail(gpu)) { KV(key: $0.key, value: $0.value, valueColor: $0.level.color) }
                }
            }
            Card(m.gpus.count > 1 ? "GPU Processes · \(name)" : "GPU Processes") {
                if gpu.processes.isEmpty {
                    Note("nothing is using the GPU")
                } else {
                    ExpandingList(items: gpu.processes, shown: 5) { p in
                        NamedRow(name: p.displayName,
                                 value: [p.utilizationPercent.map { FleetReadout.percent($0) }, FleetReadout.gigabytes(p.vramBytes)]
                                    .compactMap { $0 }.joined(separator: "  "),
                                 detail: FleetReadout.processDetail(p))
                    }
                }
            }
        }
    }

    private func vram(_ gpu: FleetGPU) -> String {
        FleetReadout.gigabytes(gpu.vramUsedBytes) + " / " + FleetReadout.gigabytes(gpu.vramTotalBytes)
    }

    private func chips(selected: FleetGPU) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.card) {
                ForEach(m.gpus) { g in
                    let isSelected = g.historyKey == selected.historyKey
                    Button { chosen = g.historyKey } label: {
                        VStack(alignment: .leading, spacing: Space.tight) {
                            HStack(spacing: Space.row) {
                                Text("GPU \(g.index)").bold().foregroundColor(Theme.text)
                                Text(g.name).lineLimit(1).truncationMode(.middle)
                                Spacer(minLength: 0)
                                Text(FleetReadout.gpuTemperature(g, apple: nil) ?? "")
                            }
                            .font(Theme.font(.caption)).foregroundColor(Theme.dim)
                            Bar(label: "GPU", value: g.utilizationPercent / 100,
                                detail: FleetReadout.percent(g.utilizationPercent), encoding: .identity(Palette.gpu.color))
                            Bar(label: "VRAM", value: g.vramFraction, detail: vram(g), encoding: .identity(Palette.vram.color))
                        }
                        .cardSurface(alert: isSelected ? Palette.gpu.color : nil)
                        .frame(width: 250)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }
}
