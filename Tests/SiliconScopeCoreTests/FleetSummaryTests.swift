//
//  File:      FleetSummaryTests.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What the Fleet screen and a machine's dashboard pick for each kind of machine, and that a
//             reading the machine did not send is left out.
//  Notes:     Byte totals are whole GiB, so the formatted values are exact.
//
import XCTest
@testable import SiliconScopeFleet

final class FleetSummaryTests: XCTestCase {
    private static let gib: Int64 = 1_073_741_824

    private func machine(kind: String, gpus: [FleetGPU] = [], rateAge: TimeInterval? = nil,
                         disks: [FleetDisk]? = nil, thermal: FleetThermal? = nil,
                         containers: [FleetContainer]? = nil, aiRuntime: FleetAIRuntime? = nil,
                         processes: [FleetProcess]? = nil) -> MachineMetrics {
        let rate = rateAge.map {
            FleetTokenRate(tokensPerSec: 41.6, source: "llama.cpp", model: nil,
                           measuredAt: Int64((Date().timeIntervalSince1970 - $0) * 1000), ttftSec: nil)
        }
        return MachineMetrics(machineId: "m", hostname: "m", os: "", kind: kind, agentVersion: "1.5.0", ts: 0,
                              cpu: FleetCPU(cores: 8, usagePercent: 12.4, loadAvg1: 0),
                              memory: FleetMemory(totalBytes: 64 * Self.gib, usedBytes: 41 * Self.gib, availableBytes: 0),
                              gpus: gpus, llm: rate.map { FleetLLM(ollama: nil, rate: $0) }, disks: disks, thermal: thermal, aiRuntime: aiRuntime, processes: processes, containers: containers)
    }

    private func card(_ index: Int, load: Double, celsius: Double, vram: Int64) -> FleetGPU {
        FleetGPU(index: index, name: "RTX 3090", driver: "", vramTotalBytes: 24 * Self.gib, vramUsedBytes: vram * Self.gib,
                 utilizationPercent: load, temperatureC: celsius, powerDrawW: 0, powerLimitW: 0, processes: [])
    }

    private func container(_ name: String, restarts: Int = 0) -> FleetContainer {
        FleetContainer(name: name, image: "", state: "running", status: "Up 2 hours", restartCount: restarts)
    }

    /// "CPU 12" for each gauge.
    private func gauges(_ m: MachineMetrics) -> [String] {
        FleetSummary(m).gauges.map { "\($0.label) \(Int($0.percent.rounded()))" }
    }

    func testAGPUBoxIsItsCard() {
        let m = machine(kind: "linux", gpus: [card(0, load: 87, celsius: 71, vram: 12)])
        XCTAssertEqual(gauges(m), ["GPU 87", "VRAM 50"])
        XCTAssertEqual(FleetSummary(m).celsius, 71)
    }

    func testSeveralCardsShowTheOneClosestToItsLimit() {
        let m = machine(kind: "linux", gpus: [card(0, load: 87, celsius: 60, vram: 6), card(1, load: 3, celsius: 82, vram: 18)])
        XCTAssertEqual(gauges(m), ["GPU 87", "VRAM 75"])
        XCTAssertEqual(FleetSummary(m).celsius, 82)
    }

    func testAMacIsItsCPUAndGPU() {
        let m = machine(kind: "mac", gpus: [card(0, load: 30, celsius: 0, vram: 0)],
                        thermal: FleetThermal(pressure: nil, cpuCelsius: 54, cpuMaxCelsius: 61))
        XCTAssertEqual(gauges(m), ["CPU 12", "GPU 30"])
        XCTAssertEqual(FleetSummary(m).celsius, 61)
    }

    func testAServerIsItsCPUAndFullestDisk() {
        let disks = [FleetDisk(mount: "/", totalBytes: 100, freeBytes: 90), FleetDisk(mount: "/data", totalBytes: 100, freeBytes: 38)]
        XCTAssertEqual(gauges(machine(kind: "linux", disks: disks)), ["CPU 12", "DISK 62"])
        XCTAssertEqual(gauges(machine(kind: "linux")), ["CPU 12", "RAM 64"], "no disks reported")
    }

    func testAStaleDecodeRateIsDropped() {
        XCTAssertEqual(FleetSummary(machine(kind: "linux", rateAge: 5)).tokensPerSec, 41.6)
        XCTAssertNil(FleetSummary(machine(kind: "linux", rateAge: 600)).tokensPerSec)
    }

    func testAMissingSensorIsLeftOut() {
        XCTAssertNil(FleetSummary(machine(kind: "linux", gpus: [card(0, load: 5, celsius: 0, vram: 1)])).celsius)
        XCTAssertNil(FleetSummary(machine(kind: "linux")).celsius)
    }

    // MARK: - Dashboard tiles

    private func tiles(_ m: MachineMetrics) -> [MachineTile.Kind] { MachineTile.all(for: m).map(\.kind) }

    func testEachKindOfMachineGetsItsTilesInTheSamePlaces() {
        let disk = [FleetDisk(mount: "/", totalBytes: 100, freeBytes: 38)]
        let box = machine(kind: "linux", gpus: [card(0, load: 87, celsius: 71, vram: 12)], disks: disk, containers: [container("web")])
        XCTAssertEqual(tiles(box), [.cpu, .gpu, .memory, .storage, .containers, .ai])
        XCTAssertEqual(tiles(machine(kind: "linux", disks: disk)), [.cpu, .memory, .storage], "nothing it doesn't report")
    }

