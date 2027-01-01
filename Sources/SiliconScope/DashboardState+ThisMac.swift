//
//  File:      DashboardState+ThisMac.swift
//  Created:   2026-06-25
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Builds the dashboard's values from this Mac: from the live monitor, or from a frame of a recording. The type
//             itself is in SiliconScopeFleet, shared with the iPad app, which shows remote machines only.
//  Notes:     Both run through the same MetricsEngine verdicts, so a replay shows what was on screen when it was recorded.
//
import SiliconScopeCore

extension DashboardState {
    /// Live: read the monitor's current snapshot + derived state.
    @MainActor init(live m: SiliconScopeMonitor) {
        self.init(snapshot: m.snapshot, topology: m.topology, history: m.history, bottleneck: m.bottleneck,
                  bandwidthCeilingGBs: m.bandwidthCeilingGBs, bandwidthPeakGBs: m.bandwidthPeakGBs,
                  mediaPeakGBs: m.mediaPeakGBs, anePeakWatts: m.anePeakWatts,
                  gpuClockDropFraction: m.gpuClockDropFraction, gpuThrottling: m.gpuThrottling,
                  cpuClockDropFraction: m.cpuClockDropFraction, cpuThrottling: m.cpuThrottling,
                  memoryRisk: m.memoryRisk, activity: m.activity, isBenchmarking: m.isBenchmarking,
                  benchmark: m.benchmarkForCurrentModel, benchmarkError: m.benchmarkError)
    }

    /// Replay: reconstruct the dashboard as it stood at frame `index` of a recording, using the
    /// precomputed peaks/rates + a rebuilt history window, run through the SAME verdict functions.
    init(replay rec: LoadedRecording, at index: Int) {
        let i = min(max(index, 0), max(0, rec.count - 1))
        let s = rec.frames.isEmpty ? SystemSnapshot() : rec.frames[i].snapshot
        let d = rec.derived.isEmpty ? DerivedScalars() : rec.derived[i]
        let h = rec.historyWindow(upTo: i)
        let topology = rec.meta.topology
        let throttling = MetricsEngine.gpuThrottling(latest: s, gpuClockPeakMHz: d.gpuClockPeakMHz)
        // Replayed frames are a real time series, so the latch is run over them — the same window
        // the live engine would have seen, which keeps replay honest against live.
        var latched = EngineActivity()
        for frame in rec.frames[max(0, i - 8)...i] { latched.update(frame.snapshot) }
        self.init(
            snapshot: s, topology: topology, history: h,
            bottleneck: MetricsEngine.bottleneck(latest: s, history: h, bandwidthPeakGBs: d.bandwidthPeakGBs, throttling: throttling),
            bandwidthCeilingGBs: MetricsEngine.bandwidthCeiling(topology: topology, bandwidthPeakGBs: d.bandwidthPeakGBs),
            bandwidthPeakGBs: d.bandwidthPeakGBs, mediaPeakGBs: d.mediaPeakGBs, anePeakWatts: d.anePeakWatts,
            gpuClockDropFraction: MetricsEngine.gpuClockDropFraction(latest: s, gpuClockPeakMHz: d.gpuClockPeakMHz),
            gpuThrottling: throttling,
            cpuClockDropFraction: MetricsEngine.cpuClockDropFraction(latest: s, topology: topology),
            cpuThrottling: MetricsEngine.cpuThrottling(latest: s, topology: topology),
            // "Sustained" is a judgement over the frames before this one, made by the same engine at
            // load time, so replay shows the verdict the live dashboard showed.
            memoryRisk: MetricsEngine.memoryRisk(latest: s, swapOutSustained: d.memorySwapOutSustained,
                                                 compressionRate: d.memoryCompressionRate),
            activity: latched)
    }
}
