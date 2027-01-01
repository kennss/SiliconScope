//
//  File:      FleetView.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The first page: every machine as a tile, all on one screen, in the order of their names or the one the
//             user gave them by dragging, whatever their state, so a machine is always found in the same place.
//  Notes:     Problems with this device rather than a machine (no Tailscale, no local-network permission) are
//             said once, above the tiles. Holding a tile picks it up, so it has no menu: that would open on
//             holding too. The menu is on the machine's page.
//
import SwiftUI
import SiliconScopeFleet
import SiliconScopeUI

struct FleetView: View {
    @ObservedObject var fleet: FleetModel

    var body: some View {
        VStack(spacing: Space.card) {
            header.clearOfWindowControls()
            FleetNotices(fleet: fleet)
            if fleet.entries.isEmpty {
                ScrollView { EmptyFleet() }
            } else {
                TileGrid(items: fleet.entries, isWide: true, onArrange: fleet.poller.arrange) { entry, size in
                    Button { open(entry) } label: {
                        FleetTile(entry: entry, history: fleet.poller.history[entry.id] ?? [],
                                  explanation: fleet.explanation(entry), size: size)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: Space.section) {
            Text("Fleet").font(Theme.font(.headline, .strong)).foregroundStyle(Theme.text)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            Button { fleet.sheet = .add(nil) } label: { HeaderIcon(name: "plus") }
                .accessibilityLabel("Add machine")
            Menu {
                ScreenOptions(fleet: fleet)
                RemovedMachines(fleet: fleet)
            } label: { HeaderIcon(name: "ellipsis") }
                .accessibilityLabel("Options")
        }
    }

    /// A machine that needs its token has nothing else to show, so its tile goes straight to pairing.
    private func open(_ entry: FleetEntry) {
        if entry.status == .pairingRequired { fleet.sheet = .pair(entry); return }
        withAnimation { fleet.page = entry.id }
    }
}

/// A button of a page's header, with room for a finger around its small glyph.
struct HeaderIcon: View {
    let name: String

    var body: some View {
        Image(systemName: name)
            .font(.system(size: 17, weight: .medium)).foregroundColor(Theme.dim)
            .frame(width: 44, height: 40)
            .contentShape(Rectangle())
    }
}

/// The part of every page's menu that is about this device rather than a machine.
struct ScreenOptions: View {
    @ObservedObject var fleet: FleetModel
    @Environment(\.hasRoomForDashboard) private var hasRoomForDashboard

    var body: some View {
        if hasRoomForDashboard {
            Picker("View", selection: $fleet.look) {
                Label("Dashboard", systemImage: "macwindow").tag(FleetModel.Look.dashboard)
                Label("Tiles", systemImage: "square.grid.2x2").tag(FleetModel.Look.tiles)
            }
            .pickerStyle(.inline)
        }
        Toggle(isOn: $fleet.keepsScreenOn) { Label("Keep screen on", systemImage: "sun.max") }
        // A menu shows no title for a picker's choices, so each says what it is.
        Picker("Refresh", selection: $fleet.refreshSeconds) {
            ForEach(FleetModel.refreshChoices, id: \.self) { seconds in
                Text("Refresh every \(seconds) s").tag(seconds)
            }
        }
        .pickerStyle(.inline)
    }
}

/// What is wrong with this device rather than with a machine.
struct FleetNotices: View {
    @ObservedObject var fleet: FleetModel

    var body: some View {
        if fleet.localNetworkBlocked {
            NoticeRow(text: "Local network access is off, so machines at home can't be found.",
                      action: "Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
        }
        if fleet.tailscaleIsOff {
            NoticeRow(text: "Tailscale is off, so machines away from this network can't be reached.")
        }
    }
}

/// Everyone sees this first, so it says the whole way in.
struct EmptyFleet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                ProgressView()
                Text("Looking for machines on this network…")
            }
            .foregroundColor(Theme.text)
            Text("On a Mac, open SiliconScope's Settings, turn on Share this Mac to Fleet and click Show QR Code, then scan it with +. On a Linux machine, run the agent installer and open the pairing link it prints, or paste it with +.")
            Link("How to add a machine", destination: URL(string: "https://github.com/kennss/SiliconScope/blob/main/docs/fleet.md")!)
        }
        .font(.subheadline)
        .foregroundColor(Theme.dim)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
    }
}

/// Removing a machine found on the network only hides it, so the way back is in the Fleet page's menu.
struct RemovedMachines: View {
    let fleet: FleetModel

    var body: some View {
        let hidden = fleet.poller.hiddenMachines
        if !hidden.isEmpty {
            Section("Removed") {
                ForEach(hidden, id: \.self) { name in
                    Button("Show \(name)") { fleet.poller.restoreHidden(name) }
                }
            }
        }
    }
}

/// Something about this device that keeps machines out of reach, with what to do about it.
private struct NoticeRow: View {
    let text: String
    var action: String? = nil
    var perform: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text).foregroundColor(Theme.text)
            if let action { Button(action, action: perform) }
        }
        .font(.footnote)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Space.card)
        .background(Palette.State.warn.color.opacity(0.16), in: RoundedRectangle(cornerRadius: Radius.card))
    }
}
