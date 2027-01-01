//
//  File:      FleetAddress.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Where each machine is asked. One machine can be known by several addresses at once: the
//             one it advertises on this network, one the user added, the one it says it has on Tailscale, and
//             the one it last had here. This picks one per machine, so the list has one row for it at home and away.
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

    /// One address per machine, by name. Best is the one seen on this network now: it is current and
    /// direct. Then the one the user added. Then, while this device is on a tailnet, the one the machine
    /// `reported` for itself there. Last the remembered one, which is only where it was last time.
    ///
    /// An added address that means something only on its own network (192.168…) gives way to the
    /// reported one: away from that network it leads nowhere, and there the machine is seen anyway.
    ///
    /// `hidden` are machines the user took off the list. Discovery keeps offering those, so they are
    /// left out here — unless the user has since added an address for one, which says they want it.
    static func list(discovered: [FleetAddress], added: [ManualEndpoint], reported: [ManualEndpoint] = [],
                     remembered: [ManualEndpoint], hidden: Set<String>,
                     tailnetIsUp: Bool = false) -> [FleetAddress] {
        var byName: [String: FleetAddress] = [:]
        for e in remembered where !hidden.contains(e.name) { byName[e.name] = FleetAddress(e) }
        for e in reported where !hidden.contains(e.name) && (tailnetIsUp || byName[e.name] == nil) {
            byName[e.name] = FleetAddress(e)
        }
        for e in added {
            let onTailnet = tailnetIsUp && isLocal(e.host) ? reported.first { $0.name == e.name } : nil
            byName[e.name] = FleetAddress(onTailnet ?? e)
        }
        for a in discovered where !hidden.contains(a.name) || byName[a.name] != nil { byName[a.name] = a }
        return byName.values.sorted { $0.name < $1.name }
    }

    /// Whether `host` leads to the machine only on its own network: a private or link-local IPv4
    /// address, or an mDNS name.
    static func isLocal(_ host: String) -> Bool {
        if host.lowercased().hasSuffix(".local") { return true }
        var v4 = in_addr()
        guard inet_pton(AF_INET, host, &v4) == 1 else { return false }
        let ip = UInt32(bigEndian: v4.s_addr)
        return ip >> 24 == 10 || ip >> 20 == 0xAC1 || ip >> 16 == 0xC0A8 || ip >> 16 == 0xA9FE
    }
}
