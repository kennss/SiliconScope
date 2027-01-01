//
//  File:      FleetEntryTests.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Pins what a viewer may say about a machine. Up to v4.9.7 a machine that died kept its
//             green dot and its last readings for as long as the app ran, because the status was read
//             from "are there metrics" before "did the last poll fail".
//
import XCTest
@testable import SiliconScopeFleet

final class FleetEntryTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    private let timeout = FleetFetchError.httpFailed("timed out")

    private func entry(lastSeen: Date? = nil) -> FleetEntry {
        FleetEntry(source: FakeSource("box", FakeAgent()), lastSeen: lastSeen)
    }

    func testAnswerMakesItLive() {
        var e = entry()
        XCTAssertEqual(e.status, .connecting)
        e.received(.fixture("box-1"), at: t0)
        XCTAssertEqual(e.status, .live)
        XCTAssertEqual(e.lastSeen, t0)
        XCTAssertNil(e.problemText(now: t0))
    }

    /// One lost request is not an outage, and the readings are still recent enough to show.
    func testOneFailureWithinTheGraceKeepsTheReadings() {
        var e = entry()
        e.received(.fixture("box-1"), at: t0)
        e.failed(timeout, at: t0 + FleetEntry.grace(interval: 3))
        XCTAssertEqual(e.status, .live)
        XCTAssertNotNil(e.metrics)
    }

    func testSilencePastTheGraceDropsTheReadings() {
        var e = entry()
        e.received(.fixture("box-1"), at: t0)
        e.failed(timeout, at: t0 + FleetEntry.grace(interval: 3) + 1)
        XCTAssertEqual(e.status, .noResponse)
        XCTAssertNil(e.metrics)
        XCTAssertEqual(e.lastSeen, t0)
        XCTAssertEqual(e.displayName, "box-1", "the name must not change when the readings go")
        XCTAssertTrue(try XCTUnwrap(e.problemText(now: t0 + 60)).hasPrefix("No response · last seen "))
    }

    /// Never reached: a setup problem, so the transport's own words are what helps.
    func testNeverReachedShowsTheError() {
        var e = entry()
        e.failed(timeout, at: t0)
        XCTAssertEqual(e.status, .noResponse)
        XCTAssertEqual(e.problemText(now: t0), "timed out")
    }

    func testDownSinceBeforeThisLaunchStillSaysWhen() {
        var e = entry(lastSeen: t0)
        e.failed(timeout, at: t0 + 7200)
        XCTAssertTrue(try XCTUnwrap(e.problemText(now: t0 + 7200)).hasPrefix("No response · last seen "))
    }

    /// No grace for these two: the machine answered, and the answer was no.
    func testRefusalsDropTheReadingsAtOnce() {
        var unpaired = entry()
        unpaired.received(.fixture("box-1"), at: t0)
        unpaired.failed(FleetFetchError.unauthorized, at: t0 + 3)
        XCTAssertEqual(unpaired.status, .pairingRequired)
        XCTAssertNil(unpaired.metrics)

        var rekeyed = entry()
        rekeyed.received(.fixture("box-1"), at: t0)
        rekeyed.failed(FleetFetchError.certMismatch, at: t0 + 3)
        XCTAssertEqual(rekeyed.status, .certificateChanged)
        XCTAssertNil(rekeyed.metrics)
    }

    func testRecovers() {
        var e = entry()
        e.received(.fixture("box-1"), at: t0)
        e.failed(timeout, at: t0 + 60)
        e.received(.fixture("box-1"), at: t0 + 63)
        XCTAssertEqual(e.status, .live)
        XCTAssertNil(e.error)
    }

    /// A window reopened after an hour: hour-old readings may stay on screen but are not live, and
    /// the first failure removes them.
    func testReadingsFromBeforeAPauseAreNotLive() {
        var e = entry()
        e.received(.fixture("box-1"), at: t0)
        e.resumed(at: t0 + 5)
        XCTAssertEqual(e.status, .live)
        e.resumed(at: t0 + 3600)
        XCTAssertEqual(e.status, .connecting)
        XCTAssertNotNil(e.metrics)
        e.failed(timeout, at: t0 + 3606)
        XCTAssertEqual(e.status, .noResponse)
        XCTAssertNil(e.metrics)
    }

    func testLastSeenNamesTheDayWhenItWasNotToday() throws {
        let e = entry(lastSeen: t0)
        let sameDay = try XCTUnwrap(e.lastSeenText(now: t0))
        let later = try XCTUnwrap(e.lastSeenText(now: t0 + 3 * 86_400))
        XCTAssertNotEqual(sameDay, later)
        XCTAssertGreaterThan(later.count, sameDay.count)
    }
}
