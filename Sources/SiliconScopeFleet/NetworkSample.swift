//
//  File:      NetworkSample.swift
//  Created:   2026-06-08
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What the network is doing: the total rates, the rate of each interface, and the local addresses. Value types;
//             NetworkSampler in SiliconScopeCore fills them.
//  Notes:     `interfaces` is an additive field: decode uses decodeIfPresent so older recordings and fleet wire frames
//             (which omit it) still decode as an empty array rather than throwing .keyNotFound.
//
import Foundation

/// Per-interface throughput for one sample tick.
public struct InterfaceStat: Sendable, Equatable, Codable, Identifiable {
    /// Friendly display name from SystemConfiguration, e.g. "Wi-Fi", "Ethernet", "Thunderbolt Bridge".
    /// Falls back to the BSD name when SC has no display name.
    public var name: String
    /// BSD interface name, e.g. "en0".
    public var bsdName: String
    public var downloadBytesPerSec: Double
    public var uploadBytesPerSec: Double
    public var id: String { bsdName }

    public init(name: String, bsdName: String,
                downloadBytesPerSec: Double, uploadBytesPerSec: Double) {
        self.name = name
        self.bsdName = bsdName
        self.downloadBytesPerSec = downloadBytesPerSec
        self.uploadBytesPerSec = uploadBytesPerSec
    }
}

public struct NetworkSample: Sendable, Equatable, Codable {
    /// Interfaces listed in the breakdown, at most: the dashboard card keeps its height.
    public static let maxInterfaceRows = 2

    public var downloadBytesPerSec: Double = 0
    public var uploadBytesPerSec: Double = 0
    /// Per-interface breakdown for active physical interfaces with an IP address, in fixed order.
    /// Empty on recordings / fleet frames that predate this field.
    public var interfaces: [InterfaceStat] = []

    /// nil on older recordings/remote agents; [] means no usable local addresses.
    public var localAddresses: [NetworkAddress]?

    /// Address association is always by BSD identity within this snapshot, including replay.
    /// nil means this recording did not report addresses; [] means none for this interface.
    public func addresses(for bsdName: String) -> [NetworkAddress]? {
        localAddresses.map { NetworkAddress.ordered($0.filter { $0.interface == bsdName }) }
    }

    public init() {}

    /// Hand-written decoder so `interfaces` decodes as [] when absent (older recordings /
    /// fleet wire), rather than throwing .keyNotFound and dropping the entire frame.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        downloadBytesPerSec = try c.decodeIfPresent(Double.self, forKey: .downloadBytesPerSec) ?? 0
        uploadBytesPerSec   = try c.decodeIfPresent(Double.self, forKey: .uploadBytesPerSec)   ?? 0
        interfaces          = try c.decodeIfPresent([InterfaceStat].self, forKey: .interfaces)  ?? []
        localAddresses = try c.decodeIfPresent([NetworkAddress].self, forKey: .localAddresses)
    }
}

public struct NetworkAddress: Sendable, Equatable, Codable, Identifiable {
    public var interface: String
    public var address: String
    public var isIPv6: Bool
    public var isPrimary: Bool
    public var id: String { interface + ":" + address }
    public init(interface: String, address: String, isIPv6: Bool, isPrimary: Bool) {
        self.interface = interface; self.address = address
        self.isIPv6 = isIPv6; self.isPrimary = isPrimary
    }

    /// Without repeats, the default route's first, then IPv4 before IPv6.
    public static func ordered(_ addresses: [NetworkAddress]) -> [NetworkAddress] {
        var seen = Set<String>()
        return addresses.filter { seen.insert($0.id).inserted }.sorted {
            if $0.isPrimary != $1.isPrimary { return $0.isPrimary }
            if $0.isIPv6 != $1.isIPv6 { return !$0.isIPv6 }
            return $0.id < $1.id
        }
    }
}
