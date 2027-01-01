//
//  File:      MachineRow.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  One machine in the list: its status dot and name, and under them the few readings that say
//             whether it is busy or hot (FleetSummary), or why there are none.
//  Notes:     Readings left over from before the app was last closed are dimmed until the machine answers
//             again. The line of readings shrinks rather than wraps, so every row has the same height.
//
import SwiftUI
import SiliconScopeFleet
import SiliconScopeUI

struct MachineRow: View {
    let entry: FleetEntry
    /// This phone is off Tailscale and the machine is behind it: the list says so once at the top,
    /// so the row doesn't repeat it as an error of the machine's.
    let waitsForTailscale: Bool
    /// The line of readings at its full size, so a row keeps its height when that line is shrunk or
    /// replaced by a sentence.
    @ScaledMetric(relativeTo: .callout) private var lineHeight: CGFloat = 20

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 9) {
                Circle().fill(entry.status.color).frame(width: 9, height: 9)
                Text(entry.displayName)
                    .font(.system(.headline, design: .monospaced))
                    .foregroundColor(Palette.Surface.text)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if entry.status == .pairingRequired {
                    Text("Pair").font(.subheadline.weight(.semibold)).foregroundColor(Palette.Surface.accent)
                }
            }
            Group {
                if let metrics = entry.metrics {
                    readings(FleetSummary(metrics))
                        .opacity(entry.status == .live ? 1 : 0.4)
                } else {
                    Text(explanation)
                        .font(.footnote)
                        .foregroundColor(Palette.Surface.dim)
                        .lineLimit(3)
                }
            }
            .frame(minHeight: lineHeight, alignment: .leading)
            .padding(.leading, 18)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(Palette.Surface.panel, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.Surface.border, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private var explanation: String {
        if waitsForTailscale { return entry.lastSeenText().map { "Last seen \($0)" } ?? "Not reached yet" }
        return entry.problemText() ?? "Connecting…"
    }

    private func readings(_ summary: FleetSummary) -> some View {
        summary.items.enumerated().reduce(Text("")) { line, item in
            line + Text(item.offset == 0 ? "" : "  ") + Self.text(item.element)
        }
        .font(.system(.callout, design: .monospaced))
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private static func text(_ item: FleetSummary.Item) -> Text {
        let value = Text(item.value).foregroundColor(valueColor(item))
        guard let (name, color) = label(item.kind) else { return value.bold() }
        return Text(name + " ").font(.system(.caption2, design: .monospaced).bold()).foregroundColor(color) + value
    }

    /// nil for a reading whose unit already says what it is.
    private static func label(_ kind: FleetSummary.Kind) -> (String, Color)? {
        switch kind {
        case .tokens, .temperature: return nil
        case .gpu:  return ("GPU", Palette.gpu.color)
        case .cpu:  return ("CPU", Palette.pCPU.color)
        case .vram: return ("VRAM", Palette.vram.color)
        case .ram:  return ("RAM", Palette.memory.color)
        case .disk: return ("DISK", Palette.State.calm.color)
        }
    }

    /// Only a hot reading takes a colour; the rest are plain.
    private static func valueColor(_ item: FleetSummary.Item) -> Color {
        guard let celsius = item.celsius, celsius >= ThermalLimits.warnCelsius else { return Palette.Surface.text }
        return Palette.heat(celsius: celsius)
    }
}
