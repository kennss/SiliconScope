//
//  File:      DashboardState.swift
//  Created:   2026-06-25
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The exact set of values DashboardView renders, whichever machine they describe: this Mac live, a recording of
//             it, or another machine of the fleet. One value struct rather than a protocol, so that all three being the
//             same shape is a compile-time fact.
//  Notes:     The Mac app adds the live and the replay initialiser (DashboardState+ThisMac.swift); the remote one is here, as the
//             iPad shows remote machines only. The benchmark fields are live-only: nil/false anywhere else. Built fresh inside
//             a view body, so a change of what it was built from re-renders.
//
import Foundation

public struct DashboardState {
    public let snapshot: SystemSnapshot
    public let topology: CPUTopology?
    public let history: MetricsEngine.History
    public let bottleneck: Bottleneck
    public let bandwidthCeilingGBs: Double
    public let bandwidthPeakGBs: Double
    public let mediaPeakGBs: Double
    public let anePeakWatts: Double
    public let gpuClockDropFraction: Double
    public let gpuThrottling: Bool
    public let cpuClockDropFraction: Double
    public let cpuThrottling: Bool
    public let memoryRisk: MemoryBudget.Risk
    /// Latched per-engine activity, so the AI Workload rows do not flip every tick.
    public let activity: EngineActivity
    // Live-only display (nil/false anywhere else).
    public let isBenchmarking: Bool
    public let benchmark: BenchmarkRecord?
    public let benchmarkError: String?

    /// A remote runtime's measured decode rate, when the agent reports one. Local mode has its own
    /// live path (RuntimeAPISample / the benchmark button), so this is the remote-only carrier.
    public private(set) var remoteTokenRate: FleetTokenRate?
    /// Whether a remote agent reported disk + network throughput. Gates the remote Network & Disk
    /// card: without it the card would be a column of zeros describing a machine as idle.
    public private(set) var remoteHasIO = false
    /// The agent sent every block the full dashboard needs (throughput, runtimes, processes), so a
    /// remote page can use This Mac's layout, read-only. An older agent keeps the reduced layout —
    /// cards it never filled must not appear as empty readings.
    public private(set) var remoteReportsEverything = false

    public init(snapshot: SystemSnapshot, topology: CPUTopology?, history: MetricsEngine.History,
                bottleneck: Bottleneck, bandwidthCeilingGBs: Double, bandwidthPeakGBs: Double,
                mediaPeakGBs: Double, anePeakWatts: Double, gpuClockDropFraction: Double,
                gpuThrottling: Bool, cpuClockDropFraction: Double, cpuThrottling: Bool,
                memoryRisk: MemoryBudget.Risk, activity: EngineActivity, isBenchmarking: Bool = false,
                benchmark: BenchmarkRecord? = nil, benchmarkError: String? = nil) {
        self.snapshot = snapshot
        self.topology = topology
        self.history = history
        self.bottleneck = bottleneck
        self.bandwidthCeilingGBs = bandwidthCeilingGBs
        self.bandwidthPeakGBs = bandwidthPeakGBs
        self.mediaPeakGBs = mediaPeakGBs
        self.anePeakWatts = anePeakWatts
        self.gpuClockDropFraction = gpuClockDropFraction
        self.gpuThrottling = gpuThrottling
        self.cpuClockDropFraction = cpuClockDropFraction
        self.cpuThrottling = cpuThrottling
        self.memoryRisk = memoryRisk
        self.activity = activity
        self.isBenchmarking = isBenchmarking
        self.benchmark = benchmark
        self.benchmarkError = benchmarkError
    }

