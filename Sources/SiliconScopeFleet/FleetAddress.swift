//
//  File:      FleetAddress.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Where each machine is asked. One machine can be known by several addresses at once: the
//             one it advertises on this network, one the user added (Tailscale, a VPN), and the one it
//             last had here. This picks one per machine, so the list has one row for it at home and away.
//  Notes:     The name is the identity: it keys the token and the pinned certificate, so two addresses with
//             the same name are the same machine by definition. Pure, so the rules are testable without a
//             network.
//
import Foundation

struct FleetAddress: Equatable, Sendable {
    let name: String     // mDNS instance name, or the name a manual entry was given — the pairing key
    let host: String
    let port: Int

    init(name: String, host: String, port: Int) { self.name = name; self.host = host; self.port = port }
    init(_ e: ManualEndpoint) { self.init(name: e.name, host: e.host, port: e.port) }

    /// One address per machine, by name. An address seen on this network now beats an added one: it
    /// is current and direct. An added one beats the remembered one, which is only where the machine
    /// was last time.
    ///
    /// `hidden` are machines the user took off the list. Discovery keeps offering those, so they are
    /// left out here — unless the user has since added an address for one, which says they want it.
    static func list(discovered: [FleetAddress], added: [ManualEndpoint], remembered: [ManualEndpoint],
                     hidden: Set<String>) -> [FleetAddress] {
        var byName: [String: FleetAddress] = [:]
        for e in remembered where !hidden.contains(e.name) { byName[e.name] = FleetAddress(e) }
        for e in added { byName[e.name] = FleetAddress(e) }
        for a in discovered where !hidden.contains(a.name) || byName[a.name] != nil { byName[a.name] = a }
        return byName.values.sorted { $0.name < $1.name }
    }
}
