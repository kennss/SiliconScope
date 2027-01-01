//
//  File:      FleetReadoutTests.swift
//  Created:   2026-10-18
//  Updated:   2027-01-01
//  Developer: SiliconScope contributors
//  Overview:  Locks in the wording rules for a remote GPU's watts and temperature: unknown values
//             are absent, a live 0 W is a reading, averaged watts are marked, Linux passes through.
//             Also the lines of a machine's page, which both apps print.
//  Notes:     Machines are built by hand, shaped like what the Mac encoder and the Go agent send.
//
import XCTest
@testable import SiliconScopeCore

final class FleetReadoutTests: XCTestCase {
    private func gpu(watts: Double, temp: Double) -> FleetGPU {
        FleetGPU(index: 0, name: "g", driver: "d", vramTotalBytes: 1, vramUsedBytes: 0,
                 utilizationPercent: 0, temperatureC: temp, powerDrawW: watts, powerLimitW: 0, processes: [])
    }

    private func apple(window: Double?, gpuWindow: Double? = nil) -> FleetApple {
        FleetApple(chip: "M", aneWatts: 0, anePeakWatts: 1, mediaGBs: 0, mediaPeakGBs: 1, socWatts: 0,
                   power: FleetPower(cpuWatts: 0, eCpuWatts: 0, pCpuWatts: 0, gpuWatts: 0, aneWatts: 0,
                                     dramWatts: 0, windowSeconds: window, gpuWindowSeconds: gpuWindow),
                   bandwidth: FleetBandwidth(cpuGBs: 0, gpuGBs: 0, mediaGBs: 0, otherGBs: 0,
                                             totalGBs: 0, isEstimated: false),
                   fanRPMs: [])
    }

    func testMacWattsPendingIsUnknown() {
        XCTAssertNil(FleetReadout.gpuWatts(gpu(watts: 0, temp: 40), apple: apple(window: 0)))
    }

    func testMacGPUOwnClockOverridesPendingRails() {
        XCTAssertEqual(FleetReadout.gpuWatts(gpu(watts: 0.3, temp: 40), apple: apple(window: 0, gpuWindow: 2)), "0.3W")
    }

    func testMacLiveZeroWattsIsAReading() {
        XCTAssertEqual(FleetReadout.gpuWatts(gpu(watts: 0, temp: 40), apple: apple(window: nil)), "0.0W")
    }

    /// A GPU busy at its lowest clock draws under 1 W (0.5 W at 65–78 % on an M1 Max); whole-watt
    /// truncation printed it as "0W" beside a busy GPU.
    func testSubWattGPUIsNotZero() {
        XCTAssertEqual(FleetReadout.gpuWatts(gpu(watts: 0.5, temp: 40), apple: apple(window: nil)), "0.5W")
    }

    func testWattsPrecision() {
        XCTAssertEqual(FleetReadout.watts(0.04), "0.0")
        XCTAssertEqual(FleetReadout.watts(9.94), "9.9")
        XCTAssertEqual(FleetReadout.watts(9.96), "10")     // never "10.0"
        XCTAssertEqual(FleetReadout.watts(387.6), "388")   // rounded, not truncated
    }

    func testMacAveragedWattsAreMarked() {
        XCTAssertEqual(FleetReadout.gpuWatts(gpu(watts: 5, temp: 40), apple: apple(window: 1800)), "~5.0W")
    }

    func testMacZeroTemperatureIsAbsent() {
        XCTAssertNil(FleetReadout.gpuTemperature(gpu(watts: 1, temp: 0), apple: apple(window: nil)))
        XCTAssertEqual(FleetReadout.gpuTemperature(gpu(watts: 1, temp: 41.6), apple: apple(window: nil)), "41°C")
    }

