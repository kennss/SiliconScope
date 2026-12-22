//
//  File:      DashboardView.swift
//  Created:   2026-06-08
//  Updated:   2026-12-22
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Full-window dashboard. Header (chip, cores, SoC power, battery), then
//             CPU + GPU side by side, combined Memory|Bandwidth and Network|Disk cards
//             (btop-style vertical split), a Sensors accordion, and the process table.
//  Notes:     No separate Power/Thermal cards — power lives in the header, temperature
//             in the Sensors card. Combined cards split left/right with a Divider.
//             allWarnings() adds context-aware banners (bandwidth-bound, GPU throttle)
//             on top of the snapshot's own data-level warnings.
//             Any card can be hidden (DashboardCardVisibility, key "dashboard.hiddenCards");
//             the monitor then stops measuring what only hidden cards read.
//             Rows share the window's spare height (FillingRows): charts and lists grow with it.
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
                          onInspect: { monitor.focus($0.pid) })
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

/// Where the dashboard's data comes from: the local Mac (all cards) or a remote fleet agent
/// (only the hardware cards a Mac agent sends — no network/disk/process/AI-runtime).
enum DashboardMode { case local, remote }

struct DashboardView: View {
    let state: DashboardState
    var mode: DashboardMode = .local
    var onBenchmark: (() -> Void)? = nil   // nil → replay: hides the benchmark control + process kill
    var onInspect: ((ProcessRow) -> Void)? = nil   // nil → replay: process inspection disabled
    @State private var dismissedWarnings: Set<String> = []   // user-dismissed warnings (until the episode ends)
    @State private var shownWarnings: [SystemSnapshot.Warning] = []   // DEBOUNCED (lingering) set actually displayed
    @State private var warningClearTask: Task<Void, Never>? = nil     // pending "hide after linger" task
    @AppStorage("showWarningBanner") private var showWarningBanner = true   // #18: let sysmon users opt out of the banner
    @AppStorage(DashboardCardVisibility.key) private var hiddenCards = ""

    private var cards: DashboardCardVisibility { DashboardCardVisibility(storage: hiddenCards) }

    /// Whether a row has anything to show.
    private func shows(_ a: DashboardCard, _ b: DashboardCard) -> Bool { cards.isShown(a) || cards.isShown(b) }

