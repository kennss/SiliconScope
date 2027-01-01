//
//  File:      FleetOrderStore.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The order the user gave the machines on this device, kept across launches. Empty until they give one, and then the
//             list is sorted by name.
//  Notes:     Keyed by the pairing key, like the other Fleet stores, so a machine keeps its place under a new name. One that is not
//             on the list at the moment keeps its place too. The Android app follows the same rules. `defaults` is injectable for
//             tests.
//
import Foundation

public struct FleetOrderStore {
    private static let key = "ai.calidalab.SiliconScope.fleet-order"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public private(set) var names: [String] {
        get { defaults.stringArray(forKey: Self.key) ?? [] }
        nonmutating set { defaults.set(newValue, forKey: Self.key) }
    }

    /// Keep `listed`, the machines on the list now, in this order. One that has a place and isn't among them stays
    /// behind the machine it was behind.
    func arrange(_ listed: [String]) {
        var arranged = listed
        var place = 0   // behind the machine just passed
        for name in names {
            if !arranged.contains(name) { arranged.insert(name, at: place) }
            place = arranged.firstIndex(of: name)! + 1
        }
        names = arranged
    }

    func remove(_ name: String) {
        if names.contains(name) { names.removeAll { $0 == name } }
    }
}