    func testAMacsProcessesAreAListBusiestFirst() throws {
        func process(_ name: String, _ cpu: Double) -> FleetProcess { FleetProcess(pid: 1, name: name, cpuPercent: cpu, memoryBytes: 0) }
        let mac = machine(kind: "mac", processes: [process("idle", 1), process("busy", 140), process("some", 12)])
        let tile = try XCTUnwrap(MachineTile.all(for: mac).first { $0.kind == .processes })
        XCTAssertEqual(tile.value, "")
        XCTAssertEqual(tile.lines.map { $0.key + " " + $0.value }, ["busy 140%", "some 12%", "idle 1%"])
        XCTAssertFalse(MachineTile.all(for: machine(kind: "mac")).contains { $0.kind == .processes }, "an agent that sends none")
    }

    func testTheAITileLeadsWithTheRateOnlyWhileItIsFresh() throws {
        let gpu = card(0, load: 87, celsius: 71, vram: 12)
        func ai(_ age: TimeInterval?) throws -> MachineTile {
            try XCTUnwrap(MachineTile.all(for: machine(kind: "linux", gpus: [gpu], rateAge: age)).first { $0.kind == .ai })
        }
        XCTAssertEqual(try ai(5).value + " " + ai(5).unit, "42 tok/s")
        XCTAssertEqual(try ai(600).value, "idle")
        XCTAssertEqual(try ai(600).lines.first?.value, "10 min ago", "the last rate's age stays")
        XCTAssertEqual(try ai(nil).lines.first?.key, "no runtime reported")
    }

    func testARestartedContainerComesFirst() throws {
        let box = machine(kind: "linux", gpus: [card(0, load: 87, celsius: 71, vram: 12)],
                          containers: [container("web"), container("worker", restarts: 3)])
        let tile = try XCTUnwrap(MachineTile.all(for: box).first { $0.kind == .containers })
        XCTAssertEqual([tile.value, tile.unit], ["2", "running"])
        XCTAssertEqual(tile.lines.map(\.key), ["worker", "web"])
        XCTAssertEqual(tile.lines.map(\.level), [.warn, .normal])
    }

    /// A Mac always says what its runtimes are doing, as far as its agent told.
    func testAMacsAITile() throws {
        func ai(_ runtime: FleetAIRuntime?) throws -> MachineTile {
            try XCTUnwrap(MachineTile.all(for: machine(kind: "mac", aiRuntime: runtime)).first { $0.kind == .ai })
        }
        func process(_ kind: AIRuntimeKind, _ gib: Int64) -> FleetRuntimeProcess {
            FleetRuntimeProcess(pid: 1, kind: kind.rawValue, cpuPercent: 0, memoryBytes: gib * Self.gib)
        }
        XCTAssertEqual(try ai(nil).lines.first?.key, "no runtime reported")
        XCTAssertEqual(try ai(FleetAIRuntime(processes: [], api: nil)).lines.first?.key, "no runtime running")
        let idle = try ai(FleetAIRuntime(processes: [process(.ollama, 1), process(.lmStudio, 2), process(.ollama, 3)], api: nil))
        XCTAssertEqual(idle.value, "idle")
        XCTAssertEqual(idle.lines.map { $0.key + " " + $0.value }, ["Ollama 4.0 GB", "LM Studio 2.0 GB"])
        let model = FleetRuntimeModel(name: "gemma", sizeBytes: 7 * Self.gib, sizeVRAMBytes: 0, parameterSize: nil,
                                      quantization: nil, contextLength: nil)
        func answering(_ rate: Double?) -> FleetAIRuntime {
            FleetAIRuntime(processes: [process(.ollama, 8)],
                           api: FleetRuntimeAPI(status: "ok", source: nil, models: [model], tokensPerSec: rate))
        }
        XCTAssertEqual(try ai(answering(nil)).value + " " + ai(answering(nil)).unit, "1 loaded")
        XCTAssertEqual(try ai(answering(38)).value + " " + ai(answering(38)).unit, "38 tok/s")
    }

    /// Each part's temperature is on its own tile, and a part without a sensor says nothing.
    func testTemperaturesAreOnTheTilesOfTheirParts() {
        func sensors(_ category: String, _ celsius: Double...) -> FleetSensorGroup {
            FleetSensorGroup(category: category, sensors: celsius.map { FleetSensor(rawName: "", name: "", celsius: $0) })
        }
        let box = machine(kind: "linux", gpus: [card(0, load: 87, celsius: 71, vram: 12)],
                          thermal: FleetThermal(pressure: nil, cpuCelsius: 42, cpuMaxCelsius: 43,
                                                sensors: [sensors("CPU", 42, 43), sensors("Memory", 37, 41)]))
        let hot = Dictionary(uniqueKeysWithValues: MachineTile.all(for: box).map { ($0.kind, $0.celsius) })
        XCTAssertEqual([hot[.cpu], hot[.gpu], hot[.memory]], [43, 71, 41])
        XCTAssertEqual(FleetSummary(box).celsius, 71, "the hotter of CPU and GPU, never the memory")
        XCTAssertTrue(FleetReadout.cpu(box).hasSuffix(" · 43°C"), FleetReadout.cpu(box))
        XCTAssertTrue(FleetReadout.ram(box).hasSuffix(" GB · 41°C"), FleetReadout.ram(box))
        let old = machine(kind: "linux", gpus: [card(0, load: 87, celsius: 71, vram: 12)])
        XCTAssertEqual(MachineTile.all(for: old).map(\.celsius), [nil, 71, nil, nil], "an agent before 1.7.0")
        XCTAssertFalse(FleetReadout.cpu(old).contains("°C"))
    }
}
