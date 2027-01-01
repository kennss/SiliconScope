//
//  File:      MachineView.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  One machine's page: its dashboard of tiles, or why there are no readings. A tile opens the cards behind
//             it (TileDetailView).
//  Notes:     FleetEntry holds readings only while they may be shown, so a machine that stopped answering says so here
//             instead of leaving old numbers up. Readings from before a pause are dimmed until it answers again.
//
import SwiftUI
import SiliconScopeFleet
import SiliconScopeUI

struct MachineView: View {
    @ObservedObject var fleet: FleetModel
    let entry: FleetEntry
    @Environment(\.verticalSizeClass) private var heightClass

    private var isLandscape: Bool { heightClass == .compact }

    var body: some View {
        VStack(spacing: Space.card) {
            header.clearOfWindowControls()
            if let m = entry.metrics {
                TileGrid(items: MachineTile.all(for: m), isWide: false) { tile, size in
                    Button { fleet.sheet = .detail(machine: entry.id, tile.kind) } label: {
                        DashboardTile(tile: tile, m: m, history: fleet.poller.history[entry.id] ?? [], size: size)
                    }
                    .buttonStyle(.plain)
                }
                .opacity(entry.status == .live ? 1 : 0.4)
            } else {
                NoReadings(fleet: fleet, entry: entry)
            }
        }
    }

    private var header: some View {
        HStack(spacing: Space.card) {
            Button { withAnimation { fleet.page = FleetModel.fleetPage } } label: { HeaderIcon(name: "square.grid.2x2") }
                .accessibilityLabel("Fleet")
            Circle().fill(entry.status.color).frame(width: 10, height: 10)
            Text(entry.displayName).font(Theme.font(.headline, .strong)).foregroundStyle(Theme.text)
                .lineLimit(1).minimumScaleFactor(0.6)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)   // all the room the rest leaves
            if fleet.entries.count > 1 { PageDots(entries: fleet.entries, current: entry.id) }
            // What the Mac app's header has side by side: the power it draws, and its battery. Upright, a phone has no
            // room for that.
            if isLandscape { HStack(spacing: Space.section) { power; battery }.fixedSize() }
            else { VStack(alignment: .trailing, spacing: 0) { power; battery }.fixedSize() }
            Menu {
                ScreenOptions(fleet: fleet)
                MachineActions(fleet: fleet, entry: entry)
            } label: { HeaderIcon(name: "ellipsis") }
                .accessibilityLabel("Machine options")
        }
    }

    @ViewBuilder private var power: some View {
        if let figure = entry.metrics?.apple?.powerSample.headerFigure {
            Text(figure.value).font(Theme.font(isLandscape ? .emphasis : .detail)).foregroundStyle(Theme.text)
                .accessibilityLabel("\(figure.label ?? "") power \(figure.value)")
        }
    }

    @ViewBuilder private var battery: some View {
        if let b = entry.metrics?.battery { BatteryLabel(percent: b.percent, isCharging: b.isCharging) }
    }
}

/// Why a machine's page has nothing to show, and what to do about it.
struct NoReadings: View {
    @ObservedObject var fleet: FleetModel
    let entry: FleetEntry

    var body: some View {
        VStack(spacing: Space.section) {
            if fleet.waitsForTailscale(entry) {
                Text("Tailscale is off, so this machine can't be reached.").foregroundStyle(Theme.text)
            }
            Text(fleet.explanation(entry)).foregroundStyle(Theme.dim)
            if entry.status == .pairingRequired {
                Button("Pair") { fleet.sheet = .pair(entry) }.buttonStyle(.borderedProminent)
            }
        }
        .font(Theme.font(.emphasis))
        .multilineTextAlignment(.center)
        .padding(.horizontal, Space.page)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Every machine's status, in the order of the pages, with this page's ringed: a machine that stopped
/// answering shows here too.
private struct PageDots: View {
    let entries: [FleetEntry]
    let current: String

    var body: some View {
        HStack(spacing: 0) {
            ForEach(entries) { e in
                Circle().fill(e.status.color).frame(width: 6, height: 6)
                    .padding(3)
                    .overlay(Circle().strokeBorder(e.id == current ? Theme.dim : .clear, lineWidth: 1))
            }
        }
        .fixedSize()
        .accessibilityHidden(true)
    }
}

/// What can be done to a machine: from its page, and from its row in the iPad's list.
struct MachineActions: View {
    let fleet: FleetModel
    let entry: FleetEntry

    var body: some View {
        Button { fleet.sheet = .rename(entry) } label: { Label("Rename", systemImage: "pencil") }
        if entry.status == .pairingRequired {
            Button { fleet.sheet = .pair(entry) } label: { Label("Pair", systemImage: "lock.open") }
        } else {
            Button(role: .destructive) { fleet.poller.unpair(name: entry.pairingKey) } label: {
                Label("Forget pairing", systemImage: "lock.slash")
            }
        }
        Button(role: .destructive) { fleet.poller.remove(name: entry.pairingKey) } label: {
            Label("Remove machine", systemImage: "trash")
        }
    }
}
