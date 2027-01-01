//
//  File:      FleetSummaryTests.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The one line a list shows per machine: what it picks for each kind of machine, and that a
//             reading the machine did not send is left out.
//  Notes:     Byte totals are whole GiB, so the formatted values are exact.
//
import XCTest
@testable import SiliconScopeFleet

final class FleetSummaryTests: XCTestCase {
    private static let gib: Int64 = 1_073_741_824

    private func machine(kind: String, gpus: [FleetGPU] = [], rateAge: TimeInterval? = nil,
                         disks: [FleetDisk]? = nil, thermal: FleetThermal? = nil) -> MachineMetrics {
        let rate = rateAge.map {
            FleetTokenRate(tokensPerSec: 41.6, source: "llama.cpp", model: nil,
                           measuredAt: Int64((Date().timeIntervalSince1970 - $0) * 1000), ttftSec: nil)
        }
        return MachineMetrics(machineId: "m", hostname: "m", os: "", kind: kind, agentVersion: "1.5.0", ts: 0,
                              cpu: FleetCPU(cores: 8, usagePercent: 12.4, loadAvg1: 0),
                              memory: FleetMemory(totalBytes: 64 * Self.gib, usedBytes: 41 * Self.gib, availableBytes: 0),
                              gpus: gpus, llm: rate.map { FleetLLM(ollama: nil, rate: $0) }, disks: disks, thermal: thermal)
    }

    private func card(_ index: Int, load: Double, celsius: Double, vram: Int64) -> FleetGPU {
        FleetGPU(index: index, name: "RTX 3090", driver: "", vramTotalBytes: 24 * Self.gib, vramUsedBytes: vram * Self.gib,
                 utilizationPercent: load, temperatureC: celsius, powerDrawW: 0, powerLimitW: 0, processes: [])
    }

    private func line(_ m: MachineMetrics) -> [String] { FleetSummary(m).items.map(\.value) }

    func testAGPUBoxIsItsCard() {
        let m = machine(kind: "linux", gpus: [card(0, load: 87, celsius: 71, vram: 21)])
        XCTAssertEqual(line(m), ["87%", "71°C", "21/24 GB"])
        XCTAssertEqual(FleetSummary(m).items[1].celsius, 71)
    }

    func testSeveralCardsShowEachLoadTheHottestAndAllTheVRAM() {
        let m = machine(kind: "linux", gpus: [card(0, load: 87, celsius: 60, vram: 20), card(1, load: 3, celsius: 82, vram: 1)])
        XCTAssertEqual(line(m), ["87% / 3%", "82°C", "21/48 GB"])
    }

    func testAMacIsItsCPUGPUAndMemory() {
        let m = machine(kind: "mac", gpus: [card(0, load: 30, celsius: 0, vram: 0)],
                        thermal: FleetThermal(pressure: nil, cpuCelsius: 54, cpuMaxCelsius: 61))
        XCTAssertEqual(line(m), ["12%", "30%", "61°C", "41/64 GB"])
    }

    func testAServerIsItsCPUAndFullestDisk() {
        let disks = [FleetDisk(mount: "/", totalBytes: 100, freeBytes: 90), FleetDisk(mount: "/data", totalBytes: 100, freeBytes: 38)]
        XCTAssertEqual(line(machine(kind: "linux", disks: disks)), ["12%", "62%"])
        XCTAssertEqual(line(machine(kind: "linux")), ["12%", "41/64 GB"], "no disks reported")
    }

    func testAFreshDecodeRateComesFirstAndAStaleOneIsDropped() {
        XCTAssertEqual(line(machine(kind: "linux", rateAge: 5)).first, "42 tok/s")
        XCTAssertEqual(line(machine(kind: "linux", rateAge: 600)).first, "12%")
    }

    func testAMissingSensorIsLeftOut() {
        XCTAssertEqual(line(machine(kind: "linux", gpus: [card(0, load: 5, celsius: 0, vram: 1)])), ["5%", "1/24 GB"])
    }
}