    var body: some View {
        let s = state
        let snapshot = s.snapshot
        let warnings = allWarnings(s)
        // shownWarnings is the DEBOUNCED set (lingers a few seconds after the condition clears) so an
        // oscillating pressure/throttle never makes the banner flicker in and out (#18).
        let visibleWarnings = shownWarnings.filter { !dismissedWarnings.contains(Self.warningKey($0)) }
        GeometryReader { viewport in
            ScrollView {
                FillingRows(viewportHeight: viewport.size.height - 2 * Space.card, spacing: Space.tight) {
                    HeaderView(topology: s.topology, power: snapshot.power, battery: snapshot.battery)

                    // Every card can be hidden (Settings › Dashboard, or its header's context menu). A
                    // row keeps its pairing: when one card of a pair is hidden the other takes the full
                    // width, and a row whose cards are both hidden is left out. Each card sits under
                    // the same `if` that DashboardCardVisibility.demand reads, so what is drawn and
                    // what is measured are decided by one list.
                    if cards.allHidden {
                        Text("Every card is hidden. Show them again in Settings › Dashboard, or right-click a card's title to hide it.")
                            .font(Theme.font(.body)).foregroundStyle(Theme.dim)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(Space.card)
                    } else if mode == .remote && !s.remoteReportsEverything {
                        // Remote Mac on an agent that predates runtime/process reporting: only the cards
                        // it can fill, re-paired into 3 rows. A current agent reports everything and takes
                        // the full layout below, read-only (#56).
                        //
                        // The one runtime fact that DOES cross the wire is the decode rate, when a local
                        // runtime there reports one. It gets its own strip rather than a card: this Mac's
                        // AI Runtime card is a live poll of a runtime we can reach, and a remote agent's
                        // last-finished-prediction is a different claim that must not borrow its frame.
                        if let r = s.remoteTokenRate { RemoteGenerationStrip(rate: r) }
                        if shows(.aiWorkload, .accelerators) {
                            HStack(alignment: .top, spacing: Space.row) {
                                if cards.isShown(.aiWorkload) {
                                    AIWorkloadCard(snapshot: snapshot, bottleneck: s.bottleneck, ceilingGBs: s.bandwidthCeilingGBs,
                                                   cpuThrottling: s.cpuThrottling, cpuClockDrop: s.cpuClockDropFraction,
                                                   gpuThrottling: s.gpuThrottling, gpuClockDrop: s.gpuClockDropFraction,
                                                   memoryRisk: s.memoryRisk, activity: s.activity,
                                                   onInspect: nil, allowKill: false)
                                        .hideable(.aiWorkload)
                                }
                                if cards.isShown(.accelerators) {
                                    AcceleratorCard(gpu: snapshot.gpu, power: snapshot.power, bandwidth: snapshot.bandwidth, ane: snapshot.ane,
                                                    anePeak: s.anePeakWatts, mediaPeak: s.mediaPeakGBs,
                                                    gpuHistory: s.history.gpu, gpuMemHistory: s.history.gpuMem,
                                                    mediaHistory: s.history.media, aneHistory: s.history.ane,
                                                    aneActiveHistory: s.history.aneActive,
                                                    throttling: s.gpuThrottling)
                                        .hideable(.accelerators)
                                }
                            }
                            .growing(from: Layout.Row.graphed)
                            .fillsSpareHeight(2)
                        }
                        if shows(.cpu, .memoryBandwidth) {
                            HStack(alignment: .top, spacing: Space.row) {
                                if cards.isShown(.cpu) {
                                    CPUCard(cpu: snapshot.cpu, topology: s.topology,
                                            eHistory: s.history.eCPU, pHistory: s.history.pCPU,
                                            throttling: s.cpuThrottling, clockDrop: s.cpuClockDropFraction)
                                        .hideable(.cpu)
                                }
                                if cards.isShown(.memoryBandwidth) {
                                    MemoryBandwidthCard(memory: snapshot.memory, bandwidth: snapshot.bandwidth,
                                                        bandwidthPeak: s.bandwidthPeakGBs,
                                                        memHistory: s.history.memory, bwHistory: s.history.bandwidth)
                                        .hideable(.memoryBandwidth)
                                }
                            }
                            .frame(minHeight: Layout.Row.dense, maxHeight: .infinity)
                            .fillsSpareHeight(1)
                        }
                        // Network & Disk appears only when the agent sent throughput — an older agent
                        // did not, and a card of zeros would say the machine was idle (#56).
                        let showsIO = s.remoteHasIO && cards.isShown(.networkDisk)
                        if cards.isShown(.sensors) || showsIO {
                            HStack(alignment: .top, spacing: Space.row) {
                                if cards.isShown(.sensors) {
                                    SensorsCard(temperature: snapshot.temperature, thermal: snapshot.thermal,
                                                groupHistory: s.history.sensorGroups)
                                        .hideable(.sensors)
                                }
                                if showsIO {
                                    NetworkDiskCard(network: snapshot.network, disk: snapshot.disk,
                                                    downHistory: s.history.netDown, upHistory: s.history.netUp,
                                                    readHistory: s.history.diskRead, writeHistory: s.history.diskWrite)
                                        .hideable(.networkDisk)
                                }
                            }
                            .frame(minHeight: Layout.Row.sensorsNarrow, maxHeight: .infinity)
                            .fillsSpareHeight(1)
                        }
                    } else {

                    // A remote machine's decode rate is its agent's last finished prediction — a
                    // different claim from the AI Runtime card's live poll, so it keeps its own strip.
                    if mode == .remote, let r = s.remoteTokenRate { RemoteGenerationStrip(rate: r) }

                    // AI cockpit pair, side by side (matches the rest of the 2-column grid and
                    // saves a stacked row of vertical space).
                    if shows(.aiWorkload, .aiRuntime) {
                        HStack(alignment: .top, spacing: Space.row) {
                            if cards.isShown(.aiWorkload) {
                                AIWorkloadCard(snapshot: snapshot,
                                               bottleneck: s.bottleneck,
                                               ceilingGBs: s.bandwidthCeilingGBs,
                                               cpuThrottling: s.cpuThrottling,
                                               cpuClockDrop: s.cpuClockDropFraction,
                                               gpuThrottling: s.gpuThrottling,
                                               gpuClockDrop: s.gpuClockDropFraction,
                                               memoryRisk: s.memoryRisk,
                                               activity: s.activity,
                                               onInspect: onInspect,
                                               allowKill: onBenchmark != nil)
                                    .hideable(.aiWorkload)
                            }
                            if cards.isShown(.aiRuntime) {
                                AIRuntimeCard(runtime: snapshot.aiRuntime,
                                              api: snapshot.runtimeAPI,
                                              budget: snapshot.memoryBudget,
                                              memoryRisk: s.memoryRisk,
                                              cpuOffloadLikely: snapshot.aiCPUOffloadLikely,
                                              likelyEngine: snapshot.likelyAIEngine,
                                              isBenchmarking: s.isBenchmarking,
                                              benchmark: s.benchmark,
                                              benchmarkError: s.benchmarkError,
                                              onBenchmark: onBenchmark ?? {},
                                              allowBenchmark: onBenchmark != nil,
                                              isRemote: mode == .remote)
                                    .hideable(.aiRuntime)
                            }
                        }
                        .frame(minHeight: Layout.Row.aiCockpit)
                    }

                    if shows(.cpu, .accelerators) {
                        HStack(spacing: Space.row) {
                            if cards.isShown(.cpu) {
                                CPUCard(cpu: snapshot.cpu, topology: s.topology,
                                        eHistory: s.history.eCPU, pHistory: s.history.pCPU,
                                        throttling: s.cpuThrottling, clockDrop: s.cpuClockDropFraction)
                                    .hideable(.cpu)
                            }
                            if cards.isShown(.accelerators) {
                                AcceleratorCard(gpu: snapshot.gpu, power: snapshot.power, bandwidth: snapshot.bandwidth, ane: snapshot.ane,
                                                anePeak: s.anePeakWatts, mediaPeak: s.mediaPeakGBs,
                                                gpuHistory: s.history.gpu, gpuMemHistory: s.history.gpuMem,
                                                mediaHistory: s.history.media, aneHistory: s.history.ane,
                                                aneActiveHistory: s.history.aneActive,
                                                throttling: s.gpuThrottling)
                                    .hideable(.accelerators)
                            }
                        }
                        // Not content-driven: the wells absorb content changes, so the card size stays put.
                        .growing(from: Layout.Row.wells)
                        .fillsSpareHeight(2)
                    }

                    if shows(.memoryBandwidth, .networkDisk) {
                        HStack(alignment: .top, spacing: Space.row) {
                            if cards.isShown(.memoryBandwidth) {
                                MemoryBandwidthCard(memory: snapshot.memory, bandwidth: snapshot.bandwidth,
                                                    bandwidthPeak: s.bandwidthPeakGBs,
                                                    memHistory: s.history.memory, bwHistory: s.history.bandwidth)
                                    .hideable(.memoryBandwidth)
                            }
                            if cards.isShown(.networkDisk) {
                                NetworkDiskCard(network: snapshot.network, disk: snapshot.disk,
                                                downHistory: s.history.netDown, upHistory: s.history.netUp,
                                                readHistory: s.history.diskRead, writeHistory: s.history.diskWrite)
                                    .hideable(.networkDisk)
                            }
                        }
                        // minHeight, no ideal height: both cards here are graphless — their trends live
                        // INSIDE the sections, so unlike the CPU/GPU fill-graph row above their natural
                        // height comes from the content. The dense Memory column's intrinsic height (~188pt, a
                        // constant row set) can exceed a fixed 176 by a few points under some macOS versions'
                        // text metrics and spill into the CPU card (#25, a re-run of #23). Growing to fit the
                        // content makes the overflow structurally impossible — same pattern as the row-1 pair.
                        // It takes the smallest share of spare height: only its charts can use it.
                        .frame(minHeight: Layout.Row.dense, maxHeight: .infinity)
                        .fillsSpareHeight(1)
                    }

                    if shows(.sensors, .processes) {
                        HStack(spacing: Space.row) {
                            if cards.isShown(.sensors) {
                                SensorsCard(temperature: snapshot.temperature, thermal: snapshot.thermal,
                                            groupHistory: s.history.sensorGroups)
                                    .hideable(.sensors)
                            }
                            if cards.isShown(.processes) {
                                ProcessCard(processes: snapshot.processes, allowKill: onBenchmark != nil, onInspect: onInspect,
                                            note: mode == .remote ? "top processes on that machine" : nil)
                                    .hideable(.processes)
                            }
                        }
                        // An explicit resting height, not a bare minHeight: the Processes card scrolls its
                        // list INTERNALLY, and measured without one the whole list would expand and
                        // balloon the page.
                        .growing(from: Layout.Row.scrolling)
                        .fillsSpareHeight(2)
                    }
                    }
                }
                .padding(Space.card)
            }
        }
        .background(Theme.bg)
        .foregroundStyle(Theme.text)
        // Warnings (memory-pressure / GPU-throttle) float as an OVERLAY at the top — shown for as
        // long as the condition holds, never inserted inline, so the cards never reflow/jump (#16).
        // It sits over the header (the least-critical row) while active and slides away when the
        // condition clears; the per-condition detail also lives persistently in the cards
        // (Memory pressure %, AI Workload thermal verdict).
        .overlay(alignment: .top) {
            if showWarningBanner && !visibleWarnings.isEmpty {
                WarningBanner(warnings: visibleWarnings,
                              onDismiss: { dismissedWarnings.insert(Self.warningKey($0)) })
                    .padding(.horizontal, Space.card)
                    .padding(.top, Space.row)
                    .frame(maxWidth: 620)
                    .shadow(color: .black.opacity(0.35), radius: 10, y: 3)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: visibleWarnings.isEmpty)
        // Debounce (#18): keep the banner up while active; when the condition clears, linger 4 s before
        // hiding so a brief oscillation doesn't respawn it — a recurrence within the window cancels the
        // hide. Replaces the old "forget the dismissal the instant it clears", which caused the flicker.
        .onChange(of: warnings) { _, now in
            if now.isEmpty {
                if warningClearTask == nil {
                    warningClearTask = Task { @MainActor in
                        try? await Task.sleep(for: .seconds(4))
                        guard !Task.isCancelled else { return }
                        shownWarnings = []; dismissedWarnings = []; warningClearTask = nil
                    }
                }
            } else {
                warningClearTask?.cancel(); warningClearTask = nil
                shownWarnings = now
                dismissedWarnings.formIntersection(Set(now.map(Self.warningKey)))
            }
        }
    }

    // Stable key per warning condition — strip digits so live values in the message (e.g. the GPU
    // clock MHz in the throttle text) don't make a persisting warning look like a brand-new one.
    private static func warningKey(_ w: SystemSnapshot.Warning) -> String {
        "\(w.level)|" + w.message.filter { !$0.isNumber }
    }

    private func allWarnings(_ s: DashboardState) -> [SystemSnapshot.Warning] {
        // Bandwidth-bound is no longer a banner alert — it's the AI Workload verdict
        // (AIWorkloadCard). The banner keeps only the data-level + throttle alarms.
        var warnings = s.snapshot.warnings
        // Swapping is the memory alert: swap-out sustained over the last seconds (#88), the same
        // verdict that sends the macOS notification — so the banner and the notification agree.
        if s.memoryRisk == .swapping, s.snapshot.memory.pressure != .critical {
            warnings.append(.init(level: .critical, message: "Memory swapping — unified memory is full"))
        }
        if s.gpuThrottling {
            let level: SystemSnapshot.Warning.Level = s.snapshot.thermal.pressure == .critical ? .critical : .warning
            warnings.append(.init(level: level,
                                  message: String(format: "GPU throttling — clock %.0f MHz (-%.0f%% vs peak)",
                                                   s.snapshot.gpu.freqMHz, s.gpuClockDropFraction * 100)))
        }
        return warnings
    }
}

/// Gives a dashboard card its header's "Hide" item. Writes the stored set directly, so the change
/// reaches every @AppStorage reader (this view, Settings, the container that wakes the monitor).
private extension View {
    func hideable(_ card: DashboardCard) -> some View {
        environment(\.cardHideAction, CardHideAction {
            DashboardCardVisibility.setShown(card, false, in: .standard)
        })
    }
}

// MARK: - Header

private struct HeaderView: View {
    let topology: CPUTopology?
    let power: PowerSample
    let battery: BatteryInfo

    /// SF Symbols' battery levels, nearest quarter; the bolt variant while charging.
    private var batterySymbol: String {
        if battery.isCharging { return "battery.100percent.bolt" }
        switch battery.percent {
        case 88...:   return "battery.100percent"
        case 63..<88: return "battery.75percent"
        case 38..<63: return "battery.50percent"
        case 13..<38: return "battery.25percent"
        default:      return "battery.0percent"
        }
    }
    // Menu-bar pin: derived from the item store, not a stored Bool (#27, §4.4).
    @ObservedObject private var menuBarItems = MenuBarItemsModel.shared

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.card) {
            Text("SiliconScope").font(Theme.font(.headline, .strong))
            if let t = topology {
                if !t.chipName.isEmpty {
                    Text(t.chipName).font(Theme.font(.body)).foregroundStyle(Theme.dim)
                }
                Text("\(t.eCoreCount + t.pCoreCount) cores · \(t.coreSummary)")
                    .font(Theme.font(.body)).foregroundStyle(Theme.faint)
            }
            Spacer()
            // The SoC's watts where they are live; otherwise the whole Mac's, labelled "system" —
            // see PowerSample.headerFigure (#65).
            let figure = power.headerFigure
            if let label = figure.label {
                Text(label).font(Theme.font(.detail)).foregroundStyle(Theme.faint).lineLimit(1)
                    .help(figure.help ?? "")
            }
            Text(figure.value)
                .font(Theme.font(.emphasis)).foregroundStyle(Theme.dim)
                .help(figure.help ?? "")
            if battery.hasBattery {
                HStack(spacing: Space.tight) {
                    // The percentage needs its own sign: the square after it is the menu-bar pin,
                    // so without a battery glyph nothing on screen said what "80%" measured.
                    Image(systemName: batterySymbol)
                        .font(.system(size: Icon.large))
                        .foregroundStyle(battery.isCharging ? Theme.heat(0.2) : Theme.dim)
                    Text(verbatim: "\(Int(battery.percent.rounded()))%")
                        .font(Theme.font(.emphasis))
                        .foregroundStyle(battery.percent < 20 ? Theme.heat(1) : Theme.text)
                    MenuBarPin(isOn: menuBarItems.pin(.battery))
                }
                .help(battery.isCharging ? "Battery charge — charging" : "Battery charge")
            }
        }
        .padding(.horizontal, Space.tight)
        .padding(.top, Space.hair)
    }
}

