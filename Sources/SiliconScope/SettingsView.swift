//
//  File:      SettingsView.swift
//  Created:   2026-06-08
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Preferences window (Cmd+,). Refresh cadence, temperature unit, menu-bar
//             compact GPU mode, which dashboard cards are shown, launch-at-login, threshold
//             alerts, and the AI runtime API — persisted in UserDefaults via @AppStorage.
//  Notes:     Keys: "refreshInterval" (s), "measureWhileHidden" (Bool, #90), "temperatureFahrenheit"
//             (Bool), "compactGPUMode" (Bool), "notificationsEnabled" (Bool), "dashboard.hiddenCards"
//             (DashboardCardVisibility's stored set). Launch-at-login is
//             owned by SMAppService (LoginItem), not UserDefaults. SiliconScopeMonitor reads
//             refreshInterval, measureWhileHidden, notificationsEnabled and the hidden cards each loop.
//             All update live.
//
import SwiftUI
import AppKit
import SiliconScopeCore

struct SettingsView: View {
    // Each of these is its own SwiftUI root (an NSHostingController popover, a sibling
    // Scene, or the window), so it must observe the scale keys itself — an environment
    // value injected upstream never arrives here. Read only to invalidate on change; the
    // tokens themselves read the store (see UIScale).
    @AppStorage(UIScale.zoomKey) private var uiZoom = 1.0
    @AppStorage(UIScale.densityKey) private var uiDensity = Density.standard.rawValue
    @AppStorage("refreshInterval") private var refreshInterval = 1.0
    @AppStorage(SiliconScopeMonitor.measureWhileHiddenKey) private var measureWhileHidden = false
    @AppStorage("temperatureFahrenheit") private var fahrenheit = false
    @AppStorage("compactGPUMode") private var compactGPU = false
    @AppStorage("showDockIcon") private var showDockIcon = true
    @AppStorage("aiRuntimeAPIEnabled") private var aiRuntimeAPIEnabled = false
    @AppStorage("aiRuntimeOllamaPort") private var ollamaPort = 11434
    @AppStorage("aiRuntimeLMStudioPort") private var lmStudioPort = 1234
    @AppStorage("aiRuntimeOmlxPort") private var omlxPort = 8000
    @AppStorage("aiRuntimeOmlxApiKey") private var omlxApiKey = ""
    @AppStorage("notificationsEnabled") private var notificationsEnabled = false
    @AppStorage("showWarningBanner") private var showWarningBanner = true
    @AppStorage("shareThisMac") private var shareThisMac = false
    @AppStorage(DashboardCardVisibility.key) private var hiddenCards = ""
    @State private var autoUpdate = false
    @State private var autoInstall = false
    @State private var launchAtLogin = LoginItem.isEnabled
    @State private var showsPairingCode = false
    private var agent: MacAgentController { .shared }

    private func shown(_ card: DashboardCard) -> Binding<Bool> {
        Binding(get: { DashboardCardVisibility(storage: hiddenCards).isShown(card) },
                set: { on in
                    var v = DashboardCardVisibility(storage: hiddenCards)
                    v.set(card, shown: on)
                    hiddenCards = v.storage
                })
    }

