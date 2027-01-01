//
//  File:      DataChannel+Demand.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What a menu-bar channel needs measured. The groups themselves are in MetricDemand.swift, shared with the
//             iPhone and iPad app, which has no menu bar.
//  Notes:     Part of the demand invariant described there: a group missing here would show a stale value as if it were
//             current.
//
import SiliconScopeFleet

public extension DataChannel {
    /// The group a menu-bar channel reads from. Channels with no series of their own
    /// (`hasHistory == false`) still need their group sampled — they render a live value.
    var metricGroup: MetricGroup {
        switch self {
        case .socPower:                                  return .power
        // An ANE item reads its watts AND its measured activity — the only live ANE evidence on
        // macOS 27, where the watts can be half an hour old (#65).
        case .anePower:                                  return [.power, .ane]
        case .cpuEfficiency, .cpuPerformance:            return .cpu
        case .gpuUtilisation, .gpuMemory:                return .gpu
        case .mediaThroughput:                           return .bandwidth
        case .memoryUsed, .memoryFree, .memoryPressure:  return .memory
        case .networkDown, .networkUp:                   return .network
        case .diskUsed, .diskFree, .diskRead, .diskWrite: return .disk
        case .sensorPrimaryTemp, .sensorSecondaryTemp:   return .temperature
        case .batteryPercent:                            return .battery
        }
    }
}
