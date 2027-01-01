//
//  File:      FleetLastSeenStore.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  When each machine last answered, kept across launches, so a machine that is already
//             down when the viewer opens can say when it was last seen.
//  Notes:     Only the time is kept, never the readings: an old value shown later would pass for a
//             current one. Keyed by the pairing key, like the other Fleet stores. `defaults` is
//             injectable for tests.
//
import Foundation

public struct FleetLastSeenStore {
    private static let prefix = "ai.calidalab.SiliconScope.fleet-last-seen."
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public func lastSeen(for key: String) -> Date? {
        defaults.object(forKey: Self.prefix + key) as? Date
    }

    public func set(_ date: Date, for key: String) {
        defaults.set(date, forKey: Self.prefix + key)
    }

    public func remove(for key: String) {
        defaults.removeObject(forKey: Self.prefix + key)
    }
}