private struct WarningBanner: View {
    let warnings: [SystemSnapshot.Warning]
    var onDismiss: ((SystemSnapshot.Warning) -> Void)? = nil

    var body: some View {
        VStack(spacing: Space.tight) {
            ForEach(warnings) { warning in
                let critical = warning.level == .critical
                HStack(spacing: Space.card) {
                    Image(systemName: critical ? "exclamationmark.triangle.fill" : "exclamationmark.circle.fill")
                        .font(.system(size: Icon.large))
                    Text(warning.message).font(Theme.font(.body, .strong))
                    Spacer()
                    if let onDismiss {
                        Button { onDismiss(warning) } label: {
                            Image(systemName: "xmark").font(.system(size: Icon.medium, weight: .bold)).opacity(0.65)
                        }
                        .buttonStyle(.plain)
                        .help("Dismiss until it clears")
                    }
                }
                .foregroundStyle(critical ? Palette.State.critical.color : Palette.State.warn.color)
                .padding(.horizontal, Space.section).padding(.vertical, Space.row)
                .background {
                    // Opaque base so the floating banner cleanly covers the header behind it
                    // (no see-through blending), with the alert tint layered on top.
                    RoundedRectangle(cornerRadius: Radius.panel).fill(Theme.panel)
                        .overlay(RoundedRectangle(cornerRadius: Radius.panel)
                            .fill((critical ? Color.red : Color.orange).opacity(0.18)))
                }
                .overlay(RoundedRectangle(cornerRadius: Radius.panel)
                    .strokeBorder((critical ? Color.red : Color.orange).opacity(0.5), lineWidth: 1))
            }
        }
    }
}

// MARK: - AI Workload (hero)

/// The hero card: a per-engine STATE summary — "where is the work landing, and what limits it?"
/// Replaces the old repeated raw numbers (Mem BW / GPU %, already shown in their own cards) with
/// three descriptive, colour-coded states (CPU / GPU-Media-ANE / Memory) built from existing verdicts.
/// Keeps the AI-workload lens: the GPU line surfaces ANE / Media activity, not just a GPU percent.
private struct AIWorkloadCard: View {
    let snapshot: SystemSnapshot
    let bottleneck: Bottleneck
    let ceilingGBs: Double
    let cpuThrottling: Bool
    let cpuClockDrop: Double
    let gpuThrottling: Bool
    let gpuClockDrop: Double
    let memoryRisk: MemoryBudget.Risk
    /// Latched activity — the WORDS come from here, the numbers from `snapshot`. A raw threshold on
    /// a live sample made the GPU row alternate active/idle every tick around its busy line.
    let activity: EngineActivity
    var onInspect: ((ProcessRow) -> Void)? = nil   // tap the top process → focus it in the Inspector
    var allowKill = false                           // false in replay — recorded PIDs are stale
    @State private var pendingKill: ProcessRow?
    @State private var pendingForce = false

    private let alertColor  = Palette.State.critical.color   // throttle / swapping
    private let amberColor  = Palette.State.warn.color       // pressure
    // Rule 1: an engine that is working lights up in ITS OWN colour. Using GPU green for "CPU
    // Active" made green mean both "the GPU" and "busy", which is the collision the palette exists
    // to prevent — and per-subsystem colour says more, not less.
    private var cpuActiveColor: Color { Palette.pCPU.color }
    private var gpuActiveColor: Color { Palette.gpu.color }
    private var aneColor: Color    { MetricPalette.aneC }    // purple — ANE
    private var mediaColor: Color  { MetricPalette.mediaC }  // orange — media engine

    private var topProcess: ProcessRow? { snapshot.processes.max(by: { $0.cpuPercent < $1.cpuPercent }) }

    // The card's headline: a semantic read of what the AI workload actually is (ANE/CoreML vs an LLM
    // on Metal vs GPU+video vs idle). Uses GENUINE-compute thresholds (aneWatts / aiModelActive /
    // gpuComputeBusy), NOT likelyAIEngine's loose 0.25 GPU hint — so it never contradicts the GPU row
    // below (light desktop GPU at ~idle watts must read Idle here, exactly as it does there).
    private var aiVerdict: (Color, String) {
        if snapshot.aneBusy { return (aneColor, "ANE (CoreML)") }
        if snapshot.aiModelActive        { return (gpuActiveColor, "LLM (GPU/Metal)") }
        if activity.gpu {
            return (gpuActiveColor, snapshot.bandwidth.mediaGBs > 0.5 ? "GPU active — incl. video" : "GPU active")
        }
        // Says what was measured. "Idle" sat above a CPU row reading "active" and read as a
        // contradiction; "No AI workload" would claim more than this verdict knows — it reads the
        // accelerators and loaded models, so CPU-only inference would pass unseen.
        return (Theme.dim, "GPU · ANE idle")
    }

    // CPU: throttled > active > idle. The top process is rendered separately (cpuRow) as an ACTIONABLE
    // element — describe the driver, and let the user act on it if they choose (never judge/suggest).
    private var cpuState: (Color, String) {
        // Lower case, like the engine rows below it ("active" / "idle" / "throttled").
        if cpuThrottling { return (alertColor, "throttled") }
        // Thresholds and their hysteresis live in `EngineActivity.Threshold`. They were 0.5 / 0.7
        // here — high enough that E-cores at 64 % with a process burning 199 % read as "Idle",
        // directly under the top process that said otherwise.
        return activity.cpu ? (cpuActiveColor, "active") : (Theme.dim, "idle")
    }

    // The accelerator cluster is shown as three EXPLICIT engine rows (GPU / ANE / Media) so each is
    // honestly labelled — no "ANE active" sitting under a "GPU" label. Each dot is coloured when its
    // engine does genuine work, dim when idle. This is the AI-workload lens: at a glance you see WHICH
    // engine a workload lands on (e.g. CoreML ASR → ANE active while the GPU stays idle).
    // ⚠️ The reading is shown in EVERY state, idle included. These rows used to print a verdict and
    // hide its evidence, so "GPU idle" beside a GPU card reading 12 % looked like a contradiction —
    // when the honest answer is that 12 % at 0.1 W and 389 MHz (the minimum clock) IS idle silicon,
    // and the numbers say so on sight. Instrument, not nanny: never assert a state without the
    // measurement that produced it.
    private var gpuEngine: (Color, String, String) {
        let reading = String(format: "%.0f%% · ", snapshot.gpu.usagePercent) + snapshot.power.gpuText()
        if gpuThrottling {
            return (alertColor, "throttled",
                    String(format: "%.0f MHz · −%.0f%%", snapshot.gpu.freqMHz, gpuClockDrop * 100))
        }
        return activity.gpu ? (gpuActiveColor, "active", reading) : (Theme.dim, "idle", reading)
    }
    private var aneEngine: (Color, String, String) {
        let reading = snapshot.aneText()
        return activity.ane ? (aneColor, "active", reading) : (Theme.dim, "idle", reading)
    }
    private var mediaEngine: (Color, String, String) {
        // The Media Engine's only evidence is its memory lane. On a chip that reads only a total
        // there is none, and "idle" would be a claim nobody measured.
        guard snapshot.bandwidth.hasRequestorSplit else { return (Theme.dim, "—", "total only") }
        let reading = String(format: "%.1f GB/s", snapshot.bandwidth.mediaGBs)
        return activity.media ? (mediaColor, "active", reading) : (Theme.dim, "idle", reading)
    }

    private var bwFraction: Double { ceilingGBs > 0 ? min(1, snapshot.bandwidth.totalGBs / ceilingGBs) : 0 }

    // Memory STATE: swapping > pressure > bandwidth-bound > normal. This row IS the bandwidth-vs-
    // ceiling read — surfaced as the qualitative "Bandwidth-bound" verdict below when traffic nears
    // the chip's spec ceiling (there is no separate numeric gauge) — plus sticky swap, which is
    // *shown* (not alarmed) per instrument-not-nanny.
    private var memState: (Color, String, String) {
        switch memoryRisk {
        case .swapping:
            return (alertColor, "Swapping", String(format: "pressure %.0f%%", snapshot.memory.pressurePercent))
        case .tight:
            return (amberColor, "Pressure", String(format: "%.0f%%", snapshot.memory.pressurePercent))
        case .ok where snapshot.memory.pressure == .warning:
            // The kernel's own level, which the Memory card's border and the banner already use:
            // with this row reading "Normal" beside an amber card, the screen said two things.
            return (amberColor, "Elevated", String(format: "pressure %.0f%%", snapshot.memory.pressurePercent))
        case .ok:
            if bwFraction > 0.7 {
                // BandwidthSampler's PMP-histogram fallback (see its file header) clamps
                // per-requestor values at a labeled "32GB/s" bucket and sums many requestor
                // channels into `totalGBs`, so it can read a high fraction of the chip's spec
                // ceiling without genuinely reflecting it — label it as an estimate rather than
                // assert precision the reading doesn't have.
                let label = snapshot.bandwidth.isEstimated ? "Bandwidth-bound (est.)" : "Bandwidth-bound"
                // Names the resource that is the limit, so it takes the bandwidth subsystem's
                // colour — not a warning colour. Being bandwidth-bound is a fact about the
                // workload, not a fault to flag.
                return (Palette.bandwidth.color, label, "near memory-BW ceiling")
            }
            let swapGB = Double(snapshot.memory.swapUsedBytes) / 1_073_741_824
            return (Theme.dim, "Normal", swapGB >= 0.5 ? String(format: "swap %.1f GB", swapGB) : "")
        }
    }

