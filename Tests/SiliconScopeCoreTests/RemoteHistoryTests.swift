//
//  File:      RemoteHistoryTests.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  A remote Mac's charts: the history the dashboard draws, made from the samples the poller keeps of the machine.
//  Notes:     What matters is that every series stays in step (one slot per sample, a gap where nothing was read) and in the
//             units the cards scale by: GB, GB/s and watts, not the fractions the phone's tiles draw.
//
import XCTest
@testable import SiliconScopeCore
@testable import SiliconScopeFleet

final class RemoteHistoryTests: XCTestCase {
    private let topology = CPUTopology(chipName: "Apple M4 Pro", eCoreCount: 4, pCoreCount: 10,
                                       eFreqsMHz: [], pFreqsMHz: [], gpuFreqsMHz: [])

    private func snapshot() -> SystemSnapshot {
        var s = SystemSnapshot()
        s.cpu.eUsage = 0.25; s.cpu.pUsage = 0.5
        s.gpu.usage = 0.75; s.gpu.inUseMemoryBytes = 16 << 30
        s.memory.totalBytes = 64 << 30; s.memory.wiredBytes = 32 << 30
        s.bandwidth.cpuGBs = 30; s.bandwidth.gpuGBs = 60; s.bandwidth.mediaGBs = 2
        s.network.downloadBytesPerSec = 1000; s.network.uploadBytesPerSec = 200
        s.disk.readBytesPerSec = 3000; s.disk.writeBytesPerSec = 400
        return s
    }

    private func machine(_ s: SystemSnapshot) -> MachineMetrics {
        MachineMetrics.mac(snapshot: s, topology: topology, hostname: "studio", machineId: "m", osName: "macOS 27.0",
                           agentVersion: "1.5.0", tsMillis: 0, loadAvg1: 1, anePeakWatts: 1, mediaPeakGBs: 4,
                           bandwidthPeakGBs: 100, gpuClockPeakMHz: 0)
    }

    private func history(_ samples: [FleetSample], _ m: MachineMetrics) -> MetricsEngine.History { .init(samples, of: m) }

    func testASampleBecomesWhatTheMachineItselfWouldHaveDrawn() throws {
        let s = snapshot(), m = machine(s)
        let remote = history([FleetSample(id: 0, at: Date(), m)], m)
        var local = MetricsEngine.History()
        local.push(s)
        func equal(_ series: KeyPath<MetricsEngine.History, [Double]>, _ name: String, line: UInt = #line) throws {
            XCTAssertEqual(remote[keyPath: series].count, 1, name, line: line)
            XCTAssertEqual(try XCTUnwrap(remote[keyPath: series].first), try XCTUnwrap(local[keyPath: series].first),
                           accuracy: 1e-6, name, line: line)
        }
        try equal(\.eCPU, "E"); try equal(\.pCPU, "P"); try equal(\.gpu, "GPU"); try equal(\.gpuMem, "VRAM")
        try equal(\.memory, "memory"); try equal(\.memFraction, "memory fraction")
        try equal(\.bandwidth, "bandwidth"); try equal(\.media, "media")
        try equal(\.netDown, "down"); try equal(\.netUp, "up"); try equal(\.diskRead, "read"); try equal(\.diskWrite, "write")
    }

    func testAPauseIsAGapInEverySeries() {
        let m = machine(snapshot())
        let h = history([FleetSample(id: 0, at: Date(), m), .gap(id: 1, at: Date()), FleetSample(id: 2, at: Date(), m)], m)
        for (name, series) in [("E", h.eCPU), ("P", h.pCPU), ("GPU", h.gpu), ("VRAM", h.gpuMem), ("memory", h.memory),
                               ("bandwidth", h.bandwidth), ("media", h.media), ("down", h.netDown), ("write", h.diskWrite)] {
            XCTAssertEqual(series.count, 3, name)
            XCTAssertTrue(series[0].isFinite && series[2].isFinite, name)
            XCTAssertTrue(series[1].isNaN, name)
        }
    }

    /// Another machine's recording or readings are drawn here too, so the share is of ITS memory.
    func testGPUMemoryIsAShareOfTheSampledMachinesMemory() {
        XCTAssertEqual(snapshot().gpu.inUseFraction(ofTotal: 32 << 30), 0.5)
        XCTAssertEqual(snapshot().gpu.inUseFraction(ofTotal: 0), 0)
    }
}
