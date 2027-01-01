//
//  File:      FleetManualStore.swift
//  Created:   2026-07-22
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Persistence for MANUALLY-added fleet endpoints — machines the viewer can't auto-discover
//             because they aren't on the local subnet: a lab/office GPU box or a cloud instance reached
//             over Tailscale, a VPN, or an SSH tunnel (mDNS is link-local and doesn't traverse L3). Each
//             entry is just a host:port the aggregator connects to directly; the existing TLS TOFU pin +
//             bearer-token pairing layer on top, so a manual endpoint is exactly as secure as a
//             discovered one — only auto-discovery is skipped.
//  Notes:     Stored as a JSON array in UserDefaults (public host:port only — the token lives in the
//             Keychain via FleetPairingStore, keyed by `name`). `name` is the display label AND the
//             pairing key, so each name and each host:port is kept once: adding a machine again
//             replaces its address.
//             The pasted one-line handoff itself is `PairingLink`, shared with the agents.
//
import Foundation

/// One manually-added agent endpoint (off-LAN: Tailscale / VPN / tunnel / cloud).
public struct ManualEndpoint: Codable, Identifiable, Equatable, Sendable {
    public let name: String     // display label + pairing key (FleetPairingStore is keyed by this)
    public let host: String     // IP, hostname, or Tailscale MagicDNS name
    public let port: Int
    public var id: String { "\(host):\(port)" }

    public init(name: String, host: String, port: Int) {
        self.name = name; self.host = host; self.port = port
    }
}

public enum FleetManualStore {
    private static let key = "ai.calidalab.SiliconScope.fleet-manual"

    public static func all() -> [ManualEndpoint] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let list = try? JSONDecoder().decode([ManualEndpoint].self, from: data) else { return [] }
        return list
    }

    /// Add, replacing any entry with the same name or the same host:port.
    public static func add(_ e: ManualEndpoint) {
        save(all().filter { $0.name != e.name && $0.id != e.id } + [e])
    }

    public static func remove(name: String) {
        save(all().filter { $0.name != name })
    }

    private static func save(_ list: [ManualEndpoint]) {
        if let data = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
