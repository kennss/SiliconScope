//
//  File:      DashboardContainer.swift
//  Created:   2026-06-08
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Hosts the shared DashboardView for this Mac: picks the live monitor or a replayed recording, pins the record
//             or replay bar under it, and stops rendering while the window is off screen (WindowVisibilityObserver).
//  Notes:     Moved out of DashboardView.swift, which is in SiliconScopeUI now and is used by the iPad app too. What only a Mac
//             can do from a card (menu-bar pins, hiding, killing a process) is handed in by `macCardControls` and `onKill`.
//
import SwiftUI
import AppKit
import UniformTypeIdentifiers
import SiliconScopeCore

/// Reports the hosting window's on-screen visibility (occlusion + miniaturize). Two things hang
/// off this, and they were added in that order:
///
/// 1. The dashboard stops re-rendering its live charts when it is not on screen.
/// 2. The monitor stops SAMPLING what the hidden window was the only consumer of.
///
/// ⚠️ (2) is attached at the WINDOW root (SiliconScopeRootView), not here. The first version
/// hung it off this dashboard, which the sidebar unmounts whenever Fleet or a remote machine is
/// selected — and the selection survives the window closing. The monitor's flag then froze at
/// whatever it last held: closing the window from the Fleet pane kept sampling everything, and a
/// window hidden on This Mac and reopened on Fleet would have shown the Fleet overview's This Mac
/// tile values carried forward from before it was hidden. Visibility is a property of the window.
///
/// ⚠️ The comment here used to say the data layer was ~0.6% CPU and the chart rendering
/// "essentially the entire footprint". Re-measured on macOS 27.0 with a release build, that is no
/// longer true: window open 7.1%, minimised 4.5%, closed 4.2% — the gating works, and what is
/// left is almost entirely the samplers. Dropping the tick rate confirmed it (1.0 s → 4.2%,
/// 4.0 s → 1.9%, so ~31 ms of CPU per full tick). Hence (2), which is the half of #13 that the
/// first pass promised and did not deliver.
struct WindowVisibilityObserver: NSViewRepresentable {
    let onChange: (Bool) -> Void
    func makeNSView(context: Context) -> NSView { NSView() }
    func updateNSView(_ nsView: NSView, context: Context) {
        // updateNSView runs on the main actor; by now the view is in a window (nil on the first
        // call before insertion — attach() no-ops until a window exists, then latches once).
        context.coordinator.attach(nsView.window, onChange)
    }
    func makeCoordinator() -> Coordinator { Coordinator() }

    // NSObject + selector observers (not closure blocks) so nothing non-Sendable is captured.
    // @MainActor so it may read the window's main-actor state; window notifications post on main.
    @MainActor final class Coordinator: NSObject {
        private weak var window: NSWindow?
        private var onChange: ((Bool) -> Void)?
        func attach(_ window: NSWindow?, _ onChange: @escaping (Bool) -> Void) {
            guard let window, self.window == nil else { return }
            self.window = window
            self.onChange = onChange
            let nc = NotificationCenter.default
            // Recompute on occlusion / (de)miniaturize, and on becoming key/main so a re-opened
            // window (ordered back in) resumes live rendering.
            for name in [NSWindow.didChangeOcclusionStateNotification,
                         NSWindow.didMiniaturizeNotification,
                         NSWindow.didDeminiaturizeNotification,
                         NSWindow.didBecomeKeyNotification,
                         NSWindow.didBecomeMainNotification] {
                nc.addObserver(self, selector: #selector(report), name: name, object: window)
            }
            // A CLOSED (ordered-out) window does NOT post an occlusion change and its
            // occlusionState stays `.visible`, so without this the dashboard keeps re-rendering
            // full-rate to a hidden window (measured: ~685 Energy Impact with the window closed).
            nc.addObserver(self, selector: #selector(reportHidden), name: NSWindow.willCloseNotification, object: window)
            report()
        }
        @objc private func report() {
            guard let w = window else { return }
            // isVisible is false for a closed/ordered-out window (occlusionState alone is not enough).
            onChange?(w.isVisible && w.occlusionState.contains(.visible) && !w.isMiniaturized)
        }
        // willClose fires before the window leaves screen (isVisible may still be true), so force hidden.
        @objc private func reportHidden() { onChange?(false) }
        deinit { NotificationCenter.default.removeObserver(self) }
    }
}

// Hosts the dashboard: chooses the data source (live monitor or session replay), builds the
// DashboardState in its body so @Observable / playhead changes re-render, and pins the matching
// bottom bar (RecordBar live, ReplayBar in replay). Enters replay via ⌘O (notification) or a
// dropped .ssrec; exits back to live from the ReplayBar. While the window is off-screen it shows
// a frozen last frame and reads nothing from the monitor, so live updates stop re-rendering.
struct DashboardContainer: View {
    let monitor: SiliconScopeMonitor
    @State private var replay: ReplayController?
    @State private var loadError: String?
    @State private var dashVisible = true        // false when the window is occluded or minimized
    @State private var frozen: DashboardState?   // last live frame, shown (not re-rendered) while hidden
    @AppStorage(DashboardCardVisibility.key) private var hiddenCards = ""

