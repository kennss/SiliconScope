//
//  File:      PairingLink+ThisMac.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  This Mac's own pairing link, for the two things that serve it: the app's "Share this Mac", which shows
//             it as a QR code, and sscope-agent-mac, which prints it.
//  Notes:     The addresses are read when asked, because they change with the network the Mac is on.
//
import Foundation
import SiliconScopeFleet

extension PairingLink {
    /// The name this Mac advertises unless another machine on the network already has it.
    public static var thisMacName: String {
        Host.current().localizedName ?? ProcessInfo.processInfo.hostName
    }

    public static func thisMac(name: String = thisMacName, port: Int, token: String) -> PairingLink {
        PairingLink(name: name, host: primaryIPv4() ?? ProcessInfo.processInfo.hostName, port: port, token: token,
                    tailnetAddress: Tailnet.reachableAt(port: port))
    }

    /// This machine's primary non-loopback IPv4, so the link names an address the viewer can actually reach. The
    /// fallback above is the host name, which resolves through mDNS on the same network.
    private static func primaryIPv4() -> String? {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let first = head else { return nil }
        defer { freeifaddrs(head) }
        var best: String?
        for ifa in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let flags = Int32(ifa.pointee.ifa_flags)
            guard flags & IFF_UP != 0, flags & IFF_LOOPBACK == 0,
                  ifa.pointee.ifa_addr?.pointee.sa_family == UInt8(AF_INET) else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(ifa.pointee.ifa_addr, socklen_t(ifa.pointee.ifa_addr.pointee.sa_len),
                              &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 else { continue }
            let ip = String(decoding: host.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
            let name = String(cString: ifa.pointee.ifa_name)
            if ip.hasPrefix("169.254.") { continue }         // link-local autoconf — not routable
            if name.hasPrefix("en") { return ip }            // prefer Ethernet/Wi-Fi
            if best == nil { best = ip }                     // else first usable (utun/tailscale/bridge)
        }
        return best
    }
}
