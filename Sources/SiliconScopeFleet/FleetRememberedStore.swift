//
//  File:      FleetRememberedStore.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The addresses a viewer has learned for each paired machine, for one that opens anew each time
//             (the iPhone app): where it last was on the local network (`lan`), so it can be listed and asked at
//             once, before mDNS answers; and where it says it is on Tailscale (`tailnet`), so a machine paired at
//             home is reached from elsewhere too.
//  Notes:     Used only by a poller made with `remembersMachines`. Only paired machines are remembered: an
//             unpaired one is just something on the network. JSON arrays in UserDefaults, like FleetManualStore,
//             but never typed by the user (FleetAddress says which address wins).
//
import Foundation

struct FleetRememberedStore: Sendable {
    static let lan = FleetRememberedStore(key: "ai.calidalab.SiliconScope.fleet-remembered")
    static let tailnet = FleetRememberedStore(key: "ai.calidalab.SiliconScope.fleet-tailnet")

    private let key: String

    /// Forget a machine in both.
    static func forget(name: String) {
        lan.remove(name: name)
        tailnet.remove(name: name)
    }

    func all() -> [ManualEndpoint] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let list = try? JSONDecoder().decode([ManualEndpoint].self, from: data) else { return [] }
        return list
    }

    /// Writes only when the address changed, and says whether it did; this is called all the time.
    @discardableResult
    func set(_ e: ManualEndpoint) -> Bool {
        let list = all()
        guard !list.contains(e) else { return false }
        save(list.filter { $0.name != e.name } + [e])
        return true
    }

    func remove(name: String) {
        save(all().filter { $0.name != name })
    }

    private func save(_ list: [ManualEndpoint]) {
        if let data = try? JSONEncoder().encode(list) { UserDefaults.standard.set(data, forKey: key) }
    }
}
