//
//  File:      FleetAddressTests.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Which address a machine is asked at, and that it is listed once: seen on this network, added
//             by the user, reported by the machine, remembered from last time, or taken off the list.
//  Notes:     Also which addresses count as Tailscale ones, and reading the one a machine reports (Tailnet).
//
import XCTest
@testable import SiliconScopeFleet

final class FleetAddressTests: XCTestCase {
    private func here(_ name: String, _ host: String) -> FleetAddress { FleetAddress(name: name, host: host, port: 7799) }
    private func entry(_ name: String, _ host: String) -> ManualEndpoint { ManualEndpoint(name: name, host: host, port: 7799) }

    func testAMachineWithSeveralAddressesIsListedOnceAtTheBestOne() {
        let atHome = FleetAddress.list(discovered: [here("gpu", "192.168.0.9")], added: [entry("gpu", "100.101.102.103")],
                                       remembered: [entry("gpu", "192.168.0.4")], hidden: [])
        XCTAssertEqual(atHome, [here("gpu", "192.168.0.9")])
        let away = FleetAddress.list(discovered: [], added: [entry("gpu", "100.101.102.103")],
                                     remembered: [entry("gpu", "192.168.0.4")], hidden: [])
        XCTAssertEqual(away, [here("gpu", "100.101.102.103")])
    }

    func testARememberedMachineStaysListedWhileItIsNotHere() {
        let list = FleetAddress.list(discovered: [here("mac", "192.168.0.2")], added: [],
                                     remembered: [entry("nas", "192.168.0.3")], hidden: [])
        XCTAssertEqual(list.map(\.name), ["mac", "nas"])
    }

    /// Paired at home, so the only address anyone entered is the one it has there.
    func testAwayFromHomeAMachineIsAskedAtTheTailnetAddressItReported() {
        let lan = entry("gpu", "192.168.0.4"), tailnet = entry("gpu", "100.101.102.103")
        func list(here: Bool = false, added: [ManualEndpoint] = [], tailscale: Bool) -> [String] {
            FleetAddress.list(discovered: here ? [self.here("gpu", "192.168.0.9")] : [], added: added, reported: [tailnet],
                              remembered: [lan], hidden: [], tailnetIsUp: tailscale).map(\.host)
        }
        XCTAssertEqual(list(tailscale: true), ["100.101.102.103"])
        XCTAssertEqual(list(tailscale: false), ["192.168.0.4"])
        XCTAssertEqual(list(here: true, tailscale: true), ["192.168.0.9"], "at home it is asked directly")

        // The installer's first link carries the LAN address, which leads nowhere from outside.
        XCTAssertEqual(list(added: [entry("gpu", "192.168.0.5")], tailscale: true), ["100.101.102.103"])
        XCTAssertEqual(list(added: [entry("gpu", "192.168.0.5")], tailscale: false), ["192.168.0.5"])
        XCTAssertEqual(list(added: [entry("gpu", "gpu.example.com")], tailscale: true), ["gpu.example.com"],
                       "an address that works from anywhere stays the user's choice")
    }

    func testARemovedMachineIsNotBroughtBackByItsReportedAddress() {
        XCTAssertEqual(FleetAddress.list(discovered: [], added: [], reported: [entry("nas", "100.101.102.104")],
                                         remembered: [], hidden: ["nas"], tailnetIsUp: true), [])
    }

    func testLocalAddresses() {
        for host in ["10.0.0.1", "172.16.0.1", "172.31.255.1", "192.168.1.2", "169.254.3.4", "Mac.local"] {
            XCTAssertTrue(FleetAddress.isLocal(host), host)
        }
        for host in ["100.101.102.103", "172.32.0.1", "172.15.0.1", "192.169.0.1", "8.8.8.8", "gpu-box", "gpu.example.com"] {
            XCTAssertFalse(FleetAddress.isLocal(host), host)
        }
    }

    func testReadingAReportedTailnetAddress() {
        XCTAssertEqual(Tailnet.endpoint("100.101.102.103:7799")?.host, "100.101.102.103")
        XCTAssertEqual(Tailnet.endpoint("100.101.102.103:9000")?.port, 9000)
        XCTAssertEqual(Tailnet.endpoint("[fd7a:115c:a1e0::1]:7799")?.host, "fd7a:115c:a1e0::1")
        for text in ["", "100.101.102.103", "100.101.102.103:", "100.101.102.103:0", "100.101.102.103:70000",
                     "192.168.0.9:7799", "example.com:7799", "fd7a:115c:a1e0::"] {
            XCTAssertNil(Tailnet.endpoint(text), text)
        }
    }

    func testARemovedMachineStaysOffTheListUntilItIsAdded() {
        XCTAssertEqual(FleetAddress.list(discovered: [here("nas", "192.168.0.3")], added: [],
                                         remembered: [entry("nas", "192.168.0.3")], hidden: ["nas"]), [])
        XCTAssertEqual(FleetAddress.list(discovered: [here("nas", "192.168.0.3")], added: [entry("nas", "100.101.102.104")],
                                         remembered: [], hidden: ["nas"]), [here("nas", "192.168.0.3")])
    }

    func testTailnetAddresses() {
        for host in ["100.64.0.0", "100.101.102.103", "100.127.255.255", "fd7a:115c:a1e0::1", "gpu-box.tail1234.ts.net",
                     "GPU.Tail1234.TS.NET"] {
            XCTAssertTrue(Tailnet.contains(host), host)
        }
        for host in ["100.63.255.255", "100.128.0.0", "192.168.0.9", "10.0.0.1", "fd7a:115c:a1e1::1", "fe80::1",
                     "gpu-box", "gpu-box.local", ""] {
            XCTAssertFalse(Tailnet.contains(host), host)
        }
    }
}
