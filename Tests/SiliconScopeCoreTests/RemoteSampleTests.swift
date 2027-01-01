//
//  File:      RemoteSampleTests.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  A remote Mac's readings, back from the wire, read as they did on that Mac: its memory lanes, and the
//             throttle verdicts both apps make from them.
//  Notes:     Each reading goes through the real encoder and real JSON.
//
import XCTest
@testable import SiliconScopeCore

final class RemoteSampleTests: XCTestCase {
    private let topology = CPUTopology(chipName: "Apple M1 Max", eCoreCount: 2, pCoreCount: 8,
                                       eFreqsMHz: [600, 2064], pFreqsMHz: [600, 3228], gpuFreqsMHz: [389, 1296])

    private func served(_ s: SystemSnapshot, gpuClockPeak: Double = 1296) throws -> MachineMetrics {
        let m = MachineMetrics.mac(snapshot: s, topology: topology, hostname: "studio", machineId: "m",
                                   osName: "macOS 27.2", agentVersion: "1.5.0", tsMillis: 0, loadAvg1: 1,
                                   anePeakWatts: 1, mediaPeakGBs: 1, bandwidthPeakGBs: 80, gpuClockPeakMHz: gpuClockPeak)
        return try JSONDecoder().decode(MachineMetrics.self, from: JSONEncoder().encode(m))
    }

    private func bandwidth(_ b: BandwidthSample) throws -> BandwidthSample {
        var s = SystemSnapshot(); s.bandwidth = b
        return try XCTUnwrap(served(s).apple).bandwidth.sample
    }

    /// The total travels beside the lanes, and was taken to mean there were none: a remote Mac's
    /// lanes and its Media Engine read "—" although it had measured and sent them.
    func testMeasuredLanesArriveAsLanes() throws {
        var b = BandwidthSample(); b.cpuGBs = 6; b.gpuGBs = 41; b.mediaGBs = 0; b.aneGBs = 3; b.otherGBs = 2
        let remote = try bandwidth(b)
        XCTAssertTrue(remote.hasRequestorSplit)
        XCTAssertEqual(remote.laneText(remote.gpuGBs), "41 GB/s")
        XCTAssertEqual(remote.mediaText, "0.0 GB/s")
        XCTAssertEqual(remote.totalGBs, 52, accuracy: 1e-9)
    }

    func testAChipThatReadsOnlyATotalStillSaysSo() throws {
        var b = BandwidthSample(); b.measuredTotalGBs = 737
        let remote = try bandwidth(b)
        XCTAssertFalse(remote.hasRequestorSplit)
        XCTAssertEqual(remote.totalText, "737 GB/s")
        var floor = BandwidthSample(); floor.belowGBs = 128
        XCTAssertEqual(try bandwidth(floor).totalText, "< 128 GB/s")
        XCTAssertFalse(try bandwidth(floor).hasRequestorSplit)
    }

    /// The iPhone judges from the wire values, the Mac app from the snapshot made of them.
    func testBothAppsReachTheSameThrottleVerdict() throws {
        for (celsius, clock, expected) in [(97.0, 1500.0, true), (97, 3200, false), (60, 1500, false)] {
            var s = SystemSnapshot()
            s.cpu.pUsage = 0.9; s.cpu.pFreqMHz = clock
            s.gpu.usage = 0.95; s.gpu.freqMHz = clock * 1296 / 3228   // the same share of its ceiling as the CPU
            s.power.gpuWatts = 30
            s.temperature.cpuCelsius = celsius - 5; s.temperature.cpuMaxCelsius = celsius
            s.thermal.pressure = .serious
            let m = try served(s)
            let (snapshot, topo) = m.toDashboardSnapshot()
            XCTAssertEqual(m.cpuThrottling, expected)
            XCTAssertEqual(m.cpuThrottling, MetricsEngine.cpuThrottling(latest: snapshot, topology: topo))
            XCTAssertEqual(m.gpuThrottling, expected)
            XCTAssertEqual(m.gpuThrottling, MetricsEngine.gpuThrottling(latest: snapshot, gpuClockPeakMHz: 1296))
        }
    }
}
