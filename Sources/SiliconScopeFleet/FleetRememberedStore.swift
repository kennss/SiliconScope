//
//  File:      FleetRememberedStore.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The address each paired machine last had on the local network, so a viewer that opens anew
//             each time (the iPhone app) can list it and ask it at once, before mDNS answers, and can say
//             "No response" about a machine that is off or far away instead of leaving it out.
//  Notes:     Used only by a poller made with `remembersMachines`. Only paired machines are remembered: an
//             unpaired one is just something on the network. A JSON array in UserDefaults, like
//             FleetManualStore, but never typed by the user and always the weaker address (FleetAddress).
//
import Foundation

enum FleetRememberedStore {
    private static let key = "ai.calidalab.SiliconScope.fleet-remembered"

    static func all() -> [ManualEndpoint] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let list = try? JSONDecoder().decode([ManualEndpoint].self, from: data) else { return [] }
        return list
    }

    /// Writes only when the address changed; this is called on every discovery event.
    static func set(_ e: ManualEndpoint) {
        let list = all()
        guard !list.contains(e) else { return }
        save(list.filter { $0.name != e.name } + [e])
    }

    static func remove(name: String) {
        save(all().filter { $0.name != name })
    }

    private static func save(_ list: [ManualEndpoint]) {
        if let data = try? JSONEncoder().encode(list) { UserDefaults.standard.set(data, forKey: key) }
    }
}
