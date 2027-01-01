//
//  File:      MachineRow.swift
//  Created:   2026-07-22
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  One machine in a sidebar: status dot, name, lock state, and a line saying what it is doing. The Mac app's Devices
//             list and the iPad app's.
//  Notes:     What can be done to the machine (rename, pair, remove) each app adds as a context menu of its own.
//
import SwiftUI
import SiliconScopeFleet

public struct MachineRow: View {
    let entry: FleetEntry

    public init(entry: FleetEntry) { self.entry = entry }

    public var body: some View {
        HStack(spacing: Space.row) {
            Circle().fill(entry.status.color).frame(width: Sizes.Dot.status, height: Sizes.Dot.status)
            VStack(alignment: .leading, spacing: Space.hair) {
                HStack(spacing: Space.tight) {
                    Text(entry.displayName)
                        .font(Theme.font(.body)).lineLimit(1)
                    Image(systemName: needsPairing ? "lock.slash" : "lock.fill")
                        .font(.system(size: Icon.small))
                        .foregroundStyle(needsPairing ? .orange : .secondary)
                }
                Text(subtitle).font(Theme.font(.caption)).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .padding(.vertical, Space.hair)
    }

    /// One line per machine, so the sidebar answers "what is this box doing" without a click.
    ///
    /// The decode rate goes FIRST when it is fresh: on a box that serves models, "is it generating,
    /// and how fast" is the question, and GPU% answers it poorly — a 0.6B model can hold 260 tok/s
    /// while the GPU counter reads single digits. A stale rate is dropped rather than shown here;
    /// this row has no space for the age that would keep it honest, and the detail view carries
    /// both together.
    private var subtitle: String {
        guard let m = entry.metrics else {
            switch entry.status {
            case .pairingRequired:    return "pairing required"
            case .certificateChanged: return "certificate changed"
            case .noResponse:         return entry.lastSeenText().map { "last seen \($0)" } ?? "no response"
            case .connecting, .live:  return "connecting…"
            }
        }
        var parts: [String] = []
        if let r = m.llm?.rate, r.age < 120 {
            parts.append(String(format: "%.0f tok/s", r.tokensPerSec))
        }
        if m.gpus.count > 1 {
            // Every card's load, in order; power would make the row too long to read.
            parts.append("GPU " + m.gpus.map { "\(Int($0.utilizationPercent))%" }.joined(separator: " / "))
        } else if let g = m.gpus.first {
            // Watts the machine can't vouch for are left out, not printed as 0 (FleetReadout).
            parts.append(["GPU \(FleetReadout.percent(g.utilizationPercent))", FleetReadout.gpuWatts(g, apple: m.apple)]
                .compactMap { $0 }.joined(separator: " · "))
        } else {
            parts.append("CPU \(FleetReadout.percent(m.cpu.usagePercent))")
        }
        return parts.joined(separator: "  ·  ")
    }

    private var needsPairing: Bool { entry.status == .pairingRequired }
}
