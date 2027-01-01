//
//  File:      FleetModel.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What the iPhone app's views observe: an ObservableObject mirror of FleetPoller, which does the
//             work in SiliconScopeFleet, shared with the Mac app. The Mac's counterpart is FleetMonitor.
//  Notes:     ObservableObject rather than @Observable, which needs iOS 17. `tailscaleIsOff` is true only
//             when it matters: a machine is asked at a tailnet address, isn't answering, and this phone has
//             no tailnet address of its own. The poller remembers machines, so the list is there the moment
//             the app opens, and a machine at home says "No response" when the phone is away from it.
//
import Foundation
import SiliconScopeFleet

@MainActor
final class FleetModel: ObservableObject {
    enum Sheet: Identifiable {
        case add(PairingLink?)      // a new machine, from a link that was opened or from scratch
        case pair(FleetEntry)       // a listed machine that needs its token
        case rename(FleetEntry)

        var id: String {
            switch self {
            case .add(let link):     return "add " + (link?.url ?? "")
            case .pair(let entry):   return "pair " + entry.id
            case .rename(let entry): return "rename " + entry.id
            }
        }
    }

    @Published private(set) var entries: [FleetEntry] = []
    @Published private(set) var localNetworkBlocked = false
    @Published private(set) var tailscaleIsOff = false
    @Published var sheet: Sheet?

    let poller = FleetPoller(remembersMachines: true)

    init() {
        poller.onChange = { [weak self] change in
            guard let self else { return }
            switch change {
            case .entries:
                self.entries = self.poller.entries
                let off = self.entries.contains { $0.status != .live && Self.isBehindTailscale($0) } && !Tailnet.isUp
                if off != self.tailscaleIsOff { self.tailscaleIsOff = off }
            case .localNetworkBlocked:
                self.localNetworkBlocked = self.poller.localNetworkBlocked
            case .history, .local:
                break   // no screen shows these yet
            }
        }
    }

    func start() {
        poller.start()
        poller.watching = true
    }

    func stop() { poller.stop() }

    /// Whether the address this machine is asked at now is a Tailscale one.
    static func isBehindTailscale(_ entry: FleetEntry) -> Bool {
        (entry.source as? HTTPFleetSource)?.endpoint.host.map(Tailnet.contains) ?? false
    }
}