    var body: some View {
        Card(title: "AI Workload") {
            VStack(alignment: .leading, spacing: Space.hair) {
                // Headline: what the workload IS (semantic), above the per-engine breakdown.
                HStack(spacing: Space.card) {
                    Circle().fill(aiVerdict.0).frame(width: Layout.Dot.verdict, height: Layout.Dot.verdict)
                    Text(aiVerdict.1)
                        .font(Theme.font(.emphasis, .strong))
                        .foregroundStyle(aiVerdict.0)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }
                cpuRow()
                stateRow("GPU",   gpuEngine)
                stateRow("ANE",   aneEngine)
                stateRow("Media", mediaEngine)
                stateRow("Mem",   memState)
            }
        }
        .confirmationDialog(
            pendingKill.map { "\(pendingForce ? "Force kill" : "Kill") \($0.name)  (pid \($0.pid))?" } ?? "",
            isPresented: Binding(get: { pendingKill != nil }, set: { if !$0 { pendingKill = nil } }),
            titleVisibility: .visible
        ) {
            Button(pendingForce ? "Force Kill" : "Kill", role: .destructive) {
                if let p = pendingKill {
                    if pendingForce { ProcessControl.forceKill(pid: p.pid) } else { ProcessControl.terminate(pid: p.pid) }
                }
                pendingKill = nil
            }
            Button("Cancel", role: .cancel) { pendingKill = nil }
        }
    }

    // CPU row with an ACTIONABLE top process: tap → Inspector, right-click → Quit / Force Quit. Same
    // affordance as the Processes card — a fact you can act on, not a suggestion the tool pushes.
    private func cpuRow() -> some View {
        HStack(spacing: Space.card) {
            Text("CPU")
                .font(Theme.font(.detail, .strong))
                .foregroundStyle(Theme.faint).frame(width: Layout.Column.stateLabel, alignment: .leading)
            Circle().fill(cpuState.0).frame(width: Layout.Dot.status, height: Layout.Dot.status)
            Text(cpuState.1)
                .font(Theme.font(.emphasis, .strong))
                .foregroundStyle(cpuState.0).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 6)
            if let top = topProcess {
                Text("top: \(top.name) \(Int(top.cpuPercent.rounded()))%")
                    .font(Theme.font(.detail))
                    .foregroundStyle(onInspect != nil ? Theme.text : Theme.dim)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .contentShape(Rectangle())
                    .onTapGesture { onInspect?(top) }
                    .contextMenu {
                        if onInspect != nil { Button("Inspect \(top.name)") { onInspect?(top) } }
                        if allowKill {
                            Button("Kill \(top.name)") { pendingKill = top; pendingForce = false }
                            Button("Force Kill \(top.name)", role: .destructive) { pendingKill = top; pendingForce = true }
                        }
                    }
                    .help(onInspect != nil ? "Tap to inspect · right-click for actions" : "")
            }
        }
    }

    private func stateRow(_ label: String, _ s: (Color, String, String)) -> some View {
        HStack(spacing: Space.card) {
            Text(label)
                .font(Theme.font(.detail, .strong))
                .foregroundStyle(Theme.faint)
                .frame(width: Layout.Column.stateLabel, alignment: .leading)
            Circle().fill(s.0).frame(width: Layout.Dot.status, height: Layout.Dot.status)
            Text(s.1)
                .font(Theme.font(.emphasis, .strong))
                .foregroundStyle(s.0)
                .lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 6)
            Text(s.2)
                .font(Theme.font(.detail))
                .foregroundStyle(Theme.dim)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
    }
}

// MARK: - AI Runtime cockpit (features ① + ②)

/// Composes runtime detection (①) and the memory budget (②) under the hero. The ③
/// model/tokens-per-sec lines arrive with the opt-in runtime API.
private struct AIRuntimeCard: View {
    let runtime: AIRuntimeSample
    let api: RuntimeAPISample
    let budget: MemoryBudget
    let memoryRisk: MemoryBudget.Risk
    let cpuOffloadLikely: Bool
    let likelyEngine: String
    let isBenchmarking: Bool
    let benchmark: BenchmarkRecord?
    let benchmarkError: String?
    let onBenchmark: () -> Void
    var allowBenchmark = true        // false during replay — no live runtime to benchmark
    /// The card describes another machine. Its hints are about THIS Mac's settings, so on a remote
    /// page the one that would send the reader to their own Settings says what is true instead.
    var isRemote = false

    private static let gb = 1_073_741_824.0

    /// A model is genuinely loaded/resident (vs. a bare idle daemon) — only then do we
    /// attribute an engine/offload split to this runtime.
    private var modelPresent: Bool {
        (api.status == .ok && api.primaryModel != nil) || runtime.primaryMemoryBytes > (1 << 30)
    }

    var body: some View {
        Card(title: "AI Runtime") {
            VStack(alignment: .leading, spacing: Space.tight) {
                header
                if modelPresent { engineLine }
                modelLine
                budgetLine
                benchmarkLine
            }
        }
    }

    // On-demand speed benchmark — only when the runtime API is on with a loaded model
    // (that's how we know the model name + have an endpoint to generate against).
    @ViewBuilder private var benchmarkLine: some View {
        if allowBenchmark, api.status == .ok, api.primaryModel != nil {
            HStack(spacing: Space.row) {
                if isBenchmarking {
                    ProgressView().controlSize(.small).scaleEffect(0.7)
                    Text("measuring tok/s…")
                        .font(Theme.font(.detail)).foregroundStyle(Theme.dim)
                } else if let b = benchmark {
                    Image(systemName: "bolt.fill").font(.system(size: Icon.small)).foregroundStyle(Theme.heat(0.3))
                    Text(String(format: "%.1f tok/s", b.tokensPerSec))
                        .font(Theme.font(.detail, .strong)).foregroundStyle(Theme.text)
                    // A run whose power could not be measured live (macOS 27, #65) has no
                    // efficiency figure — "0 tok/Wh" would be a claim, not an absence.
                    if b.avgWatts > 0 {
                        Text(String(format: "· %.0f tok/Wh", b.tokensPerWattHour))
                            .font(Theme.font(.detail)).foregroundStyle(Theme.dim)
                    }
                    Button("re-measure", action: onBenchmark)
                        .font(Theme.font(.detail)).buttonStyle(.plain)
                        .foregroundStyle(Theme.accent)
                } else {
                    Button(action: onBenchmark) {
                        Label("Measure tok/s", systemImage: "bolt")
                            .font(Theme.font(.detail))
                    }
                    .buttonStyle(.plain).foregroundStyle(Theme.accent)
                }
                Spacer(minLength: 0)
            }
            if let e = benchmarkError {
                Text(e).font(Theme.font(.caption))
                    .foregroundStyle(Theme.heat(0.7)).lineLimit(1)
            }
        }
    }

    @ViewBuilder private var header: some View {
        if runtime.isActive, let kind = runtime.primaryKind {
            HStack(spacing: Space.card) {
                Image(systemName: kind.symbol).font(.system(size: Icon.large)).foregroundStyle(kind.color)
                Text(kind.displayName)
                    .font(Theme.font(.headline, .strong))
                    .foregroundStyle(Theme.text)
                Text(String(format: "RAM %.1f GB · CPU %.0f%%",
                            Double(runtime.primaryMemoryBytes) / Self.gb, runtime.cpuPercent(of: kind)))
                    .font(Theme.font(.detail)).foregroundStyle(Theme.dim)
                if let port = runtime.ollamaEmbeddedPort {
                    Text(verbatim: ":\(port)").font(Theme.font(.detail)).foregroundStyle(Theme.faint)   // an identifier: no grouping
                }
                Spacer(minLength: 0)
            }
        } else {
            HStack(spacing: Space.card) {
                Image(systemName: "brain").font(.system(size: Icon.large)).foregroundStyle(Theme.faint)
                Text("No local AI runtime detected")
                    .font(Theme.font(.emphasis)).foregroundStyle(Theme.dim)
                Spacer(minLength: 0)
            }
        }
    }

