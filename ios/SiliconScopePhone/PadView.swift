//
//  File:      PadView.swift
//  Created:   2027-01-01
//  Updated:   2027-01-02
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The iPad's screens: the machines on the left and the chosen one's dashboard on the right, as in the Mac app and
//             drawn by the same code (SiliconScopeUI: FleetGrid, DashboardView, LinuxServerView, MachineRow).
//  Notes:     Every card is on the page, so nothing here opens on a tap. Shown only where the two columns of cards are readable;
//             a narrower window gets the phone's pages (RootView). iPadOS 17 is the floor of the shared dashboard.
//
import SwiftUI
import SiliconScopeFleet
import SiliconScopeUI

@available(iOS 17, *)
struct PadView: View {
    @ObservedObject var fleet: FleetModel
    let isWide: Bool   // room for the list beside the page; upright, it comes over the page when asked for
    @State private var columns: NavigationSplitViewVisibility

    init(fleet: FleetModel, isWide: Bool) {
        self.fleet = fleet; self.isWide = isWide
        _columns = State(initialValue: isWide ? .all : .detailOnly)
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columns) {
            sidebar
                .toolbar(removing: .sidebarToggle)     // the page's line has it, in one place for both states
                .navigationSplitViewColumnWidth(260)   // last: under another modifier it isn't seen, and the column is 320
        } detail: {
            VStack(spacing: 0) {
                line
                detail.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(Theme.bg)
            .toolbar(.hidden, for: .navigationBar)   // as high as its buttons: the height of a row of charts
        }
        .onChange(of: isWide) { columns = isWide ? .all : .detailOnly }
    }

    private var shown: FleetEntry? { fleet.entries.first { $0.id == fleet.page } }

    /// The Mac dashboard's header, with the machine's name for the app's and the buttons a title bar would have.
    private var line: some View {
        HStack(spacing: Space.card) {
            Button { withAnimation { columns = columns == .detailOnly ? .all : .detailOnly } } label: { LineIcon(name: "sidebar.left") }
                .accessibilityLabel("Devices")
            Text(shown?.displayName ?? "Fleet").font(Theme.font(.headline, .strong)).foregroundStyle(Theme.text)
                .lineLimit(1).layoutPriority(1)
                .accessibilityAddTraits(.isHeader)
            if let m = shown?.metrics { facts(m) }
            Spacer(minLength: 0)
            if let m = shown?.metrics, m.kind == "mac" {
                let snapshot = m.toDashboardSnapshot().0
                PowerAndBattery(power: snapshot.power, battery: snapshot.battery).fixedSize()
            } else if let seen = shown?.lastSeen {
                Text("updated \(seen.formatted(date: .omitted, time: .standard))")
                    .font(Theme.font(.caption)).foregroundStyle(Theme.faint).fixedSize()
            }
            Menu {
                ScreenOptions(fleet: fleet)
                if let shown { MachineActions(fleet: fleet, entry: shown) } else { RemovedMachines(fleet: fleet) }
            } label: { LineIcon(name: "ellipsis") }
                .accessibilityLabel("Options")
        }
        .padding(.horizontal, Space.tight)
        .clearOfWindowControls()
    }

    /// What the machine is, least needed last: that is what a narrow window cuts.
    private func facts(_ m: MachineMetrics) -> some View {
        let topology = m.toDashboardSnapshot().1
        return Text(m.kind == "mac"
                    ? "\(topology.chipName) · \(topology.eCoreCount + topology.pCoreCount) cores · \(topology.coreSummary)"
                    : "\(m.os) · \(FleetReadout.hardware(m)) · agent \(m.agentVersion)")
            .font(Theme.font(.body)).foregroundStyle(Theme.dim).lineLimit(1)
    }

    private var sidebar: some View {
        List(selection: page) {
            Label("Fleet", systemImage: "square.grid.2x2")
                .font(.system(size: UIScale.scaled(13)))   // the size a Mac's sidebar has, beside the machines' rows
                .tag(FleetModel.fleetPage)
            Section("Devices") {
                ForEach(fleet.entries) { entry in
                    MachineRow(entry: entry)
                        .tag(entry.id)
                        .contextMenu { MachineActions(fleet: fleet, entry: entry) }
                }
            }
        }
        .tint(Theme.faint)   // the chosen row: in the accent colour it is the brightest thing on a screen that is on all day
        .navigationTitle("SiliconScope")
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            Button { fleet.sheet = .add(nil) } label: { Label("Add machine", systemImage: "plus") }
        }
    }

    @ViewBuilder private var detail: some View {
        if let entry = shown {
            machine(entry)
        } else {
            VStack(spacing: 0) {
                FleetNotices(fleet: fleet).padding(.horizontal, Space.page)
                ScrollView {
                    if fleet.entries.isEmpty { EmptyFleet().padding(Space.page) }
                    else { FleetGrid(entries: fleet.entries, history: fleet.poller.history, onSelect: { fleet.page = $0.id }, onArrange: fleet.poller.arrange) }
                }
            }
            .foregroundStyle(Theme.text)
        }
    }

    /// The same choice as the Mac app's: a Mac has the dashboard, anything else the server page.
    @ViewBuilder private func machine(_ entry: FleetEntry) -> some View {
        let samples = fleet.poller.history[entry.id] ?? []
        if let m = entry.metrics {
            Group {
                if m.kind == "mac" {
                    DashboardView(state: DashboardState(remote: m, samples: samples), mode: .remote, showsHeader: false)
                } else {
                    LinuxServerView(entry: entry, history: samples, showsHeader: false)
                }
            }
            .opacity(entry.status == .live ? 1 : 0.4)   // readings from before a pause
        } else {
            NoReadings(fleet: fleet, entry: entry)
        }
    }

    private var page: Binding<String?> {
        Binding(get: { fleet.entries.contains { $0.id == fleet.page } ? fleet.page : FleetModel.fleetPage },
                set: {
                    if let page = $0 { fleet.page = page }
                    if !isWide { columns = .detailOnly }   // it was over the page just chosen
                })
    }
}

/// A button of the line above the page: a finger wide, and no higher than the line.
private struct LineIcon: View {
    let name: String

    var body: some View {
        Image(systemName: name)
            .font(.system(size: 16, weight: .medium)).foregroundStyle(Theme.dim)
            .frame(width: 44, height: 30)
            .contentShape(Rectangle())
    }
}