    /// Remote: reconstruct the dashboard from a remote Mac's wire metrics, run through the SAME
    /// verdict functions as replay. Powers the remote-mode DashboardView so a remote Mac looks like
    /// This Mac. `samples` is what this app has seen of the machine since it began asking: nothing
    /// of the past comes over the wire, so the charts fill from the moment it is watched.
    public init(remote m: MachineMetrics, samples: [FleetSample]) {
        remoteTokenRate = m.llm?.rate
        remoteHasIO = m.io != nil
        remoteReportsEverything = m.io != nil && m.aiRuntime != nil && m.processes != nil
        let (s, topo) = m.toDashboardSnapshot()
        snapshot = s
        topology = topo
        history = MetricsEngine.History(samples, of: m)
        anePeakWatts = m.apple?.anePeakWatts ?? 0
        mediaPeakGBs = m.apple?.mediaPeakGBs ?? 0
        // Prefer the agent's decaying observed peak; fall back to the current total on version skew.
        bandwidthPeakGBs = m.apple?.bandwidth.totalPeakGBs ?? m.apple?.bandwidth.totalGBs ?? 0
        // The same verdict functions the local and replay paths use, fed the agent's own
        // references: its observed GPU-clock peak and the chip's real DVFS ceiling. Computed HERE
        // rather than sent as booleans so that a fix to the verdict reaches every remote machine
        // with the viewer's next update — agents in the field do not update themselves. An agent
        // that predates these fields sends no peak and no table, and both verdicts stay false,
        // exactly as before.
        let gpuPeak = m.apple?.gpuClockPeakMHz ?? 0
        let throttling = MetricsEngine.gpuThrottling(latest: s, gpuClockPeakMHz: gpuPeak)
        gpuThrottling = throttling
        gpuClockDropFraction = MetricsEngine.gpuClockDropFraction(latest: s, gpuClockPeakMHz: gpuPeak)
        cpuThrottling = MetricsEngine.cpuThrottling(latest: s, topology: topo)
        cpuClockDropFraction = MetricsEngine.cpuClockDropFraction(latest: s, topology: topo)
        bandwidthCeilingGBs = MetricsEngine.bandwidthCeiling(topology: topo, bandwidthPeakGBs: bandwidthPeakGBs)
        bottleneck = MetricsEngine.bottleneck(latest: s, history: history, bandwidthPeakGBs: bandwidthPeakGBs, throttling: throttling)
        memoryRisk = MetricsEngine.memoryRisk(latest: s, swapOutSustained: false, compressionRate: 0)
        // The samples keep what the charts draw, not the whole snapshot the latches judge, so the
        // activity is the current sample's.
        activity = EngineActivity(instant: s)
        isBenchmarking = false
        benchmark = nil
        benchmarkError = nil
    }
}

public extension MetricsEngine.History {
    /// A remote Mac's history, from the samples the poller keeps of it. What a sample does not have is a
    /// gap, in step with the rest; `soc` and `dieTemp` no dashboard chart draws, and they stay empty.
    init(_ samples: [FleetSample], of m: MachineMetrics) {
        self.init()
        let totalGB = m.memory.sample.totalGB
        eCPU = samples.mac(\.eUsage)
        // A chip with one core level reports no levels, only its whole load.
        pCPU = samples.map { $0.mac.flatMap { $0.pUsage.isFinite ? $0.pUsage : nil } ?? $0.cpu / 100 }
        if let g = m.gpus.first {
            gpu = samples.gpuUtil(g)
            gpuMem = samples.vramFrac(g)
        }
        ane = samples.mac(\.aneWatts)
        aneActive = samples.map(\.aneFrac)
        media = samples.mac(\.mediaGBs)
        bandwidth = samples.mac(\.bandwidthGBs)
        memFraction = samples.map(\.memFrac)
        memory = memFraction.map { $0 * totalGB }
        for category in Set(samples.flatMap(\.sensorMax.keys)) { sensorGroups[category] = samples.sensorMax(category) }
        netDown = samples.mac(\.downBytesPerSec)
        netUp = samples.mac(\.upBytesPerSec)
        diskRead = samples.mac(\.readBytesPerSec)
        diskWrite = samples.mac(\.writeBytesPerSec)
    }
}