    // Model PLACEMENT (where the model runs) — not GPU utilization, which the GPU card
    // already shows. ③ gives the authoritative GPU/CPU offload split; otherwise an
    // engine-type hint (no GPU% here, to avoid duplicating the GPU card).
    @ViewBuilder private var engineLine: some View {
        if api.isReachable, let split = api.primaryModel?.processorLabel {
            HStack(spacing: Space.row) {
                Text("Offload").font(Theme.font(.detail)).foregroundStyle(Theme.dim)
                Text(split).font(Theme.font(.detail, .strong))
                    .foregroundStyle(Theme.text)
                Spacer(minLength: 0)
            }
        } else {
            HStack(spacing: Space.row) {
                Text("Engine").font(Theme.font(.detail)).foregroundStyle(Theme.dim)
                Text(likelyEngine).font(Theme.font(.detail, .strong))
                    .foregroundStyle(Theme.text)
                if cpuOffloadLikely {
                    Text("· likely CPU offload (est.)")
                        .font(Theme.font(.detail)).foregroundStyle(Theme.heat(0.7))
                }
                Spacer(minLength: 0)
            }
        }
    }

    // ③ model line: authoritative loaded-model info + tokens/sec, or a status hint.
    @ViewBuilder private var modelLine: some View {
        if api.status == .ok, let m = api.primaryModel {
            HStack(spacing: Space.row) {
                Image(systemName: "cube.fill").font(.system(size: Icon.small)).foregroundStyle(Theme.accent)
                Text(m.name).font(Theme.font(.body, .strong))
                    .foregroundStyle(Theme.text).lineLimit(1).truncationMode(.middle)
                Text(modelDetail(m)).font(Theme.font(.detail)).foregroundStyle(Theme.dim)
                if let tps = api.tokensPerSec {
                    Text(String(format: "· %.0f tok/s", tps))
                        .font(Theme.font(.detail, .strong))
                        .foregroundStyle(Theme.heat(0.4))
                }
                Spacer(minLength: 0)
            }
        } else if runtime.isActive, runtime.primaryKind?.servesAPI == false {
            // An on-device app (Core ML in-process, no port). There is no server to start and no
            // tok/s to poll, so say what it IS rather than offering an action that cannot exist.
            runtimeNote("on-device app — runs Core ML in-process, no local server")
        } else if runtime.isActive {
            // Only annotate API status when a runtime was actually detected — with none,
            // the header already says "No local AI runtime detected" (avoid redundancy).
            switch api.status {
            case .ok:
                runtimeNote(likelyEngine.hasPrefix("GPU active")
                    ? "runtime idle — GPU load is from another app (in-app / unmanaged)"
                    : "runtime running — no model loaded")
            case .runningNoServer:  runtimeNote("runtime running — start its local server for model + tok/s")
            case .apiNotApplicable: runtimeNote("CLI runtime — no local API")
            case .unreachable:      runtimeNote("runtime API unreachable")
            case .disabled:         runtimeNote(isRemote ? "loaded model not reported by this machine"
                                                         : "Enable “Connect to local AI runtimes” in Settings for model + tok/s")
            }
        }
    }

    private func runtimeNote(_ text: String) -> some View {
        HStack(spacing: Space.row) {
            Image(systemName: "info.circle").font(.system(size: Icon.small)).foregroundStyle(Theme.faint)
            Text(text).font(Theme.font(.detail)).foregroundStyle(Theme.dim).lineLimit(1)
            Spacer(minLength: 0)
        }
    }

    private func modelDetail(_ m: RuntimeModelInfo) -> String {
        var parts: [String] = []
        if let p = m.parameterSize { parts.append(p) }
        if let q = m.quantization { parts.append(q) }
        if m.sizeBytes > 0 { parts.append(String(format: "%.1f GB", m.sizeGB)) }
        if let ctx = m.contextLength, ctx > 0 { parts.append("\(ctx / 1024)k ctx") }
        return parts.isEmpty ? "" : "· " + parts.joined(separator: " · ")
    }

    private var budgetLine: some View {
        HStack(spacing: Space.card) {
            Text("Model budget").font(Theme.font(.body)).foregroundStyle(Theme.dim)
            Text(budgetText)
                .font(Theme.font(.body, .strong))
                .foregroundStyle(Theme.text)
                .lineLimit(1).truncationMode(.tail)
                .help(budgetHelp)
            Spacer(minLength: 0)
            if memoryRisk != .ok {
                Text(memoryRisk.label)
                    .font(Theme.font(.detail, .strong))
                    .foregroundStyle(memoryRisk.color)
                    .padding(.horizontal, Space.row).padding(.vertical, Space.hair)
                    .background(memoryRisk.color.opacity(0.15), in: Capsule())
            }
        }
    }

    private var budgetText: String {
        budget.summary(residentModel: MemoryBudget.residentModelName(api: api, runtime: runtime))
    }

    private var budgetHelp: String { budget.basisHelp }
}

// MARK: - Compute cards

private struct CPUCard: View {
    let cpu: CPUSample
    let topology: CPUTopology?
    let eHistory: [Double]
    let pHistory: [Double]
    let throttling: Bool             // cpuThrottling: P-cluster held below its DVFS ceiling under thermal pressure
    let clockDrop: Double            // cpuClockDropFraction: how far the P-clock sits below the chip's top step
    // Menu-bar pin: derived from the item store, not a stored Bool (#27, §4.4).
    @ObservedObject private var menuBarItems = MenuBarItemsModel.shared

    private let eColor = Color(nsColor: MetricPalette.eCPU)   // amber
    private let pColor = Color(nsColor: MetricPalette.pCPU)   // blue
    private let alertColor = Palette.State.critical.color

    private var pMaxMHz: Double { topology?.pFreqsMHz.max() ?? 0 }

    var body: some View {
        // When the P-cluster is thermally throttled: a red card border (consistent with the GPU card's
        // throttle treatment) flags it, and a dim "P ceiling" line states the fact — clock vs the chip's
        // DVFS ceiling. Border = salience, line = the instrument reading.
        Card(title: "CPU", menuBarPin: menuBarItems.pin(.cpu), alert: throttling ? alertColor : nil) {
            // No meter rows: each cluster's well carries its reading in its label strip, and its
            // newest bar is the meter. The P-ceiling row stays — a different reading (clock vs the
            // chip's top DVFS step) that appears only while throttled.
            if throttling {
                Bar(label: "P ceiling", value: pMaxMHz > 0 ? cpu.pFreqMHz / pMaxMHz : 0,
                    detail: String(format: "%.0f / %.0f MHz · −%.0f%% (thermal)",
                                   cpu.pFreqMHz, pMaxMHz, clockDrop * 100),
                    encoding: .identity(Theme.dim))
            }
        } graph: {
            // One well per cluster: two series overlaid on one chart hid each other.
            VStack(spacing: Space.hair) {
                WellChart(values: eHistory, color: eColor, label: topology?.eLabel ?? "E-cores",
                          value: String(format: "%.0f%%  %.0f MHz", cpu.eUsagePercent, cpu.eFreqMHz))
                WellChart(values: pHistory, color: pColor, label: topology?.pLabel ?? "P-cores",
                          value: String(format: "%.0f%%  %.0f MHz", cpu.pUsagePercent, cpu.pFreqMHz))
            }
        }
    }
}

private struct AcceleratorCard: View {
    let gpu: GPUSample
    let power: PowerSample
    let bandwidth: BandwidthSample
    /// Measured ANE residency; nil where the machine (or the recording) has none.
    let ane: ANESample?
    let anePeak: Double
    let mediaPeak: Double
    let gpuHistory: [Double]
    let gpuMemHistory: [Double]
    let mediaHistory: [Double]
    let aneHistory: [Double]
    let aneActiveHistory: [Double]
    let throttling: Bool                            // #18: red card border while the GPU is thermally throttled
    // Menu-bar pin: derived from the item store, not a stored Bool (#27, §4.4).
    @ObservedObject private var menuBarItems = MenuBarItemsModel.shared

    private let gpuColor = MetricPalette.gpuC       // green
    private let memColor = MetricPalette.gpuMemC    // sky cyan — GPU memory
    private let mediaColor = MetricPalette.mediaC   // orange
    private let aneColor = MetricPalette.aneC       // purple

    var body: some View {
        // One well per engine, the reading in each well's label strip. GPU takes the full width
        // (its line carries load, watts and clock); the three narrower engines share the row below.
        Card(title: "GPU / Media / Neural Engine", menuBarPin: menuBarItems.pin(.gpu),
             alert: throttling ? Palette.State.critical.color : nil) {
            EmptyView()
        } graph: {
            VStack(spacing: Space.hair) {
                WellChart(values: gpuHistory, color: gpuColor, label: "GPU",
                          value: String(format: "%.0f%%  ", gpu.usagePercent) + power.gpuText()
                              + String(format: "  %.0f MHz", gpu.freqMHz))
                HStack(spacing: Space.hair) {
                    // "VRAM", as on Fleet tiles and in the menu bar: the GPU's share of unified
                    // memory. "Mem" here read as the machine's memory, which two other dashboard
                    // rows also call "Mem" (the workload's pressure state, the Memory card's trend).
                    WellChart(values: gpuMemHistory, color: memColor, label: "VRAM",
                              value: String(format: "%.1f GB", gpu.inUseMemoryGB))
                    // Measured residency where there is one; otherwise ANE power against its peak,
                    // as the meter row did.
                    if let a = ane {
                        WellChart(values: aneActiveHistory, color: aneColor, label: "ANE",
                                  value: String(format: "%.0f%%", a.activeFraction * 100))
                    } else {
                        WellChart(values: aneHistory.map { $0.scaledToCeiling(max(anePeak, 0.1)) },
                                  color: aneColor, label: "ANE est.", value: power.text(power.aneWatts))
                    }
                    WellChart(values: mediaHistory.map { $0.scaledToCeiling(max(mediaPeak, 0.5)) },
                              color: mediaColor, label: "Media",
                              value: bandwidth.mediaText)
                }
            }
        }
    }
}

