//
//  File:      FleetListView.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The main screen: one row per machine, in the order of their names whatever their state, so a
//             machine is always found in the same place.
//  Notes:     A scroll view of cards, not a List: on iOS 15 a List keeps the system's background and
//             separators. Problems with this phone rather than a machine (no Tailscale, no local-network
//             permission) are said once, above the list.
//
import SwiftUI
import SiliconScopeFleet
import SiliconScopeUI

struct FleetListView: View {
    @ObservedObject var fleet: FleetModel

    var body: some View {
        NavigationView {
            ScrollView {
                LazyVStack(spacing: 8) {
                    if fleet.localNetworkBlocked { localNetworkNotice }
                    if fleet.tailscaleIsOff {
                        NoticeRow(text: "Tailscale is off. Machines added by their Tailscale address can't be reached.")
                    }
                    ForEach(fleet.entries) { entry in
                        MachineRow(entry: entry,
                                   waitsForTailscale: fleet.tailscaleIsOff && FleetModel.isBehindTailscale(entry))
                            .contentShape(Rectangle())
                            .onTapGesture { if entry.status == .pairingRequired { fleet.sheet = .pair(entry) } }
                            .contextMenu { actions(for: entry) }
                    }
                    if fleet.entries.isEmpty { emptyList }
                    removedMachines
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .background(Palette.Surface.bg.ignoresSafeArea())
            .navigationTitle("Fleet")
            .toolbar {
                Button { fleet.sheet = .add(nil) } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Add machine")
            }
        }
        .navigationViewStyle(.stack)
        .sheet(item: $fleet.sheet) { sheet in
            switch sheet {
            case .add(let link):     AddMachineView(poller: fleet.poller, machine: nil, link: link)
            case .pair(let entry):   AddMachineView(poller: fleet.poller, machine: entry, link: nil)
            case .rename(let entry): RenameMachineView(poller: fleet.poller, entry: entry)
            }
        }
    }

    @ViewBuilder private func actions(for entry: FleetEntry) -> some View {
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

    private var localNetworkNotice: some View {
        NoticeRow(text: "Local network access is off, so machines at home can't be found.",
                  action: "Open Settings") {
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        }
    }

    /// Everyone sees this first, so it says the whole way in.
    private var emptyList: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                ProgressView()
                Text("Looking for machines on this network…")
            }
            .foregroundColor(Palette.Surface.text)
            Text("On a Mac, turn on Settings → Share this Mac to Fleet in SiliconScope: it appears here, and its token is shown there. On a Linux machine, run the agent installer and open the pairing link it prints, or paste it with +.")
            Link("How to add a machine", destination: URL(string: "https://github.com/kennss/SiliconScope/blob/main/docs/fleet.md")!)
        }
        .font(.subheadline)
        .foregroundColor(Palette.Surface.dim)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
    }

    /// Removing a machine found on the network only hides it, so the way back is on the same screen.
    @ViewBuilder private var removedMachines: some View {
        let hidden = fleet.poller.hiddenMachines
        if !hidden.isEmpty {
            Menu {
                ForEach(hidden, id: \.self) { name in
                    Button(name) { fleet.poller.restoreHidden(name) }
                }
                Button("Show all") { fleet.poller.restoreAllHidden() }
            } label: {
                Label("\(hidden.count) removed", systemImage: "eye.slash")
                    .font(.footnote)
                    .foregroundColor(Palette.Surface.dim)
                    .padding(8)
            }
        }
    }
}

/// Something about this phone that keeps machines out of reach, with what to do about it.
private struct NoticeRow: View {
    let text: String
    var action: String? = nil
    var perform: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text).foregroundColor(Palette.Surface.text)
            if let action { Button(action, action: perform) }
        }
        .font(.footnote)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Palette.State.warn.color.opacity(0.16), in: RoundedRectangle(cornerRadius: 10))
    }
}
