//
//  File:      FleetTile.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  One machine on the Fleet screen: its status and name, its temperature, and the two gauges that say
//             whether it is busy (FleetSummary), or why there are none.
//  Notes:     Readings left over from before the app was last closed are dimmed until the machine answers again.
//
import SwiftUI
import SiliconScopeFleet
import SiliconScopeUI

struct FleetTile: View {
    let entry: FleetEntry
    let history: [FleetSample]
    /// Shown in place of readings when there are none.
    let explanation: String
    let size: CGSize

    var body: some View {
        let summary = entry.metrics.map { FleetSummary($0) }
        VStack(alignment: .leading, spacing: Space.tight) {
            HStack(spacing: Space.card) {
                Circle().fill(entry.status.color).frame(width: 10, height: 10)
                Text(entry.displayName).font(Theme.font(.headline, .strong)).foregroundStyle(Theme.text)
                Spacer(minLength: 0)
                if let summary { facts(summary).opacity(opacity) }
                if entry.status == .pairingRequired {
                    Text("Pair").font(Theme.font(.emphasis, .strong)).foregroundStyle(Theme.accent)
                }
            }
            .lineLimit(1)
            if let summary {
                HStack(spacing: Space.section) {
                    ForEach(summary.gauges) { gauge($0) }
                }
                .opacity(opacity)
            } else {
                Text(explanation).font(Theme.font(.body)).foregroundStyle(Theme.dim)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }
        .padding(.vertical, Space.hair)
        .cardSurface()
        .accessibilityElement(children: .combine)
    }

    private var opacity: Double { entry.status == .live ? 1 : 0.4 }

    private func facts(_ summary: FleetSummary) -> some View {
        HStack(spacing: Space.card) {
            if let rate = summary.tokensPerSec {
                Text(String(format: "%.0f tok/s", rate)).foregroundColor(Theme.text)
            }
            if let celsius = summary.celsius {
                Text(String(format: "%.0f°C", celsius)).foregroundColor(Palette.text(celsius: celsius))
            }
        }
        .font(Theme.font(.headline))
        .fixedSize()
    }

    private func gauge(_ g: FleetSummary.Gauge) -> some View {
        VStack(alignment: .leading, spacing: Space.tight) {
            if size.height > 200 {
                label(g)
                number(g, size: min(72, size.height * 0.22))
            } else {
                HStack(alignment: .firstTextBaseline, spacing: Space.row) {
                    label(g)
                    number(g, size: max(28, size.height * 0.26))
                }
            }
            if let values = history.trace(g.kind) {
                WellChart(values: values, color: g.kind.color)
            } else {
                Bar(label: "", value: g.percent / 100, detail: "", encoding: .state)
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func label(_ g: FleetSummary.Gauge) -> some View {
        Text(g.label).font(Theme.font(.body, .strong)).foregroundStyle(g.kind.color).lineLimit(1)
    }

    private func number(_ g: FleetSummary.Gauge, size: CGFloat) -> some View {
        BigNumber(value: String(format: "%.0f", g.percent), unit: "%", size: size)
    }
}

extension FleetSummary.Gauge.Kind {
    /// As on the Mac app's Fleet tiles, where RAM is amber beside the CPU's blue.
    var color: Color {
        switch self {
        case .cpu:  return Palette.pCPU.color
        case .gpu:  return Palette.gpu.color
        case .vram: return Palette.vram.color
        case .ram:  return Palette.eCPU.color
        case .disk: return Palette.State.calm.color
        }
    }
}
