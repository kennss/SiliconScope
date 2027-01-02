//
//  File:      MachineIdentity.swift
//  Created:   2027-01-02
//  Updated:   2027-01-02
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The machine id this Mac sends to a Fleet viewer: made from the hardware UUID, which
//             itself never leaves the Mac. Used by the app's "share this Mac" and the headless agent.
//  Notes:     HMAC-SHA256 of a fixed purpose, keyed by the hardware UUID, first 16 bytes as hex. The
//             Go agents do the same (agent/collect/identity.go), and both are tested with one vector.
//             Changing the purpose or the length gives every machine a new id.
//
import CryptoKit
import Foundation
import IOKit

public enum MachineIdentity {
    /// Keeps this id apart from one another application makes from the same UUID.
    private static let purpose = "ai.calidalab.SiliconScope.machine-id"

    /// The id to send for this Mac. It survives a restart, a rename and a new macOS.
    public static let thisMac = published(systemID())

    /// 32 hex digits, always the same for the same `systemID`, and no way back to it.
    static func published(_ systemID: String) -> String {
        HMAC<SHA256>.authenticationCode(for: Data(purpose.utf8), using: SymmetricKey(data: Data(systemID.utf8)))
            .prefix(16).map { String(format: "%02x", $0) }.joined()
    }

    /// The hardware UUID, or the host name where it can't be read. Never send it.
    static func systemID() -> String {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPlatformExpertDevice"))
        defer { if service != 0 { IOObjectRelease(service) } }
        if service != 0,
           let uuid = IORegistryEntryCreateCFProperty(service, "IOPlatformUUID" as CFString, kCFAllocatorDefault, 0)?
               .takeRetainedValue() as? String {
            return uuid
        }
        return ProcessInfo.processInfo.hostName
    }
}
