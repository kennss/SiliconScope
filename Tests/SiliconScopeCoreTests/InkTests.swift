//
//  File:      InkTests.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Tests for turning a colour into its quieter form for large areas.
//  Notes:     A dropped opacity drew free memory nearly white in the Memory card's bar.
//
import SwiftUI
import XCTest
@testable import SiliconScopeUI

final class InkTests: XCTestCase {
    func testAColoursOpacitySurvives() {
        let free = Ink(Palette.Memory.free)
        XCTAssertEqual(free.a, 0.10, accuracy: 0.001)
        XCTAssertEqual(free.fill.a, 0.10, accuracy: 0.001, "quieter, not solid")
        XCTAssertEqual(Ink(free.fill.color).a, 0.10, accuracy: 0.001)
        XCTAssertEqual(Ink(Palette.memory.color).fill.a, 1, accuracy: 0.001)
    }
}
