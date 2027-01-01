//
//  File:      SiliconScopeRootView.swift
//  Created:   2026-07-22
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The single-window shell: a NavigationSplitView with a "Devices" sidebar (This Mac +
//             every discovered fleet agent) and a detail pane that shows the selected device's
//             dashboard — the local DashboardContainer for This Mac, FleetMachineDetailView for a
//             remote machine. This replaces the old split of a separate dashboard window and a
//             ⌘⇧F Fleet window: local and remote now live in one place, one click apart.
//  Notes:     `selection` is a Binding because the App owns the state, so the chosen device survives
//             closing and reopening the window. Sidebar is collapsible, so viewing only This Mac
//             keeps the full-size dashboard exactly as before. Devices are secure (https) agents; the lock reflects
//             pairing state. "Add machine…" registers an off-LAN endpoint (Tailscale / VPN / cloud)
//             that mDNS can't auto-discover; manual rows can be removed from their context menu.
//
import SwiftUI
import SiliconScopeCore

/// Which device the detail pane is showing.
enum DeviceSelection: Hashable {
    case fleet               // at-a-glance overview of all remote machines
    case thisMac
    case remote(String)      // fleet machine id
}

struct SiliconScopeRootView: View {
    // Each of these is its own SwiftUI root (an NSHostingController popover, a sibling
    // Scene, or the window), so it must observe the scale keys itself — an environment
    // value injected upstream never arrives here. Read only to invalidate on change; the
    // tokens themselves read the store (see UIScale).
    @AppStorage(UIScale.zoomKey) private var uiZoom = 1.0
    @AppStorage(UIScale.densityKey) private var uiDensity = Density.standard.rawValue
    let monitor: SiliconScopeMonitor
    let fleet: FleetMonitor
    @Binding var selection: DeviceSelection?
    @State private var showAddMachine = false
    /// Pairing key of the machine being renamed; non-nil drives the rename prompt.
    @State private var renameKey: String?
    @State private var renameText = ""
    /// The machine whose QR code is shown.
    @State private var shownCode: (link: PairingLink, name: String)?
    /// Read so the fleet can tell whether its sidebar rows are on screen.
    @State private var columnVisibility: NavigationSplitViewVisibility = .automatic
    @State private var windowVisible = true

    /// Whether any fleet data is on screen: the window is visible, and either the sidebar (whose
    /// rows carry each machine's live summary) is open or a fleet pane is selected. With the
    /// sidebar collapsed on This Mac, nothing remote is shown, so nothing remote is polled (#71).
    /// Only an explicitly collapsed sidebar counts as hidden; `.automatic` is treated as shown,
    /// so an uncertain state errs toward polling rather than toward a stale row.
    private var fleetOnScreen: Bool {
        guard windowVisible else { return false }
        if columnVisibility != .detailOnly { return true }
        if case .thisMac = selection ?? .thisMac { return false }
        return true
    }

    private var showsThisMac: Bool {
        if case .thisMac = selection ?? .thisMac { return true }
        return false
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            List(selection: $selection) {
                Section("Devices") {
                    Label("Fleet", systemImage: "square.grid.2x2")
                        .tag(DeviceSelection.fleet)
                    Label("This Mac", systemImage: "laptopcomputer")
                        .tag(DeviceSelection.thisMac)
                    ForEach(fleet.entries) { entry in
                        DeviceSidebarRow(
                            entry: entry,
                            onUnpair: { fleet.poller.unpair(name: $0) },
                            onRemove: { fleet.poller.remove(name: entry.pairingKey) },
                            onRename: {
                                renameKey = entry.pairingKey
                                // Seed the field with the name on screen, so renaming is an edit
                                // rather than a blank prompt — and clearing it restores that name.
                                renameText = entry.displayName
                            },
                            onShowCode: { shownCode = ($0, entry.displayName) }
                        )
                        .tag(DeviceSelection.remote(entry.id))
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 215, max: 280)
            .safeAreaInset(edge: .bottom) {
                VStack(alignment: .leading, spacing: Space.row) {
                    if fleet.entries.isEmpty {
                        Label("Searching for agents…", systemImage: "antenna.radiowaves.left.and.right")
                            .font(Theme.font(.caption)).foregroundStyle(.secondary)
                    }
                    // Removing a live machine only hides it, so the way back must be visible from
                    // the same place. A row that can disappear with no affordance to restore it is
                    // a trap; this appears only while something is actually hidden.
                    let hidden = fleet.poller.hiddenMachines
                    if !hidden.isEmpty {
                        Menu {
                            ForEach(hidden, id: \.self) { name in
                                Button(name) { fleet.poller.restoreHidden(name) }
                            }
                            Divider()
                            Button("Show all") { fleet.poller.restoreAllHidden() }
                        } label: {
                            Label("\(hidden.count) removed", systemImage: "eye.slash")
                                .font(Theme.font(.caption)).frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .menuStyle(.borderlessButton).foregroundStyle(.secondary)
                        .help("Machines you removed from this list. They are still on the network — pick one to show it again.")
                    }
                    Button { showAddMachine = true } label: {
                        Label("Add machine…", systemImage: "plus")
                            .font(Theme.font(.caption)).frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
                    .help("Add an off-LAN machine (Tailscale / VPN / cloud) that isn't auto-discovered")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Space.section).padding(.bottom, Space.card)
            }
            .sheet(isPresented: $showAddMachine) {
                AddMachineSheet(
                    onAdd: { name, host, port in fleet.poller.addManual(name: name, host: host, port: port) },
                    onPairingLink: { fleet.poller.applyPairingLink($0) }
                )
            }
            .sheet(isPresented: Binding(get: { shownCode != nil }, set: { if !$0 { shownCode = nil } })) {
                if let code = shownCode {
                    VStack(spacing: 0) {
                        PairingCodeView(link: code.link, name: code.name)
                        Button("Done") { shownCode = nil }.keyboardShortcut(.defaultAction).padding(.bottom)
                    }
                }
            }
            // Renaming is a one-field edit, so it gets a prompt rather than a sheet. Bound to the
            // pairing key, not to a row: the list re-sorts under the prompt the moment the name
            // changes, and an index would then point at a different machine.
            .alert("Rename machine", isPresented: Binding(get: { renameKey != nil },
                                                          set: { if !$0 { renameKey = nil } })) {
                TextField("Name", text: $renameText)
                Button("Save") {
                    if let key = renameKey { fleet.poller.rename(renameText, forPairingKey: key) }
                    renameKey = nil
                }
                Button("Cancel", role: .cancel) { renameKey = nil }
            } message: {
                Text("A name for this Mac's own list. Leave it empty to go back to the name the machine reports.")
            }
        } detail: {
            switch selection ?? .thisMac {
            case .fleet:
                FleetOverviewView(fleet: fleet,
                                  onSelect: { selection = .remote($0) },
                                  onSelectLocal: { selection = .thisMac })
            case .thisMac:
                DashboardContainer(monitor: monitor)
                    .frame(minWidth: Layout.Surface.mainWindowMin.width, minHeight: Layout.Surface.mainWindowMin.height)
            case .remote(let id):
                FleetMachineDetailView(fleet: fleet, machineID: id)
            }
        }
        // The monitor samples on demand, and the biggest term in its demand is whether this
        // window is on screen (#13). Observed HERE, at the window root, because the panes below
        // come and go with the sidebar selection — an observer inside one of them stops reporting
        // the moment another is selected. See WindowVisibilityObserver. The fleet polls on the
        // same signal, narrowed to what the window is showing: see `fleetOnScreen` (#71).
        .background(WindowVisibilityObserver { visible in
            monitor.windowVisible = visible
            windowVisible = visible
        })
        .onChange(of: fleetOnScreen, initial: true) { _, onScreen in fleet.poller.watching = onScreen }
        // This Mac's dashboard demands only what its shown cards read; the other panes demand
        // everything. Waking the loop on a switch means the pane opens on a fresh tick rather than
        // on values carried forward from before the switch.
        .onChange(of: showsThisMac, initial: true) { _, onThisMac in
            monitor.windowShowsThisMac = onThisMac
            monitor.wakeSamplingLoop()
        }
    }
}

/// One remote machine in the Devices sidebar: status dot, hostname, lock state, and a one-line
/// metric summary. Right-click to forget the pairing.
private struct DeviceSidebarRow: View {
    let entry: FleetEntry
    let onUnpair: (String) -> Void
    let onRemove: () -> Void
    let onRename: () -> Void
    let onShowCode: (PairingLink) -> Void

    var body: some View {
        HStack(spacing: Space.row) {
            Circle().fill(entry.status.color).frame(width: Layout.Dot.status, height: Layout.Dot.status)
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
        .help(entry.problemText() ?? "")   // the row has room for a few words of it
        .contextMenu {
            // Naming is a viewer-side label only — it writes a nickname keyed by the pairing key,
            // never the key itself, so the token and the pinned certificate survive it (#55).
            Button("Rename…") { onRename() }
            if let link = entry.pairingLink { Button("Show QR Code") { onShowCode(link) } }
            Divider()
            if !needsPairing {
                Button("Forget pairing", role: .destructive) { onUnpair(entry.pairingKey) }
            }
            // A machine found on the LAN keeps advertising itself, so removing one also records
            // "don't list this one", and the sidebar offers it back (FleetHiddenStore).
            Button("Remove machine", role: .destructive) { onRemove() }
        }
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
