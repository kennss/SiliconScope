//
//  File:      FleetModel.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What the iPhone and iPad app's views observe: an ObservableObject mirror of FleetPoller, which does the
//             work in SiliconScopeFleet, shared with the Mac app. The Mac's counterpart is FleetMonitor.
//  Notes:     ObservableObject rather than @Observable, which needs iOS 17. `tailscaleIsOff` is true only
//             when it matters: a machine that only Tailscale would reach isn't answering, and this phone
//             has no tailnet address of its own. The poller remembers machines, so the list is there the moment
//             the app opens, and a machine at home says "No response" when the phone is away from it.
//
import UIKit
import SiliconScopeFleet

@MainActor
final class FleetModel: ObservableObject {
    enum Sheet: Identifiable {
        case add(PairingLink?)      // a new machine, from a link that was opened or from scratch
        case pair(FleetEntry)       // a listed machine that needs its token
        case rename(FleetEntry)
        case detail(machine: String, MachineTile.Kind)   // what is behind a tile

        var id: String {
            switch self {
            case .add(let link):     return "add " + (link?.url ?? "")
            case .pair(let entry):   return "pair " + entry.id
            case .rename(let entry): return "rename " + entry.id
            case .detail(let machine, let kind): return "detail \(machine) \(kind)"
            }
        }
    }

    @Published private(set) var entries: [FleetEntry] = []
    @Published private(set) var localNetworkBlocked = false
    @Published private(set) var tailscaleIsOff = false
    @Published var sheet: Sheet?

    /// The page on screen: a machine's id, or the Fleet screen. Kept, so a phone on a stand comes back to
    /// what it was showing.
    @Published var page: String { didSet { UserDefaults.standard.set(page, forKey: "page") } }
    static let fleetPage = ""

    /// Which screens an iPad shows while it has room for either: the Mac's dashboard, or the phone's tiles, which are
    /// read from further away.
    enum Look: String { case dashboard, tiles }
    @Published var look: Look { didSet { UserDefaults.standard.set(look.rawValue, forKey: "look") } }

    /// Seconds between two readings, for every machine: often beside the Mac one is working on, seldom away from
    /// home or on a screen that is on all day.
    @Published var refreshSeconds: Int {
        didSet {
            UserDefaults.standard.set(refreshSeconds, forKey: "refreshSeconds")
            poller.interval = TimeInterval(refreshSeconds)
        }
    }
    static let refreshChoices = [1, 3, 10]

    /// For a phone left on a stand.
    @Published var keepsScreenOn: Bool {
        didSet {
            UserDefaults.standard.set(keepsScreenOn, forKey: "keepsScreenOn")
            UIApplication.shared.isIdleTimerDisabled = keepsScreenOn
        }
    }

    let poller = FleetPoller(remembersMachines: true)

    init() {
        page = UserDefaults.standard.string(forKey: "page") ?? Self.fleetPage
        look = UserDefaults.standard.string(forKey: "look").flatMap(Look.init) ?? .dashboard
        keepsScreenOn = UserDefaults.standard.bool(forKey: "keepsScreenOn")
        let chosen = UserDefaults.standard.integer(forKey: "refreshSeconds")
        refreshSeconds = Self.refreshChoices.contains(chosen) ? chosen : 3
        UIApplication.shared.isIdleTimerDisabled = keepsScreenOn
        poller.interval = TimeInterval(refreshSeconds)
        poller.onChange = { [weak self] change in
            guard let self else { return }
            switch change {
            case .entries:
                self.entries = self.poller.entries
                let off = !Tailnet.isUp && self.entries.contains(where: self.poller.waitsForTailnet)
                if off != self.tailscaleIsOff { self.tailscaleIsOff = off }
            case .localNetworkBlocked:
                self.localNetworkBlocked = self.poller.localNetworkBlocked
            case .history, .local:
                break   // a page reads the history with the entries, which change after it
            }
        }
    }

    func start() {
        poller.start()
        poller.watching = true
    }

    func stop() { poller.stop() }

    /// This phone is off Tailscale and the machine is behind it: that is said about the phone, not
    /// as an error of the machine's.
    func waitsForTailscale(_ entry: FleetEntry) -> Bool { tailscaleIsOff && poller.waitsForTailnet(entry) }

    /// Why a machine shows no readings.
    func explanation(_ entry: FleetEntry) -> String {
        if waitsForTailscale(entry) { return entry.lastSeenText().map { "Last seen \($0)" } ?? "Not reached yet" }
        return entry.problemText() ?? "Connecting…"
    }
}