// MARK: - Memory & Bandwidth (split)

private struct MemoryBandwidthCard: View {
    let memory: MemorySample
    let bandwidth: BandwidthSample
    let bandwidthPeak: Double
    let memHistory: [Double]
    let bwHistory: [Double]
    // Menu-bar pin: derived from the item store, not a stored Bool (#27, §4.4).
    @ObservedObject private var menuBarItems = MenuBarItemsModel.shared

    /// Identity colour of the bandwidth series — shared by the "Total" bar and the "BW" trace so
    /// the two readings of the same metric are recognisably one thing.
    static let bandwidthColor = Palette.bandwidth.color
    /// Identity colour of the memory-used series, shared the same way with the "Mem" trace.
    static let memoryTrendColor = Palette.memory.color

    // Rule 2: one hue in steps. Four unrelated identities for four parts of ONE 64 GB quantity is
    // why this legend was the hardest thing on the dashboard to read.
    private let wiredColor = Palette.Memory.wired.color
    private let activeColor = Palette.Memory.active.color
    private let compressedColor = Palette.Memory.compressed.color
    private let freeColor = Palette.Memory.free

    private var pressureColor: Color {
        switch memory.pressure {
        case .normal:   return Palette.State.calm.color
        case .warning:  return Palette.State.warn.color
        case .critical: return Palette.State.critical.color
        }
    }

    // #18: nil when nominal → normal border; amber (elevated) / red (critical) tints the card border
    // so the user sees which metric is under pressure without relying on the (dismissable) banner.
    private var alertColor: Color? {
        switch memory.pressure {
        case .normal:   return nil
        case .warning:  return Palette.State.warn.color
        case .critical: return Palette.State.critical.color
        }
    }

    var body: some View {
        Card(title: "Memory & Bandwidth", alert: alertColor) {
            HStack(alignment: .top, spacing: Space.card) {
                memorySection.frame(maxWidth: .infinity, alignment: .leading)
                Divider().overlay(Theme.border)
                bandwidthSection
            }
            .frame(maxHeight: .infinity)   // fill the card so the bandwidth column can pin its graph to the bottom
        }
    }