    var body: some View {
        Form {
            Section {
                Picker("Refresh interval", selection: $refreshInterval) {
                    Text("0.5 s").tag(0.5)
                    Text("1 s").tag(1.0)
                    Text("2 s").tag(2.0)
                    Text("3 s").tag(3.0)
                }
                Toggle("Keep measuring while the window is hidden", isOn: $measureWhileHidden)
            } footer: {
                Text("While the window is covered, minimized or closed, SiliconScope measures only what the menu bar and alerts show, and the window's charts have a gap for that time. Turn this on to keep every chart continuous; it uses more energy while the window is hidden. Recording always measures everything.")
            }

            Section {
                Picker("Temperature unit", selection: $fahrenheit) {
                    Text("Celsius (°C)").tag(false)
                    Text("Fahrenheit (°F)").tag(true)
                }
                Toggle("Compact GPU mode (menu bar)", isOn: $compactGPU)
                Toggle("Show Dock icon", isOn: $showDockIcon)
                    .onChange(of: showDockIcon) { _, _ in applyDockIconPolicy() }
            } footer: {
                Text("Turn off the Dock icon to run SiliconScope as a pure menu-bar utility — the dashboard still opens from any menu-bar item's dropdown.")
            }

            // Zoom and density must be reachable HERE, not only on ⌘+/⌘−/⌘0: with the Dock icon
            // off the app runs as .accessory and has no menu bar to hang those shortcuts on — and
            // the footer just above actively recommends that mode.
            Section {
                Picker("Zoom", selection: $uiZoom) {
                    ForEach(UIScale.steps, id: \.self) { step in
                        Text("\(Int((step * 100).rounded()))%").tag(Double(step))
                    }
                }
                Picker("Density", selection: $uiDensity) {
                    ForEach(Density.allCases, id: \.rawValue) { d in
                        Text(d.label).tag(d.rawValue)
                    }
                }
            } header: {
                Text("Display")
            } footer: {
                Text("Zoom scales text and layout together (also ⌘+ / ⌘− / ⌘0). Density adjusts spacing only, leaving text size alone. SiliconScope does not follow the system \"Larger Text\" setting — this dense layout needs a range the app can guarantee.")
            }

            Section {
                ForEach(DashboardCard.allCases, id: \.self) { card in
                    Toggle(card.title, isOn: shown(card))
                }
            } header: {
                Text("Dashboard")
            } footer: {
                Text("A hidden card is also not measured, unless another card, the menu bar or alerts still need the same reading. Its charts have a gap for the time it was hidden. You can also hide a card by right-clicking its title.")
            }

            MenuBarItemsSettings()

            Section {
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in LoginItem.setEnabled(on) }
                Toggle("Show warning banner", isOn: $showWarningBanner)
                Toggle("Alert notifications", isOn: $notificationsEnabled)
                    .onChange(of: notificationsEnabled) { _, on in if on { Notifier.requestAuthorization() } }
                if UpdaterController.shared.canCheck {
                    Toggle("Automatically check for updates", isOn: $autoUpdate)
                        .onChange(of: autoUpdate) { _, on in UpdaterController.shared.automaticallyChecks = on }
                    Toggle("Automatically install updates", isOn: $autoInstall)
                        .onChange(of: autoInstall) { _, on in UpdaterController.shared.automaticallyInstalls = on }
                        .disabled(!autoUpdate)
                        .help("Downloads an update in the background and installs it the next time SiliconScope quits.")
                    Button("Check for Updates…") { UpdaterController.shared.checkForUpdates() }
                }
            } header: {
                Text("Startup & alerts")
            } footer: {
                Text("On GPU thermal throttle or memory pressure, the affected card's border turns amber/red. The in-app warning banner is on by default (turn it off above); optional macOS notifications fire once per event.")
            }

            Section {
                Toggle("Connect to local AI runtimes", isOn: $aiRuntimeAPIEnabled)
                if aiRuntimeAPIEnabled {
                    TextField("Ollama port", value: $ollamaPort, format: .number.grouping(.never))
                    TextField("LM Studio port", value: $lmStudioPort, format: .number.grouping(.never))
                    TextField("oMLX port", value: $omlxPort, format: .number.grouping(.never))
                    TextField("oMLX API Key (optional)", text: $omlxApiKey)
                }
            } header: {
                Text("Local AI runtime API (opt-in)")
            } footer: {
                Text("Reads the loaded model, processor split, and tokens/sec from AI runtimes on 127.0.0.1. Nothing leaves your Mac.")
            }

            Section {
                Toggle("Share this Mac to Fleet", isOn: $shareThisMac)
                    .onChange(of: shareThisMac) { _, on in
                        if on { agent.startIfConfigured() } else { agent.stop() }
                    }
                if shareThisMac {
                    if let token = agent.pairingToken {
                        LabeledContent("Pairing token") {
                            HStack(spacing: Space.row) {
                                Text(token)
                                    .font(.system(.caption, design: .monospaced))
                                    .textSelection(.enabled).lineLimit(1).truncationMode(.middle)
                                Button {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(token, forType: .string)
                                } label: { Image(systemName: "doc.on.doc") }
                                    .buttonStyle(.borderless).help("Copy token")
                            }
                        }
                        LabeledContent("iPhone") {
                            Button("Show QR Code") { showsPairingCode = true }
                                .popover(isPresented: $showsPairingCode) {
                                    if let link = agent.pairingLink() { PairingCodeView(link: link, name: link.name) }
                                }
                        }
                    } else {
                        Text("Starting…").font(Theme.font(.caption)).foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Fleet")
            } footer: {
                Text("Let other Macs on your network monitor this Mac, encrypted. Enter this token in their SiliconScope (Fleet sidebar → this Mac → Pair). An iPhone scans the QR code instead.")
            }
        }
        .formStyle(.grouped)
        .frame(width: Layout.Surface.settingsWidth, height: aiRuntimeAPIEnabled ? Layout.Surface.settingsHeightExpanded : Layout.Surface.settingsHeight)
        .onAppear {
            autoUpdate = UpdaterController.shared.automaticallyChecks
            autoInstall = UpdaterController.shared.automaticallyInstalls
        }
    }
}
