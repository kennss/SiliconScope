//
//  File:      FleetAddressTests.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Which address a machine is asked at, and that it is listed once: seen on this network, added
//             by the user, remembered from last time, or taken off the list.
//  Notes:     Also which addresses count as Tailscale ones (Tailnet).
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