    private var memorySection: some View {
        VStack(alignment: .leading, spacing: Space.hair) {
            SubLabel("Memory", menuBarPin: menuBarItems.pin(.memory))
            HStack {
                // The card's single headline: one focal reading per card, so the eye has a place
                // to land before the legend rows (§5.2). Cards without one primary number keep
                // their flat row hierarchy rather than inventing a figure to promote.
                Text(String(format: "%.1f / %.0f GB", memory.usedGB, memory.totalGB))
                    .font(Theme.font(.headline, .strong))
                Spacer()
                Text(String(format: "%.0f%%", memory.usedPercent))
                    .font(Theme.font(.body)).foregroundStyle(Theme.dim)
            }
            StackedBar(segments: [
                (memory.wiredFraction, wiredColor),
                (memory.activeFraction, activeColor),
                (memory.compressedFraction, compressedColor),
                (memory.freeFraction, freeColor),
            ])
            LegendRow(color: wiredColor, key: "Wired", value: String(format: "%.1f GB", memory.wiredGB))
            LegendRow(color: activeColor, key: "Active", value: String(format: "%.1f GB", memory.activeGB))
            LegendRow(color: compressedColor, key: "Compressed", value: String(format: "%.1f GB", memory.compressedGB))
            LegendRow(color: freeColor, key: "Free", value: String(format: "%.1f GB", memory.freeGB))
            HStack {
                Text("Pressure").font(Theme.font(.body)).foregroundStyle(Theme.dim)
                Spacer()
                Text(String(format: "%.0f%%", memory.pressurePercent))
                    .font(Theme.font(.body, .strong)).foregroundStyle(pressureColor)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.06))
                    Capsule().fill(pressureColor)
                        .frame(width: max(2, geo.size.width * min(1, memory.pressurePercent / 100)))
                }
            }.frame(height: Layout.Meter.strip)
            KV(key: "App Memory", value: String(format: "%.1f GB", memory.appMemoryGB))
            KV(key: "Cached", value: String(format: "%.1f GB", memory.cachedFilesGB))
            KV(key: "Swap", value: String(format: "%.1f GB", memory.swapUsedGB))
        }
    }

    private var bandwidthSection: some View {
        VStack(alignment: .leading, spacing: Space.hair) {
            SubLabel("Bandwidth")
            // Identity, not state: `bandwidthPeak` is an OBSERVED rolling peak, so the fraction
            // saturates against itself and a heat ramp would sit red whenever the machine is at
            // its own recent maximum — regardless of how much of the chip's real bandwidth that
            // is. That is a normalisation limit, not a warning (§5.4). Matches the "BW" trace.
            Bar(label: "Total", value: min(1, bandwidth.totalGBs / max(bandwidthPeak, 1)),
                detail: bandwidth.totalText,
                encoding: .identity(Self.bandwidthColor))
            // "—" where only a total was read: the lanes there are not measurements (hasRequestorSplit).
            Group {
                KV(key: "CPU", value: bandwidth.laneText(bandwidth.cpuGBs))
                KV(key: "GPU", value: bandwidth.laneText(bandwidth.gpuGBs))
                KV(key: "Media", value: bandwidth.laneText(bandwidth.mediaGBs))
                // Only where the lane was measured separately — before that, ANE traffic sat
                // inside Other, and a 0 here would be a reading nobody took.
                if let ane = bandwidth.aneGBs {
                    KV(key: "ANE", value: String(format: "%.0f GB/s", ane))
                }
                KV(key: "Other", value: bandwidth.laneText(bandwidth.otherGBs))
            }
            .help(bandwidth.hasRequestorSplit ? "" : BandwidthSample.noSplitNote)
            Color.clear.frame(height: Space.tight)
            // #20: the dense Memory column has no room for its own trend, so the memory-used trend
            // shares this (sparser) column's spare space, under bandwidth-over-time. Bandwidth
            // moves tick to tick, on the same observed-peak scale as the Total bar above; memory in
            // use against installed RAM. Both are bars, one per sample on one grid, so a sample's
            // two readings sit in the same column. Memory was a line, and under the bars it read as
            // an afterthought, as it had on the Fleet tiles (docs/design-system.md §5.3).
            VStack(alignment: .leading, spacing: Space.card) {
                WellChart(values: bwHistory, color: Self.bandwidthColor, label: "BW",
                          ceiling: max(bandwidthPeak, 1))
                    .growing(from: Layout.Meter.wellCompact)
                WellChart(values: memHistory, color: Self.memoryTrendColor, label: "Mem",
                          value: String(format: "%.0f%%", memory.usedPercent),
                          ceiling: max(memory.totalGB, 1))
                    .growing(from: Layout.Meter.wellCompact)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Network & Disk (split)

private struct NetworkDiskCard: View {
    let network: NetworkSample
    let disk: DiskSample
    let downHistory: [Double]
    let upHistory: [Double]
    let readHistory: [Double]
    let writeHistory: [Double]

    // Menu-bar pin: derived from the item store, not a stored Bool (#27, §4.4).
    @ObservedObject private var menuBarItems = MenuBarItemsModel.shared
    private let downColor = Palette.flowIn.color
    private let upColor = Palette.flowOut.color

    var body: some View {
        Card(title: "Network & Disk") {
            // The charts share one row under both columns' readings, so they start level and are the
            // same height however many rows either column has (an opened address, the SSD details).
            VStack(spacing: Space.tight) {
                columns(networkReadings, diskReadings)
                // Upload / write above, download / read below one baseline: the same sides and
                // colours in both, each half against its own printed peak.
                columns(
                    MirroredWellChart(up: upHistory, down: downHistory, upColor: upColor, downColor: downColor),
                    MirroredWellChart(up: writeHistory, down: readHistory, upColor: upColor, downColor: downColor)
                )
                .growing(from: Layout.Meter.mirrored)
            }
            // One rule down both rows. A Divider is vertical only inside an HStack.
            .overlay { HStack { Divider().overlay(Theme.border) } }
        }
    }

    /// Two equal columns, with room for the rule between them.
    private func columns(_ left: some View, _ right: some View) -> some View {
        HStack(alignment: .top, spacing: 2 * Space.card + Layout.hairline) {
            left.frame(maxWidth: .infinity, alignment: .leading)
            right.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var networkReadings: some View {
        VStack(alignment: .leading, spacing: Space.hair) {
            SubLabel("Network", menuBarPin: menuBarItems.pin(.network))
            KV(key: "↓ Download", value: formatRate(network.downloadBytesPerSec), valueColor: downColor)
            KV(key: "↑ Upload", value: formatRate(network.uploadBytesPerSec), valueColor: upColor)
            NetworkAddressesView(network: network)
        }
    }

    private var diskReadings: some View {
        VStack(alignment: .leading, spacing: Space.hair) {
            SubLabel("Disk", menuBarPin: menuBarItems.pin(.disk))
            KV(key: "Read", value: formatRate(disk.readBytesPerSec), valueColor: downColor)
            KV(key: "Write", value: formatRate(disk.writeBytesPerSec), valueColor: upColor)
            // State, deliberately: a disk has no identity colour and "how full" IS the reading.
            // "used / total", the same shape as the Memory card's headline figure. The old
            // "free X / total Y" ran past the Disk column and truncated once the value took the
            // row's larger type; free space is still readable as the bar's unfilled length.
            Bar(label: "Used", value: disk.usedFraction,
                detail: formatBytesOfTotal(disk.totalBytes - disk.freeBytes, disk.totalBytes),
                encoding: .state)
            SSDDetailsDisclosure(disk: disk, readColor: downColor, writeColor: upColor)
        }
    }
}

private struct SubLabel: View {
    let text: String
    var menuBarPin: Binding<Bool>? = nil
    init(_ text: String, menuBarPin: Binding<Bool>? = nil) { self.text = text; self.menuBarPin = menuBarPin }
    var body: some View {
        HStack(spacing: Space.row) {
            Text(text.uppercased())
                .font(Theme.labelFont(.sectionMinor))
                .tracking(1.2).foregroundStyle(Theme.faint)
            if let pin = menuBarPin { MenuBarPin(isOn: pin) }
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Sensors (fans/pressure + accordion)

private struct SensorsCard: View {
    let temperature: TemperatureSample
    let thermal: ThermalSample
    /// One temperature series per sensor group, °C, drawn as bars under that group's own row. One
    /// chart PER GROUP, not one for the CPU — the card lists three or four groups — and each in its
    /// own well: overlaid on one chart, the groups' lines sat a few degrees apart and their fills
    /// muddied into each other.
    let groupHistory: [SensorCategory: [Double]]
    @AppStorage("temperatureFahrenheit") private var fahrenheit = false
    /// Opened groups. Held here, not in each row: the rows are built twice below (fitting and
    /// scrolling), and a row's own @State would be two states, one per copy.
    @State private var expanded: Set<SensorCategory> = []
    // Menu-bar pin: derived from the item store, not a stored Bool (#27, §4.4).
    @ObservedObject private var menuBarItems = MenuBarItemsModel.shared

    private var pressureColor: Color {
        switch thermal.pressure {
        case .nominal: return Theme.heat(0.2)
        case .fair: return Theme.heat(0.65)
        case .serious, .critical: return Theme.heat(1.0)
        default: return Theme.dim
        }
    }

    var body: some View {
        Card(title: "Sensors", menuBarPin: menuBarItems.pin(.sensors)) {
            VStack(alignment: .leading, spacing: Space.tight) {
                HStack(spacing: Space.page) {
                    HStack(spacing: Space.row) {
                        // "Thermal", not "Pressure": the Memory card's Pressure is a different reading.
                        Text("Thermal").font(Theme.font(.body)).foregroundStyle(Theme.dim)
                        Text(thermal.pressure.rawValue)
                            .font(Theme.font(.body, .strong)).foregroundStyle(pressureColor)
                    }
                    HStack(spacing: Space.row) {
                        Text("Fans").font(Theme.font(.body)).foregroundStyle(Theme.dim)
                        // Two fan speeds plus a unit is the longest string in this header, and it
                        // wrapped at 130 % zoom. Row text shrinks; it never wraps.
                        // "fanless" is a claim; with no fan reading at all the honest answer is a dash (#69).
                        Text(thermal.hasFans
                            ? thermal.fanRPMs.map { String(format: "%.0f", $0) }.joined(separator: " / ") + " rpm"
                            : (thermal.fansUnknown ? "—" : "fanless"))
                            .font(Theme.font(.body, .strong)).foregroundStyle(Theme.text)
                            .lineLimit(1).minimumScaleFactor(0.75)
                    }
                    Spacer()
                }
                Divider().overlay(Theme.border)
                if temperature.groups.isEmpty {
                    Text("no sensor readings")
                        .font(Theme.font(.body)).foregroundStyle(Theme.dim)
                    Spacer(minLength: 0)
                } else {
                    // While the rows fit, they share the card's height and each group's well grows
                    // into its share, so the card is as full as the Processes card beside it. A
                    // group opened past the card's height switches to scrolling, where every well
                    // takes its least height. Where the row has no fixed height (the narrow layout)
                    // the first branch is taken at its least height too.
                    ViewThatFits(in: .vertical) {
                        groupRows
                        ScrollView { groupRows }
                    }
                    .frame(maxHeight: .infinity, alignment: .top)
                }
            }
        }
    }

    private var groupRows: some View {
        VStack(spacing: Space.tight) {
            ForEach(temperature.groups) { group in
                SensorGroupRow(group: group, fahrenheit: fahrenheit,
                               history: groupHistory[group.category] ?? [],
                               expanded: Binding(
                                   get: { expanded.contains(group.category) },
                                   set: { open in
                                       if open { expanded.insert(group.category) }
                                       else { expanded.remove(group.category) }
                                   }))
            }
        }
    }
}

private struct SensorGroupRow: View {
    let group: SensorGroup
    let fahrenheit: Bool
    /// This group's maxima over time, °C.
    let history: [Double]
    @Binding var expanded: Bool

    var body: some View {
        // Expansion is hand-built rather than a DisclosureGroup so the trend stays directly under
        // its row: a DisclosureGroup puts everything after the label inside the folded content,
        // which pushed the line below the sensor list whenever a group was opened.
        VStack(alignment: .leading, spacing: 0) {
            Button { expanded.toggle() } label: {
                HStack {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: Icon.small, weight: .semibold))
                        .foregroundStyle(Theme.dim)
                        .frame(width: Icon.small)
                    // Matches this group's line in the well below.
                    RoundedRectangle(cornerRadius: Radius.swatch)
                        .fill(group.category.color)
                        .frame(width: Layout.Dot.swatch, height: Layout.Dot.swatch)
                    Text(group.category.rawValue)
                        .font(Theme.font(.body, .strong)).foregroundStyle(Theme.text)
                    Text("(\(group.count))").font(Theme.font(.detail)).foregroundStyle(Theme.faint)
                    Spacer()
                    Text("avg \(formatTemperature(group.average, fahrenheit: fahrenheit)) · max \(formatTemperature(group.maximum, fahrenheit: fahrenheit))")
                        .font(Theme.font(.detail))
                        .foregroundStyle(Theme.heat(celsius: group.maximum))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(expanded ? "Expanded" : "Collapsed")
            .accessibilityHint("Show or hide this group's sensors")

            // Bars, one per sample, as every other chart on the dashboard: in a well grown to fill
            // the card, a thin line read as an afterthought beside the Processes table.
            // Normalised against `Theme.hotCelsius`, the same scale for every group, so a taller
            // bar is a hotter group and the height reads as thermal headroom. Auto-scaling would
            // stretch a flat 45 °C to fill the well and make an idle machine look troubled.
            // Drawn from the first sample (a bar needs one, a line needed two), so the wells hold
            // their place while the history fills.
            WellChart(values: history.map { $0.scaledToCeiling(Theme.hotCelsius) },
                      color: group.category.color)
                .frame(minHeight: Layout.Meter.wellLeast, maxHeight: .infinity)
                .padding(.top, Space.hair)

            if expanded {
                let columns = [GridItem(.adaptive(minimum: 150), spacing: Space.section)]
                LazyVGrid(columns: columns, alignment: .leading, spacing: Space.tight) {
                    ForEach(group.sensors) { sensor in
                        HStack(spacing: Space.row) {
                            Text(sensor.name).font(Theme.font(.detail))
                                .foregroundStyle(Theme.dim).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(formatTemperature(sensor.celsius, fahrenheit: fahrenheit))
                                .font(Theme.font(.detail, .strong))
                                .foregroundStyle(Theme.heat(celsius: sensor.celsius))
                        }
                    }
                }
                .padding(.top, Space.tight)
                .padding(.leading, Icon.small + Space.row)
            }
        }
    }
}

// MARK: - Processes (interactive)

private struct ProcessCard: View {
    let processes: [ProcessRow]
    var allowKill = true            // false during replay — recorded PIDs are stale (would kill live)
    var onInspect: ((ProcessRow) -> Void)? = nil   // tap / "Inspect" → focus this process
    /// Says what the list is when it is not the whole table — a remote machine sends only its
    /// busiest and largest processes (#56), and a filter that finds nothing there has not proven the
    /// process is absent.
    var note: String? = nil

    enum SortKey { case cpu, memory, name }
    @State private var sortKey: SortKey = .cpu
    @State private var filter: String = ""
    @State private var pendingKill: ProcessRow?
    @State private var pendingForce = false
    @State private var hoveredID: String?   // row under the cursor → reveal its Quit affordance
    /// Fold the table by app (ProcessGrouping): Chrome's helpers become one "Google Chrome" row.
    @AppStorage("processes.groupByApp") private var groupByApp = false

    /// One table row: a lone process, or an app's processes folded together.
    private struct Row: Identifiable {
        let id: String
        let name: String
        let cpuPercent: Double
        let memoryBytes: UInt64
        /// The process itself, when the row is exactly one process — the only kind of row that
        /// can be killed or tapped to inspect.
        let process: ProcessRow?
        /// Members of a folded app row, busiest first; empty for a lone process.
        let members: [ProcessRow]
    }

    private var rows: [Row] {
        let base: [Row]
        if groupByApp {
            base = ProcessGrouping.groups(processes).map { g in
                Row(id: g.id, name: g.name, cpuPercent: g.cpuPercent, memoryBytes: g.memoryBytes,
                    process: g.count == 1 ? g.members[0] : nil,
                    members: g.count == 1 ? [] : g.members)
            }
        } else {
            // `processes` already arrives sorted by CPU% desc (ProcessSampler pre-sorts; recorded
            // .ssrec rows preserve that order), so the default CPU view needs no re-sort.
            base = processes.map {
                Row(id: "pid:\($0.pid)", name: $0.name, cpuPercent: $0.cpuPercent,
                    memoryBytes: $0.memoryBytes, process: $0, members: [])
            }
        }
        // A folded row matches when the app or any of its processes does.
        let filtered = filter.isEmpty ? base : base.filter { row in
            row.name.localizedCaseInsensitiveContains(filter)
                || row.members.contains { $0.name.localizedCaseInsensitiveContains(filter) }
        }
        let sorted: [Row]
        switch sortKey {
        case .cpu:    sorted = filtered   // both sources are already busiest-first
        case .memory: sorted = filtered.sorted { $0.memoryBytes > $1.memoryBytes }
        case .name:   sorted = filtered.sorted { $0.name.lowercased() < $1.name.lowercased() }
        }
        return Array(sorted.prefix(200))
    }

    var body: some View {
        Card(title: "Processes") {
            VStack(alignment: .leading, spacing: Space.tight) {
                HStack(spacing: Space.row) {
                    Image(systemName: "magnifyingglass").font(.system(size: Icon.medium)).foregroundStyle(Theme.faint)
                    TextField("Filter by name", text: $filter)
                        .textFieldStyle(.plain).font(Theme.font(.body))
                    if !filter.isEmpty {
                        Button { filter = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .buttonStyle(.plain).foregroundStyle(Theme.faint)
                    } else if onInspect != nil {
                        Text("tap to inspect")
                            .font(Theme.font(.caption)).foregroundStyle(Theme.faint)
                    } else if let note {
                        Text(note)
                            .font(Theme.font(.caption)).foregroundStyle(Theme.faint)
                    }
                }
                .padding(.horizontal, Space.row).padding(.vertical, Space.tight)
                .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: Radius.control))

                HStack {
                    Text("PID").frame(width: Layout.Column.processPID, alignment: .leading)
                        .foregroundStyle(Theme.faint)
                    header("CPU%", .cpu).frame(width: Layout.Column.processCPU, alignment: .trailing)
                    header("MEMORY", .memory).frame(width: Layout.Column.processMemory, alignment: .trailing)
                        .help(groupByApp
                              ? "An app's memory is the sum of its processes' resident sizes. Pages they share count once per process, so the total reads high."
                              : "Resident size.")
                    header("NAME", .name).frame(maxWidth: .infinity, alignment: .leading)
                    Button { groupByApp.toggle() } label: {
                        Text("BY APP")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(groupByApp ? Theme.accent : Theme.faint)
                    .help(groupByApp ? "Show every process" : "Fold each app's processes into one row")
                }
                .font(Theme.font(.sectionMinor))

                ScrollView {
                    LazyVStack(spacing: Space.hair) {
                        ForEach(rows) { row in rowView(row) }
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .confirmationDialog(
            pendingKill.map { "\(pendingForce ? "Force kill" : "Kill") \($0.name)  (pid \(String($0.pid)))?" } ?? "",
            isPresented: Binding(get: { pendingKill != nil }, set: { if !$0 { pendingKill = nil } }),
            titleVisibility: .visible
        ) {
            Button(pendingForce ? "Force Kill" : "Kill", role: .destructive) {
                if let process = pendingKill {
                    if pendingForce { ProcessControl.forceKill(pid: process.pid) }
                    else { ProcessControl.terminate(pid: process.pid) }
                }
                pendingKill = nil
            }
            Button("Cancel", role: .cancel) { pendingKill = nil }
        }
    }

    @ViewBuilder private func rowView(_ row: Row) -> some View {
        HStack {
            // A PID is an identifier, not a quantity: verbatim, so no locale grouping turns 88954
            // into "88,954" — which also could not be pasted into kill or ps. A folded row has no
            // single PID; it shows how many processes it holds instead, beside the name.
            Text(verbatim: row.process.map { String($0.pid) } ?? "")
                .font(Theme.font(.caption)).monospacedDigit()
                .frame(width: Layout.Column.processPID, alignment: .leading).foregroundStyle(Theme.faint)
                .textSelection(.enabled)
            Text(String(format: "%.1f", row.cpuPercent))
                .frame(width: Layout.Column.processCPU, alignment: .trailing)
                .foregroundStyle(Theme.heat(min(1, row.cpuPercent / 100)))
            Text(formatProcessMemory(row.memoryBytes))
                .frame(width: Layout.Column.processMemory, alignment: .trailing).foregroundStyle(Theme.dim)
            HStack(spacing: Space.row) {
                Text(row.name).lineLimit(1).truncationMode(.tail)
                if !row.members.isEmpty {
                    Text(verbatim: "×\(row.members.count)").font(Theme.font(.caption)).foregroundStyle(Theme.faint)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .help(row.name)
            // Trailing Quit affordance — reveals on row hover so the (already existing) kill is
            // discoverable without cluttering the table. Only a lone process: quitting an app
            // means ending several processes, which this table does not do in one click.
            Group {
                if allowKill, let process = row.process, hoveredID == row.id {
                    Button { pendingKill = process; pendingForce = false } label: {
                        Image(systemName: "xmark.circle.fill").font(.system(size: Icon.large))
                            .foregroundStyle(Palette.State.critical.color)
                    }
                    .buttonStyle(.plain)
                    .help("Kill \(process.name)")
                }
            }
            .frame(width: Layout.Control.chevronWidth)
        }
        .font(Theme.font(.body))
        .contentShape(Rectangle())
        .onTapGesture { if let process = row.process { onInspect?(process) } }
        .onHover { hovering in
            if hovering { hoveredID = row.id }
            else if hoveredID == row.id { hoveredID = nil }
        }
        .contextMenu {
            if let process = row.process {
                if let onInspect {
                    Button("Inspect \(process.name)") { onInspect(process) }
                }
                if allowKill {
                    Button("Kill \(process.name)") { pendingKill = process; pendingForce = false }
                    Button("Force Kill \(process.name)", role: .destructive) {
                        pendingKill = process; pendingForce = true
                    }
                }
            } else if let onInspect {
                // A folded row: inspect one of its processes, busiest first.
                Menu("Inspect") {
                    ForEach(row.members.prefix(12)) { member in
                        Button("\(member.name)  ·  \(String(member.pid))  ·  \(String(format: "%.1f%%", member.cpuPercent))") {
                            onInspect(member)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func header(_ title: String, _ key: SortKey) -> some View {
        Button { sortKey = key } label: {
            HStack(spacing: Space.hair) {
                Text(title)
                if sortKey == key { Image(systemName: "chevron.down").font(.system(size: Icon.micro)) }
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(sortKey == key ? Theme.accent : Theme.faint)
    }
}

/// A remote machine's measured decode rate, shown above its hardware cards.
///
/// Deliberately a thin strip, not a Card. A card here would sit beside the local AI Runtime card in
/// the reader's memory and imply the same kind of fact — but that one is a live poll of a runtime
/// this Mac can reach, while this is the last prediction some other machine happened to finish.
/// The age carries that difference, so it is never omitted and it dims once the number stops
/// describing the present.
private struct RemoteGenerationStrip: View {
    let rate: FleetTokenRate

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.row) {
            Text("GENERATION")
                .font(Theme.labelFont(.sectionMinor))
                .tracking(Theme.tracking(.sectionMinor))
                .foregroundStyle(Theme.faint)
            Text(String(format: "%.1f", rate.tokensPerSec))
                .font(Theme.font(.emphasis, .strong))
                .foregroundStyle(fresh ? Theme.text : Theme.dim)
            Text("tok/s").font(Theme.font(.caption)).foregroundStyle(Theme.faint)
            Text(rate.sourceLabel).font(Theme.font(.caption)).foregroundStyle(Theme.dim)
            if let model = rate.model {
                Text(model).font(Theme.font(.caption)).foregroundStyle(Theme.faint)
                    .lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: 0)
            if let ttft = rate.ttftSec, ttft > 0 {
                Text(String(format: "first token %.2fs", ttft))
                    .font(Theme.font(.caption)).foregroundStyle(Theme.faint)
            }
            Text(LinuxServerView.ageLabel(rate.age))
                .font(Theme.font(.caption)).foregroundStyle(Theme.faint)
        }
        .padding(.horizontal, Space.card)
        .padding(.vertical, Space.tight)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: Radius.card))
        .overlay(RoundedRectangle(cornerRadius: Radius.card).strokeBorder(Theme.border, lineWidth: 1))
    }

    /// Two minutes: long enough that a pause between prompts does not blink the value out, short
    /// enough that an idle machine stops looking like a busy one.
    private var fresh: Bool { rate.age < 120 }
}
