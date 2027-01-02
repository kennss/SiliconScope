//
//  File:      MachineIdentityTests.swift
//  Created:   2027-01-02
//  Updated:   2027-01-02
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The machine id sent is the agreed hash of the hardware UUID, never the UUID.
//  Notes:     The expected value was computed with Python's hmac. identity_test.go has the same one,
//             so the Mac and Go agents can't drift apart.
//
import XCTest
@testable import SiliconScopeCore

final class MachineIdentityTests: XCTestCase {
    func testPublishedID() {
        XCTAssertEqual(MachineIdentity.published("0123456789abcdef0123456789abcdef"), "9399cddd920ff333d6342bc581c2489e")
    }

    func testThisMacSendsTheHash() {
        XCTAssertEqual(MachineIdentity.thisMac, MachineIdentity.published(MachineIdentity.systemID()))
        XCTAssertNotEqual(MachineIdentity.thisMac, MachineIdentity.systemID())
    }
}