    func testLinuxZerosPassThrough() {
        XCTAssertEqual(FleetReadout.gpuWatts(gpu(watts: 0, temp: 0), apple: nil), "0.0W")
        XCTAssertEqual(FleetReadout.gpuTemperature(gpu(watts: 0, temp: 0), apple: nil), "0°C")
    }

    // MARK: - A machine's page

    private func nvidia(reasons: [String]? = nil, limit: Double = 390) -> FleetGPU {
        FleetGPU(index: 0, name: "RTX 3090", driver: "d", vramTotalBytes: 24 << 30, vramUsedBytes: 6 << 30,
                 utilizationPercent: 97, temperatureC: 71, powerDrawW: 349.6, powerLimitW: limit, processes: [],
                 memUtilPercent: 63, smClockMHz: 1800, smClockMaxMHz: 2130, pstate: "P2", fanPercent: 78,
                 decoderPercent: 12, throttleReasons: reasons)
    }

    func testGPUPowerNamesItsLimitOnlyWhereThereIsOne() {
        XCTAssertEqual(FleetReadout.gpuPower(nvidia()), "350 / 390 W")
        XCTAssertEqual(FleetReadout.gpuPower(nvidia(limit: 0)), "350 W")
    }

    /// A line is there only for what the card reports: this one has no memory clock.
    func testGPUDetailListsWhatTheCardReports() {
        let lines = FleetReadout.gpuDetail(nvidia(reasons: []))
        XCTAssertEqual(lines.map(\.key), ["Memory bandwidth", "Core clock", "Fan", "NVENC / NVDEC", "Clocks held by"])
        XCTAssertEqual(lines.map(\.value), ["63% busy", "1800 / 2130 MHz · P2", "78%", "— / 12%", "nothing"])
        XCTAssertFalse(FleetReadout.gpuDetail(nvidia()).contains { $0.key == "Clocks held by" }, "not said is not nothing")
    }

    /// A power cap is the card working at its limit; heat is worth a look; hardware slowdown is wrong.
    func testWhatHoldsTheClocksDownIsFlaggedByItsCause() {
        func level(_ reasons: [String]) -> FleetReading.Level? { FleetReadout.gpuDetail(nvidia(reasons: reasons)).last?.level }
        XCTAssertEqual(level(["power cap"]), .normal)
        XCTAssertEqual(level(["power cap", "thermal (software)"]), .warn)
        XCTAssertEqual(level(["thermal (software)", "hardware slowdown"]), .critical)
    }

    func testHardwareNamesAMacByItsChip() {
        func machine(_ cpu: FleetCPU, _ gpus: [FleetGPU], _ apple: FleetApple?) -> MachineMetrics {
            MachineMetrics(machineId: "m", hostname: "m", os: "o", kind: apple == nil ? "linux" : "mac", agentVersion: "1",
                           ts: 0, cpu: cpu, memory: FleetMemory(totalBytes: 64 << 30, usedBytes: 0, availableBytes: 0),
                           gpus: gpus, apple: apple)
        }
        let mac = FleetCPU(cores: 10, usagePercent: 0, loadAvg1: 0, eCores: 2, pCores: 8,
                           eLevelName: "Efficiency", pLevelName: "Performance")
        XCTAssertEqual(FleetReadout.hardware(machine(mac, [gpu(watts: 0, temp: 0)], apple(window: nil))),
                       "M · 10 cores 2E+8P · 64 GB RAM")
        let box = FleetCPU(cores: 16, usagePercent: 0, loadAvg1: 0)
        XCTAssertEqual(FleetReadout.hardware(machine(box, [nvidia()], nil)), "16 cores · 64 GB RAM · RTX 3090 24 GB")
        XCTAssertEqual(FleetReadout.hardware(machine(box, [], nil)), "16 cores · 64 GB RAM")
    }

    func testAgeIsCoarse() {
        XCTAssertEqual([10, 200, 7300, 200_000].map(FleetReadout.age), ["just now", "3 min ago", "2 h ago", "2 d ago"])
    }
}
