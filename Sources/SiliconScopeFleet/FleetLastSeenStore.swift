//
//  File:      FleetLastSeenStore.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  When each machine last answered and the name it gave, kept across launches, so a
//             machine that is already down when the viewer opens can say when it was last seen, and
//             every machine has its name, and so its place in the list, before it answers.
//  Notes:     Only the time and the name are kept, never the readings: an old value shown later would pass for a
//             current one. Keyed by the pairing key, like the other Fleet stores. `defaults` is
//             injectable for tests.
//
import Foundation

public struct FleetLastSeenStore {
    private static let prefix = "ai.calidalab.SiliconScope.fleet-last-seen."
    private static let hostnamePrefix = "ai.calidalab.SiliconScope.fleet-hostname."
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public func lastSeen(for key: String) -> Date? {
        defaults.object(forKey: Self.prefix + key) as? Date
    }

    public func hostname(for key: String) -> String? {
        defaults.string(forKey: Self.hostnamePrefix + key)
    }

    public func set(_ date: Date, hostname: String?, for key: String) {
        defaults.set(date, forKey: Self.prefix + key)
        defaults.set(hostname, forKey: Self.hostnamePrefix + key)
    }

    public func remove(for key: String) {
        defaults.removeObject(forKey: Self.prefix + key)
        defaults.removeObject(forKey: Self.hostnamePrefix + key)
    }
}
