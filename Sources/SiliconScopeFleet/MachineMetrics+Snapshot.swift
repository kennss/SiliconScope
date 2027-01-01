//
//  File:      MachineMetrics+Snapshot.swift
//  Created:   2026-07-22
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Reverse mapping: synthesize a local-style SystemSnapshot (+ CPUTopology) from a remote
//             MachineMetrics, so the SAME DashboardView renders a remote Mac exactly like This Mac.
//             Only the hardware fields a Mac agent actually sends are filled; everything the wire
//             schema lacks (processes / network / disk / sensor groups / AI-runtime) stays zero, and
//             those cards are hidden in the dashboard's remote mode.
//  Notes:     Kept in Core so SystemSnapshot/CPUTopology's internal memberwise inits are reachable
//             (no need to make them public). Snapshot usage fractions are 0…1, so wire percents are
//             ÷100. Memory now carries the full VM split (wired/active/compressed + app/cached/swap
//             + kernel pressure level), so the remote Memory card and its verdict match the local
//             one; a pre-1.1 agent that omits the split falls back to used→active so the stacked bar
//             still renders. Only meaningful for kind == "mac" (apple != nil).
//             The sample types are filled by SiliconScopeFleet (MachineMetrics+Samples.swift), which
//             the iPhone app reads too.
//
import Foundation

public extension MachineMetrics {
    /// Build the SystemSnapshot + CPUTopology that drive DashboardView for this remote machine.
    func toDashboardSnapshot() -> (snapshot: SystemSnapshot, topology: CPUTopology) {
        var s = SystemSnapshot()

        s.cpu.eUsage = (cpu.eUsagePercent ?? 0) / 100
        s.cpu.pUsage = (cpu.pUsagePercent ?? cpu.usagePercent) / 100
        s.cpu.eFreqMHz = cpu.eFreqMHz ?? 0
        s.cpu.pFreqMHz = cpu.pFreqMHz ?? 0

        s.memory = memory.sample

        if let g = gpus.first {
            s.gpu.usage = g.utilizationPercent / 100
            s.gpu.freqMHz = g.freqMHz ?? 0
            s.gpu.inUseMemoryBytes = UInt64(max(g.vramUsedBytes, 0))
            s.gpu.allocatedMemoryBytes = UInt64(max(g.vramTotalBytes, 0))
        }

        if let ap = apple {
            s.power = ap.powerSample
            s.bandwidth = ap.bandwidth.sample
            s.ane = ap.aneSample
        }
        s.thermal = thermalSample
        s.temperature = temperatureSample

        if let io {
            s.disk.readBytesPerSec = io.diskReadBytesPerSec ?? 0
            s.disk.writeBytesPerSec = io.diskWriteBytesPerSec ?? 0
            s.network.downloadBytesPerSec = io.netDownBytesPerSec ?? 0
            s.network.uploadBytesPerSec = io.netUpBytesPerSec ?? 0
        }
        // The root volume when the agent names one (a Mac sends exactly that); otherwise the first,
        // which is the largest — the Linux agent sends its volumes largest first.
        if let d = disks?.first(where: { $0.mount == "/" }) ?? disks?.first {
            s.disk.totalBytes = UInt64(max(d.totalBytes, 0))
            s.disk.freeBytes = UInt64(max(d.freeBytes, 0))
        }

        if let rt = aiRuntime {
            s.aiRuntime = rt.sample
            s.runtimeAPI = rt.apiSample
            // The budget is arithmetic over memory and the runtime's footprint — the same function
            // the machine itself would run, applied to the numbers it sent.
            s.memoryBudget = MemoryBudget.estimate(memory: s.memory,
                                                   activeRuntimeRSS: s.aiRuntime.primaryMemoryBytes)
        }
        if let rows = processes {
            s.processes = rows.map {
                ProcessRow(pid: $0.pid, name: $0.name, cpuPercent: $0.cpuPercent,
                           memoryBytes: UInt64(max($0.memoryBytes, 0)))
            }
        }
        if let b = battery {
            s.battery.hasBattery = true
            s.battery.percent = b.percent
            s.battery.isCharging = b.isCharging
            s.battery.isPluggedIn = b.isPluggedIn
        }

        let topo = CPUTopology(
            // ⚠️ No "Apple Silicon" fallback. A remote machine that did not tell us its name is
            // not thereby an Apple Silicon machine — that assumption printed "Apple Silicon" on an
            // Intel Mac mini for as long as the label existed, and kept doing it after the agent
            // stopped sending the fabricated Apple block (#56). An empty name renders as nothing,
            // which is what we actually know. `gpus.first?.name` stays last so a Linux GPU box
            // keeps the heading it has always had.
            chipName: apple?.chip ?? cpu.model ?? gpus.first?.name ?? "",
            eCoreCount: cpu.eCores ?? 0,
            pCoreCount: cpu.pCores ?? cpu.cores,
            // ⚠️ The real DVFS tables, or none. This used to put the CURRENT P clock in the table,
            // which made the "ceiling" whatever the clock read right now — a clock cannot sit below
            // itself, so a remote CPU throttle could never be reported, and the P-ceiling line
            // would have drawn a full bar at any speed. An old agent leaves the table empty, and
            // every consumer already treats an empty table as "ceiling unknown".
            eFreqsMHz: cpu.eFreqsMHz ?? [],
            pFreqsMHz: cpu.pFreqsMHz ?? [],
            gpuFreqsMHz: apple?.gpuFreqsMHz ?? [],
            pLevelName: cpu.pLevelName,
            eLevelName: cpu.eLevelName
        )
        return (s, topo)
    }
}
