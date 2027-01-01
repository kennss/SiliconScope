//
//  File:      FleetMonitor.swift
//  Created:   2026-07-21
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What the Mac app's views observe of the fleet: an @Observable mirror of FleetPoller,
//             which does the work (discovery, polling, pairing, history) in SiliconScopeFleet, shared
//             with the iPhone app.
//  Notes:     State is read from here, so views track it; actions go to `poller` directly. Each value
//             is copied only when the poller says that value changed, so a view reading `history` is
//             not redrawn by a rename. Copying an array or dictionary shares its storage.
//
import Foundation
import Observation
import SiliconScopeFleet

@MainActor
@Observable
final class FleetMonitor {
    /// The app's one fleet aggregator — app-lifetime for the same reason as
    /// `SiliconScopeMonitor.shared`: discovery and sharing must come up at launch, not when a
    /// window happens to open (#51).
    static let shared = FleetMonitor()

    @ObservationIgnored let poller: FleetPoller

    private(set) var entries: [FleetEntry] = []
    private(set) var history: [String: [FleetSample]] = [:]   // machine id → rolling samples
    private(set) var localMetrics: MachineMetrics?            // This Mac, the overview's first tile
    private(set) var localHistory: [FleetSample] = []

    init(poller: FleetPoller = FleetPoller()) {
        self.poller = poller
        poller.onChange = { [weak self] change in
            guard let self else { return }
            let poller = self.poller
            switch change {
            case .entries: self.entries = poller.entries
            case .history: self.history = poller.history
            case .local:
                self.localMetrics = poller.localMetrics
                self.localHistory = poller.localHistory
            case .localNetworkBlocked: break   // macOS shows its own prompt and switch for this
            }
        }
    }
}
