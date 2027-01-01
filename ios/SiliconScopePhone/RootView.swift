//
//  File:      RootView.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The app's pages side by side: the Fleet screen, then one page per machine. And the sheets over them.
//  Notes:     While the screen is kept on, everything moves a few points once a minute: an OLED display keeps a mark
//             of a picture that never moves.
//
import Combine
import SwiftUI
import SiliconScopeFleet
import SiliconScopeUI

struct RootView: View {
    @ObservedObject var fleet: FleetModel
    @State private var step = 0
    private let everyMinute = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    /// Around the centre, one place a minute.
    private static let places: [CGSize] = [(0, 0), (4, 0), (4, 4), (0, 4), (-4, 4), (-4, 0), (-4, -4), (0, -4), (4, -4)]
        .map { CGSize(width: $0.0, height: $0.1) }

    var body: some View {
        TabView(selection: page) {
            FleetView(fleet: fleet).page().tag(FleetModel.fleetPage)
            ForEach(fleet.entries) { entry in
                MachineView(fleet: fleet, entry: entry).page().tag(entry.id)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .offset(Self.places[step])
        .background(Theme.bg.ignoresSafeArea())
        .onReceive(everyMinute) { _ in step = fleet.keepsScreenOn ? (step + 1) % Self.places.count : 0 }
        .sheet(item: $fleet.sheet) { sheet in
            switch sheet {
            case .add(let link):     AddMachineView(poller: fleet.poller, machine: nil, link: link)
            case .pair(let entry):   AddMachineView(poller: fleet.poller, machine: entry, link: nil)
            case .rename(let entry): RenameMachineView(poller: fleet.poller, entry: entry)
            case .detail(let machine, let kind): TileDetailView(fleet: fleet, machineID: machine, kind: kind)
            }
        }
    }

    /// The Fleet screen until the wanted machine is listed, which is a moment after launch.
    private var page: Binding<String> {
        Binding(get: { fleet.entries.contains { $0.id == fleet.page } ? fleet.page : FleetModel.fleetPage },
                set: { fleet.page = $0 })
    }
}

private extension View {
    func page() -> some View { padding(.horizontal, 10).padding(.bottom, 6) }
}
