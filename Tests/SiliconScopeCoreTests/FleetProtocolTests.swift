//
//  File:      FleetProtocolTests.swift
//  Created:   2027-01-02
//  Updated:   2027-01-02
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Holds the published Fleet protocol to the code. docs/fleet-protocol.schema.json has to
//             describe exactly what MachineMetrics encodes, and the tables in docs/fleet-protocol.md
//             have to be the ones the schema gives.
//  Notes:     `full` fills every optional field and `least` none. A new optional field left out of
//             `full` fails testFullPayloadFillsEveryField, so it can't be added to the Swift types
//             without reaching the schema. The Go types are held to the same file by
//             agent/protocol_test.go. To write the tables again after a change to the schema:
//             UPDATE_DOCS=1 xcrun swift test --filter FleetProtocolTests
//
import XCTest
@testable import SiliconScopeFleet

final class FleetProtocolTests: XCTestCase {

    private static let docs = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("docs")
    private static let page = docs.appendingPathComponent("fleet-protocol.md")

    private func schema() throws -> [String: Any] {
        let data = try Data(contentsOf: Self.docs.appendingPathComponent("fleet-protocol.schema.json"))
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    // MARK: - Payloads

    private let full = MachineMetrics(
        machineId: "id", hostname: "h", os: "o", kind: "mac", agentVersion: "1", ts: 1,
        cpu: FleetCPU(cores: 10, usagePercent: 1.5, loadAvg1: 1.5, eUsagePercent: 1.5, pUsagePercent: 1.5,
                      eFreqMHz: 1.5, pFreqMHz: 1.5, eCores: 2, pCores: 8, model: "m",
                      eFreqsMHz: [1.5], pFreqsMHz: [1.5], eLevelName: "E", pLevelName: "P"),
        memory: FleetMemory(totalBytes: 1, usedBytes: 1, availableBytes: 1, wiredBytes: 1, activeBytes: 1,
                            compressedBytes: 1, appMemoryBytes: 1, cachedFilesBytes: 1, swapUsedBytes: 1,
                            swapTotalBytes: 1, pressure: "normal"),
        gpus: [FleetGPU(index: 0, uuid: "u", name: "n", driver: "d", vramTotalBytes: 1, vramUsedBytes: 1,
                        utilizationPercent: 1.5, temperatureC: 1.5, powerDrawW: 1.5, powerLimitW: 1.5,
                        processes: [FleetGPUProc(pid: 1, name: "n", vramBytes: 1, container: "c", script: "s",
                                                 user: "u", kind: "compute", utilizationPercent: 1.5,
                                                 memUtilPercent: 1.5)],
                        freqMHz: 1.5, memUtilPercent: 1.5, smClockMHz: 1.5, smClockMaxMHz: 1.5,
                        memClockMHz: 1.5, memClockMaxMHz: 1.5, pstate: "P0", fanPercent: 1.5,
                        encoderPercent: 1.5, decoderPercent: 1.5, throttleReasons: ["power cap"])],
        llm: FleetLLM(ollama: FleetOllama(running: true, models: [FleetLLMModel(name: "n", sizeBytes: 1)],
                                          loaded: [FleetLLMModel(name: "n", sizeBytes: 1)]),
                      rate: FleetTokenRate(tokensPerSec: 1.5, source: "llama.cpp", model: "m", measuredAt: 1,
                                           ttftSec: 1.5)),
        apple: FleetApple(chip: "c", aneWatts: 1.5, anePeakWatts: 1.5, mediaGBs: 1.5, mediaPeakGBs: 1.5,
                          socWatts: 1.5,
                          power: FleetPower(cpuWatts: 1.5, eCpuWatts: 1.5, pCpuWatts: 1.5, gpuWatts: 1.5,
                                            aneWatts: 1.5, dramWatts: 1.5, windowSeconds: 1.5,
                                            gpuWindowSeconds: 1.5, systemWatts: 1.5),
                          bandwidth: FleetBandwidth(cpuGBs: 1.5, gpuGBs: 1.5, mediaGBs: 1.5, otherGBs: 1.5,
                                                    totalGBs: 1.5, isEstimated: true, totalPeakGBs: 1.5,
                                                    aneGBs: 1.5, belowGBs: 1.5),
                          fanRPMs: [1.5], gpuFreqsMHz: [1.5], gpuClockPeakMHz: 1.5, aneActiveFraction: 0.5),
        disks: [FleetDisk(mount: "/", totalBytes: 1, freeBytes: 1, fsType: "ext4")],
        thermal: FleetThermal(pressure: "nominal", cpuCelsius: 1.5, cpuMaxCelsius: 1.5, gpuCelsius: 1.5,
                              batteryCelsius: 1.5,
                              sensors: [FleetSensorGroup(category: "CPU", sensors: [
                                  FleetSensor(rawName: "r", name: "n", celsius: 1.5)])],
                              fanRPMs: [1.5]),
        io: FleetIO(diskReadBytesPerSec: 1.5, diskWriteBytesPerSec: 1.5, netDownBytesPerSec: 1.5,
                    netUpBytesPerSec: 1.5),
        aiRuntime: FleetAIRuntime(
            processes: [FleetRuntimeProcess(pid: 1, kind: "ollama", cpuPercent: 1.5, memoryBytes: 1)],
            api: FleetRuntimeAPI(status: "ok", source: "ollama",
                                 models: [FleetRuntimeModel(name: "n", sizeBytes: 1, sizeVRAMBytes: 1,
                                                            parameterSize: "p", quantization: "q",
                                                            contextLength: 1)],
                                 tokensPerSec: 1.5)),
        processes: [FleetProcess(pid: 1, name: "n", cpuPercent: 1.5, memoryBytes: 1)],
        battery: FleetBattery(percent: 1.5, isCharging: true, isPluggedIn: true),
        containers: [FleetContainer(name: "n", image: "i", state: "running", status: "Up", restartCount: 1)],
        comfyui: FleetComfyUI(version: "1", port: 1, running: 1, pending: 1),
        tailnetAddress: "100.101.102.103:7799")

    /// Every object the format has, each with its optional fields left out.
    private let least = MachineMetrics(
        machineId: "id", hostname: "h", os: "o", kind: "mac", agentVersion: "1", ts: 1,
        cpu: FleetCPU(cores: 1, usagePercent: 1.5, loadAvg1: 1.5),
        memory: FleetMemory(totalBytes: 1, usedBytes: 1, availableBytes: 1),
        gpus: [FleetGPU(index: 0, name: "n", driver: "d", vramTotalBytes: 1, vramUsedBytes: 1,
                        utilizationPercent: 1.5, temperatureC: 1.5, powerDrawW: 1.5, powerLimitW: 1.5,
                        processes: [FleetGPUProc(pid: 1, name: "n", vramBytes: 1)])],
        llm: FleetLLM(ollama: FleetOllama(running: true, models: [FleetLLMModel(name: "n", sizeBytes: 1)],
                                          loaded: []),
                      rate: FleetTokenRate(tokensPerSec: 1.5, source: "s", model: nil, measuredAt: 1, ttftSec: nil)),
        apple: FleetApple(chip: "c", aneWatts: 1.5, anePeakWatts: 1.5, mediaGBs: 1.5, mediaPeakGBs: 1.5,
                          socWatts: 1.5,
                          power: FleetPower(cpuWatts: 1.5, eCpuWatts: 1.5, pCpuWatts: 1.5, gpuWatts: 1.5,
                                            aneWatts: 1.5, dramWatts: 1.5),
                          bandwidth: FleetBandwidth(cpuGBs: 1.5, gpuGBs: 1.5, mediaGBs: 1.5, otherGBs: 1.5,
                                                    totalGBs: 1.5, isEstimated: false),
                          fanRPMs: []),
        disks: [FleetDisk(mount: "/", totalBytes: 1, freeBytes: 1)],
        thermal: FleetThermal(pressure: nil, sensors: [FleetSensorGroup(category: "CPU", sensors: [
            FleetSensor(rawName: "r", name: "n", celsius: 1.5)])]),
        io: FleetIO(diskReadBytesPerSec: nil, diskWriteBytesPerSec: nil, netDownBytesPerSec: nil, netUpBytesPerSec: nil),
        aiRuntime: FleetAIRuntime(
            processes: [FleetRuntimeProcess(pid: 1, kind: "k", cpuPercent: 1.5, memoryBytes: 1)],
            api: FleetRuntimeAPI(status: "ok", source: nil,
                                 models: [FleetRuntimeModel(name: "n", sizeBytes: 1, sizeVRAMBytes: 1,
                                                            parameterSize: nil, quantization: nil, contextLength: nil)],
                                 tokensPerSec: nil)),
        processes: [FleetProcess(pid: 1, name: "n", cpuPercent: 1.5, memoryBytes: 1)],
        battery: FleetBattery(percent: 1.5, isCharging: true, isPluggedIn: true),
        containers: [FleetContainer(name: "n", image: "i", state: "s", status: "s")],
        comfyui: FleetComfyUI(version: nil, port: 1, running: 1, pending: 1))

    // MARK: - Types and schema agree

    func testFullPayloadFillsEveryField() {
        XCTAssertEqual(Self.nils(in: full, at: "machine"), [], "fill the new field in `full`, then describe it in the schema")
    }

    func testSchemaDescribesEverythingSent() throws {
        XCTAssertEqual(try problems(in: json(full)), [])
    }

    /// Only what is always sent may be `required`, and everything always sent has to be.
    func testRequiredIsWhatIsAlwaysSent() throws {
        let value = try json(least), schema = try schema()
        XCTAssertEqual(try problems(in: value), [])
        // The blocks `least` fills only to get at the objects inside them.
        let blocks: Set = ["machine.llm", "machine.apple", "machine.disks", "machine.thermal", "machine.io",
                           "machine.aiRuntime", "machine.processes", "machine.battery", "machine.containers",
                           "machine.comfyui", "machine.llm.ollama", "machine.llm.rate", "machine.aiRuntime.api"]
        var optionalButSent: [String] = []
        walk(value, schema, schema, "machine") { path, key, required in
            let name = "\(path).\(key)"
            if !required, !blocks.contains(name) { optionalButSent.append(name) }
        }
        XCTAssertEqual(optionalButSent, [])
    }

    // MARK: - The page

    func testExamplesFitTheSchema() throws {
        let text = try String(contentsOf: Self.page, encoding: .utf8)
        let blocks = text.components(separatedBy: "```json\n").dropFirst().compactMap { $0.components(separatedBy: "\n```").first }
        XCTAssertFalse(blocks.isEmpty)
        for block in blocks {
            XCTAssertEqual(try problems(in: JSONSerialization.jsonObject(with: Data(block.utf8))), [])
            XCTAssertNoThrow(try JSONDecoder().decode(MachineMetrics.self, from: Data(block.utf8)))
        }
    }

    func testTablesAreTheSchemas() throws {
        let text = try String(contentsOf: Self.page, encoding: .utf8)
        let begin = try XCTUnwrap(text.range(of: #"<!-- fields:begin[^\n]*-->\n"#, options: .regularExpression))
        let end = try XCTUnwrap(text.range(of: "<!-- fields:end -->"))
        let tables = try Self.tables(schema())
        if ProcessInfo.processInfo.environment["UPDATE_DOCS"] != nil {
            try text.replacingCharacters(in: begin.upperBound..<end.lowerBound, with: tables)
                .write(to: Self.page, atomically: true, encoding: .utf8)
        } else {
            XCTAssertEqual(String(text[begin.upperBound..<end.lowerBound]), tables,
                           "run: UPDATE_DOCS=1 xcrun swift test --filter FleetProtocolTests")
        }
    }

    // MARK: - Helpers

    private func json(_ m: MachineMetrics) throws -> Any {
        try JSONSerialization.jsonObject(with: JSONEncoder().encode(m))
    }

    /// Paths of the optionals that hold nothing.
    private static func nils(in value: Any, at path: String) -> [String] {
        let mirror = Mirror(reflecting: value)
        if mirror.displayStyle == .optional {
            guard let some = mirror.children.first else { return [path] }
            return nils(in: some.value, at: path)
        }
        return mirror.children.flatMap { nils(in: $0.value, at: $0.label.map { "\(path).\($0)" } ?? path) }
    }

    /// The schema a `$ref` points to, or the schema itself.
    private static func resolve(_ s: [String: Any], _ root: [String: Any]) -> [String: Any] {
        guard let ref = s["$ref"] as? String, let name = ref.split(separator: "/").last,
              let found = (root["$defs"] as? [String: Any])?[String(name)] as? [String: Any] else { return s }
        return found
    }

    /// Calls `visit` for every key of every object, with whether the schema requires it there.
    private func walk(_ value: Any, _ s: [String: Any], _ root: [String: Any], _ path: String,
                      _ visit: (String, String, Bool) -> Void) {
        let s = Self.resolve(s, root)
        if let list = value as? [Any], let items = s["items"] as? [String: Any] {
            for v in list { walk(v, items, root, path, visit) }
        } else if let object = value as? [String: Any], let properties = s["properties"] as? [String: Any] {
            let required = Set(s["required"] as? [String] ?? [])
            for (key, v) in object.sorted(by: { $0.key < $1.key }) {
                visit(path, key, required.contains(key))
                if let p = properties[key] as? [String: Any] { walk(v, p, root, "\(path).\(key)", visit) }
            }
        }
    }

    /// What keeps `value` from fitting the schema. Stricter than JSON Schema in one way: a field the
    /// schema doesn't know is a problem here, because our own agents' fields must all be in it.
    private func problems(in value: Any) throws -> [String] {
        let root = try schema()
        func check(_ v: Any, _ s: [String: Any], _ path: String) -> [String] {
            let s = Self.resolve(s, root)
            switch s["type"] as? String {
            case "object":
                guard let o = v as? [String: Any], let p = s["properties"] as? [String: Any] else { return ["\(path): not an object"] }
                let missing = (s["required"] as? [String] ?? []).filter { o[$0] == nil }.map { "\(path).\($0): missing" }
                return missing + o.sorted { $0.key < $1.key }.flatMap { key, v -> [String] in
                    guard let q = p[key] as? [String: Any] else { return ["\(path).\(key): not in the schema"] }
                    return check(v, q, "\(path).\(key)")
                }
            case "array":
                guard let a = v as? [Any], let items = s["items"] as? [String: Any] else { return ["\(path): not a list"] }
                return a.flatMap { check($0, items, path) }
            case "string":  return v is String ? [] : ["\(path): not a string"]
            case "boolean": return Self.isBool(v) ? [] : ["\(path): not a boolean"]
            case "number":  return v is NSNumber && !Self.isBool(v) ? [] : ["\(path): not a number"]
            case "integer":
                guard let n = v as? NSNumber, !Self.isBool(v), n.doubleValue == n.doubleValue.rounded() else { return ["\(path): not an integer"] }
                return []
            default: return ["\(path): no type in the schema"]
            }
        }
        return check(value, root, "machine")
    }

    private static func isBool(_ v: Any) -> Bool {
        (v as? NSNumber).map { CFGetTypeID($0) == CFBooleanGetTypeID() } ?? false
    }

    /// The page's tables: the answer itself, then each object in the order it is first mentioned.
    private static func tables(_ root: [String: Any]) throws -> String {
        let text = try String(contentsOf: docs.appendingPathComponent("fleet-protocol.schema.json"), encoding: .utf8)
        // JSONSerialization forgets the order of keys; the schema's own text has it.
        func ordered(_ properties: [String: Any], after: String) -> [String] {
            let start = text.range(of: after)?.upperBound ?? text.startIndex
            return properties.keys.sorted {
                let a = text.range(of: "\"\($0)\": {", range: start..<text.endIndex)?.lowerBound ?? text.endIndex
                let b = text.range(of: "\"\($1)\": {", range: start..<text.endIndex)?.lowerBound ?? text.endIndex
                return a < b
            }
        }
        func type(_ p: [String: Any], optional: Bool) -> String {
            var p = p, suffix = ""
            if p["type"] as? String == "array", let items = p["items"] as? [String: Any] { p = items; suffix = "[]" }
            let name = (p["$ref"] as? String).flatMap { $0.split(separator: "/").last.map(String.init) }
            return (name.map { "[\($0)](#\($0.lowercased()))" } ?? p["type"] as? String ?? "") + suffix + (optional ? "?" : "")
        }
        func section(_ title: String, _ s: [String: Any], after: String) -> String {
            let properties = s["properties"] as? [String: Any] ?? [:], required = Set(s["required"] as? [String] ?? [])
            var out = "\n### \(title)\n\n"
            if let d = s["description"] as? String { out += d + "\n\n" }
            out += "| Field | Type | Sent by | Meaning |\n|---|---|---|---|\n"
            for key in ordered(properties, after: after) {
                let p = properties[key] as? [String: Any] ?? [:]
                out += "| `\(key)` | \(type(p, optional: !required.contains(key))) | \(p["x-sentBy"] as? String ?? "") | \(p["description"] as? String ?? "") |\n"
            }
            return out
        }
        let defs = root["$defs"] as? [String: Any] ?? [:]
        var out = section("The answer", root, after: "\"properties\": {")
        for name in ordered(defs, after: "\"$defs\": {") {
            guard let s = defs[name] as? [String: Any] else { continue }
            out += section(name, s, after: "\n    \"\(name)\": {")
        }
        return out + "\n"
    }
}
