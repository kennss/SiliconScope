//
//  File:      RootView.swift
//  Created:   2027-01-01
//  Updated:   2027-01-02
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The app's pages side by side: the Fleet screen, then one page per machine. On an iPad with room for it, the
//             Mac's layout instead (PadView). And the sheets over them.
//  Notes:     AllDay has what happens while the screen is kept on.
//
import SwiftUI
import SiliconScopeFleet
import SiliconScopeUI

struct RootView: View {
    @ObservedObject var fleet: FleetModel
    @StateObject private var allDay = AllDay()

    var body: some View {
        GeometryReader { window in
            let hasRoom = hasRoomForDashboard(window.size)
            screens(dashboardScale: hasRoom && fleet.look == .dashboard ? UIScale.dashboard(height: window.size.height) : nil,
                    isWide: window.size.width > window.size.height)
                .environment(\.hasRoomForDashboard, hasRoom)
        }
        .offset(allDay.shift)
        .background(Theme.bg.ignoresSafeArea())
        .systemBars(hidden: allDay.isOn)
        .darkened(by: allDay)
        .sheet(item: $fleet.sheet) { sheet in
            Group {
                switch sheet {
                case .add(let link):     AddMachineView(poller: fleet.poller, machine: nil, link: link)
                case .pair(let entry):   AddMachineView(poller: fleet.poller, machine: entry, link: nil)
                case .rename(let entry): RenameMachineView(poller: fleet.poller, entry: entry)
                case .detail(let machine, let kind): TileDetailView(fleet: fleet, machineID: machine, kind: kind)
                }
            }
            .systemBars(hidden: allDay.isOn)
        }
        .onReceive(fleet.$keepsScreenOn) { allDay.isOn = $0 }
        // Another page or sheet is someone's doing, also without a touch: a link that was opened, VoiceOver.
        .onReceive(fleet.$page) { _ in allDay.touched() }
        .onReceive(fleet.$sheet) { _ in allDay.touched() }
    }

    /// An iPad's window, unless Split View or Slide Over has made it narrow. A phone on its side can be as wide, but
    /// not as tall: its pages are made for it.
    private func hasRoomForDashboard(_ size: CGSize) -> Bool {
        guard #available(iOS 17, *), UIDevice.current.userInterfaceIdiom == .pad else { return false }
        return size.width >= UIScale.dashboardMinWidth(height: size.height)
    }

    @ViewBuilder private func screens(dashboardScale: CGFloat?, isWide: Bool) -> some View {
        let _ = UIScale.base = dashboardScale ?? UIScale.tiles   // before either is drawn
        if #available(iOS 17, *), let dashboardScale {
            PadView(fleet: fleet, isWide: isWide).id(dashboardScale)   // every size on the page comes from it
        } else {
            TabView(selection: page) {
                FleetView(fleet: fleet).page().tag(FleetModel.fleetPage)
                ForEach(fleet.entries) { entry in
                    MachineView(fleet: fleet, entry: entry).page().tag(entry.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
    }

    /// The Fleet screen until the wanted machine is listed, which is a moment after launch.
    private var page: Binding<String> {
        Binding(get: { fleet.entries.contains { $0.id == fleet.page } ? fleet.page : FleetModel.fleetPage },
                set: { fleet.page = $0 })
    }
}

extension EnvironmentValues {
    /// The window could show the dashboard, so which screens it shows is the user's to choose.
    @Entry var hasRoomForDashboard = false
}

extension View {
    /// An iPad window that doesn't fill the screen has its close and resize buttons in the top corner, over whatever
    /// the app draws there. A system title bar moves aside by itself.
    @ViewBuilder func clearOfWindowControls() -> some View {
        if #available(iOS 26, *), UIDevice.current.userInterfaceIdiom == .pad {
            containerCornerOffset(.leading, sizeToFit: true)
        } else {
            self
        }
    }
}

private extension View {
    func page() -> some View { padding(.horizontal, 10).padding(.bottom, 6) }
}
