//
//  File:      MachineMetrics+Samples.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  A remote machine's wire values as the sample types a local reading uses. The one place the wire becomes
//             those types, so the Mac app's remote page and the iPhone app can't read the same payload two ways.
//  Notes:     What the machine did not send stays unknown (nil, `.unknown`, `fansMeasured == false`), never a zero that
//             looks like a reading. Power is FleetApple.powerSample (MachineMetrics.swift).
//
import Foundation

private func unsigned(_ bytes: Int64) -> UInt64 { UInt64(max(bytes, 0)) }

public extension FleetMemory {
    /// Whether the machine sent how its memory divides; without it only used and total are known.
    var hasBreakdown: Bool { wiredBytes != nil && activeBytes != nil && compressedBytes != nil }

    var sample: MemorySample {
        var s = MemorySample()
        s.totalBytes = unsigned(totalBytes)
        if let wired = wiredBytes, let active = activeBytes, let compressed = compressedBytes {
            // Real VM split from the agent: used / free / pressure% and every bar fraction derive
            // from these three, so the remote Memory card reads exactly like the local one.
            s.wiredBytes = unsigned(wired)
            s.activeBytes = unsigned(active)
            s.compressedBytes = unsigned(compressed)
        } else {
            s.activeBytes = unsigned(usedBytes)   // pre-1.1 agent: used→active so the bar isn't blank
        }
        if let v = appMemoryBytes   { s.appMemoryBytes = unsigned(v) }
        if let v = cachedFilesBytes { s.cachedFilesBytes = unsigned(v) }
        if let v = swapUsedBytes    { s.swapUsedBytes = unsigned(v) }
        if let v = swapTotalBytes   { s.swapTotalBytes = unsigned(v) }
        if let p = pressure, let level = MemorySample.Pressure(rawValue: p) {
            s.pressure = level   // authoritative kernel level → accurate remote memory verdict
        }
        return s
    }
}

public extension FleetBandwidth {
    var sample: BandwidthSample {
        var s = BandwidthSample()
        s.cpuGBs = cpuGBs
        s.gpuGBs = gpuGBs
        s.mediaGBs = mediaGBs
        s.otherGBs = otherGBs
        // The wire carries the total beside the lanes either way. It is the whole reading only where
        // the lanes are all empty under it (a chip that reads just a total); taken as such wherever
        // it was sent, it hid the lanes every other Mac had measured.
        if belowGBs == nil, totalGBs > 0, cpuGBs + gpuGBs + mediaGBs + otherGBs + (aneGBs ?? 0) == 0 {
            s.measuredTotalGBs = totalGBs
        }
        s.belowGBs = belowGBs
        s.isEstimated = isEstimated
        s.aneGBs = aneGBs
        return s
    }
}

public extension FleetApple {
    /// Measured ANE residency; nil where the machine has none.
    var aneSample: ANESample? { aneActiveFraction.map { ANESample(activeFraction: $0, clusters: [$0]) } }
}

public extension MachineMetrics {
    var thermalSample: ThermalSample {
        var s = ThermalSample()
        if let apple { s.fanRPMs = apple.fanRPMs }
        // Fans: the common field when the agent sends it; else the Apple block (agents before it,
        // which only ever reported Apple Silicon fans); else nothing is known — which must read as
        // unknown, not fanless. An Intel agent never sends the Apple block, so before this every
        // Intel Mac read "fanless", two fans or not (#69).
        if let fans = thermal?.fanRPMs {
            s.fanRPMs = fans
            s.fansMeasured = true
        } else if apple == nil {
            s.fanRPMs = []
            s.fansMeasured = false
        }
        // ⚠️ An agent that predates the thermal block told us nothing about pressure, and
        // ThermalSample's default is `.nominal` — which the Sensors card printed, in its calm
        // colour, for every remote Mac. "Unknown" is what we actually know. Unknown levels map to it
        // too, rather than failing — see FleetThermal.pressure.
        s.pressure = thermal?.pressure.flatMap(ThermalSample.Pressure.init(rawValue:)) ?? .unknown
        return s
    }

    var temperatureSample: TemperatureSample {
        var s = TemperatureSample()
        s.gpuCelsius = gpus.first?.temperatureC ?? 0
        guard let t = thermal else { return s }
        if let c = t.cpuCelsius     { s.cpuCelsius = c }
        if let c = t.cpuMaxCelsius  { s.cpuMaxCelsius = c }
        if let c = t.gpuCelsius     { s.gpuCelsius = c }
        if let c = t.batteryCelsius { s.batteryCelsius = c }
        s.groups = t.sensors.map { g in
            SensorGroup(category: SensorCategory(rawValue: g.category) ?? .other,
                        sensors: g.sensors.map { TempSensor(rawName: $0.rawName, name: $0.name, celsius: $0.celsius) })
        }
        return s
    }
}

public extension FleetAIRuntime {
    var sample: AIRuntimeSample {
        var s = AIRuntimeSample()
        s.processes = processes.map {
            let kind = AIRuntimeKind(rawValue: $0.kind) ?? .other
            return AIRuntimeProcess(pid: $0.pid, kind: kind, displayName: kind.displayName,
                                    cpuPercent: $0.cpuPercent, memoryBytes: unsigned($0.memoryBytes),
                                    embeddedPort: nil)
        }
        return s
    }

    /// The runtime API's answer. An agent that didn't ask reads as `.disabled`.
    var apiSample: RuntimeAPISample {
        var s = RuntimeAPISample()
        guard let api else { return s }
        s.status = RuntimeAPISample.Status(rawValue: api.status) ?? .unreachable
        s.source = api.source.flatMap(RuntimeAPISample.Source.init(rawValue:))
        s.loadedModels = api.models.map {
            RuntimeModelInfo(name: $0.name, sizeBytes: unsigned($0.sizeBytes),
                             sizeVRAMBytes: unsigned($0.sizeVRAMBytes),
                             parameterSize: $0.parameterSize, quantization: $0.quantization,
                             contextLength: $0.contextLength)
        }
        s.tokensPerSec = api.tokensPerSec
        return s
    }
}
