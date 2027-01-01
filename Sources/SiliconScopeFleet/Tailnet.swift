//
//  File:      Tailnet.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Whether this device is on a Tailscale network, and whether an address belongs to one — so a
//             viewer can say "Tailscale is off" once instead of a timeout for every machine behind it, and
//             an agent can tell its viewers where it is reached from outside its own network.
//  Notes:     Tailscale gives each device an address in 100.64.0.0/10 and fd7a:115c:a1e0::/48. The first is
//             also the carriers' shared range (CGNAT), so a phone on cellular can have one of its own: only
//             a tunnel interface (`utun`) counts. A short MagicDNS name ("gpu-box") can't be told from any
//             other host name and is not recognised.
//
import Foundation

public enum Tailnet {
    /// Whether `host` can only be reached over Tailscale: a tailnet IP, or a full MagicDNS name.
    public static func contains(_ host: String) -> Bool {
        let host = host.lowercased()
        if host.hasSuffix(".ts.net") { return true }
        var v4 = in_addr()
        if inet_pton(AF_INET, host, &v4) == 1 {
            return UInt32(bigEndian: v4.s_addr) & 0xFFC0_0000 == 0x6440_0000   // 100.64.0.0/10
        }
        return isTailnetIPv6(host)
    }

    private static func isTailnetIPv6(_ host: String) -> Bool {
        var v6 = in6_addr()
        guard inet_pton(AF_INET6, host, &v6) == 1 else { return false }
        return withUnsafeBytes(of: &v6) { Array($0.prefix(6)) == [0xFD, 0x7A, 0x11, 0x5C, 0xA1, 0xE0] }
    }

    /// Whether this device is on a tailnet right now.
    public static var isUp: Bool { address != nil }

    /// This device's own tailnet address: IPv4 when it has one. nil when Tailscale is off.
    public static var address: String? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return nil }
        defer { freeifaddrs(list) }
        var v6: String?
        for p in sequence(first: list, next: { $0?.pointee.ifa_next }) {
            guard let i = p?.pointee, let addr = i.ifa_addr, i.ifa_flags & UInt32(IFF_UP) != 0,
                  String(cString: i.ifa_name).hasPrefix("utun") else { continue }
            var text = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(addr, socklen_t(addr.pointee.sa_len), &text, socklen_t(text.count),
                              nil, 0, NI_NUMERICHOST) == 0 else { continue }
            let host = String(decoding: text.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
            guard contains(host) else { continue }
            if addr.pointee.sa_family == UInt8(AF_INET) { return host }
            v6 = v6 ?? host
        }
        return v6
    }

    /// What an agent serving on `port` tells its viewers about itself (MachineMetrics.tailnetAddress).
    public static func reachableAt(port: Int) -> String? {
        address.map { $0.contains(":") ? "[\($0)]:\(port)" : "\($0):\(port)" }
    }

    /// Reads what an agent said in `tailnetAddress`. Only a tailnet address is taken: a machine may say
    /// where it is on the tailnet, not send its viewers anywhere else.
    static func endpoint(_ text: String) -> (host: String, port: Int)? {
        guard let colon = text.lastIndex(of: ":"), let port = Int(text[text.index(after: colon)...]),
              (1...65535).contains(port) else { return nil }
        let host = text[..<colon].trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
        return contains(host) ? (host, port) : nil
    }
}