    var body: some View {
        content
            .macCardControls()
            .background(WindowVisibilityObserver { visible in
                // Capture the last live frame as we go off-screen so the frozen branch has it.
                if !visible && dashVisible { frozen = DashboardState(live: monitor) }
                dashVisible = visible
            })
            .onReceive(NotificationCenter.default.publisher(for: .openSiliconScopeRecording)) { note in
                if let url = note.userInfo?["url"] as? URL { open(url) }
            }
            .onDrop(of: [.fileURL], isTargeted: nil, perform: handleDrop)
            // A card brought back must open on a fresh reading, not on a value carried forward
            // from when it was hidden — the next tick widens demand to cover it.
            .onChange(of: hiddenCards) { _, _ in monitor.wakeSamplingLoop() }
            .alert("Couldn't open recording",
                   isPresented: Binding(get: { loadError != nil }, set: { if !$0 { loadError = nil } })) {
                Button("OK") { loadError = nil }
            } message: { Text(loadError ?? "") }
            .sheet(isPresented: Binding(get: { monitor.focusedPID != nil && replay == nil },
                                        set: { if !$0 { monitor.endFocus() } })) {
                InspectorView(monitor: monitor)
            }
    }

    @ViewBuilder private var content: some View {
        if let replay {
            DashboardView(state: replay.state, onBenchmark: nil)
                .safeAreaInset(edge: .bottom, spacing: Space.none) {
                    ReplayBar(controller: replay, onExit: { self.replay = nil })
                }
        } else if dashVisible {
            DashboardView(state: DashboardState(live: monitor),
                          onBenchmark: { Task { await monitor.runBenchmark() } },
                          onInspect: { monitor.focus($0.pid) },
                          onKill: { process, force in
                              if force { ProcessControl.forceKill(pid: process.pid) }
                              else { ProcessControl.terminate(pid: process.pid) }
                          })
                .safeAreaInset(edge: .bottom, spacing: Space.none) { RecordBar(monitor: monitor) }
        } else {
            // Off-screen: render the frozen last frame, reading nothing from the monitor, so
            // per-tick snapshot changes no longer trigger chart re-renders. (Recording keeps
            // running in the monitor loop regardless; the menu bar stays live via its own sync.)
            DashboardView(state: frozen ?? DashboardState(live: monitor), onBenchmark: nil)
        }
    }

    private func open(_ url: URL) {
        do { replay = ReplayController(recording: try SessionReader.load(url), sourceURL: url) }
        catch { replay = nil; loadError = Self.message(for: error) }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let p = providers.first(where: { $0.canLoadObject(ofClass: URL.self) }) else { return false }
        _ = p.loadObject(ofClass: URL.self) { url, _ in
            guard let url, url.pathExtension == "ssrec" else { return }
            DispatchQueue.main.async { open(url) }
        }
        return true
    }

    private static func message(for error: Error) -> String {
        switch error as? SessionReader.LoadError {
        case .empty:                    return "The file is empty."
        case .missingMeta:              return "Not a SiliconScope recording (missing header)."
        case .noFrames:                 return "The recording has no frames."
        case .unsupportedVersion(let v): return "Recorded by a newer SiliconScope (format v\(v))."
        case nil:                       return error.localizedDescription
        }
    }
}
