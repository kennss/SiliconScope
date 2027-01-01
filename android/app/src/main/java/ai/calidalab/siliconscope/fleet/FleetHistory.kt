//
//  File:      FleetHistory.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  A machine's readings over the last minutes, for the charts. Counterpart of FleetSample in
//             FleetEntry.swift and SeriesGaps.swift.
//  Notes:     NaN is a gap: a moment that was not measured, which a chart leaves empty. A measured zero is not a
//             gap.
//             Traces are 0…1 unless they say otherwise. At most LIMIT samples are kept: 6 minutes at one every 3 s.
//
package ai.calidalab.siliconscope.fleet

class FleetSample private constructor(
    val cpu: Double,
    val memory: Double,
    val gpus: Map<String, GPUPoint>,      // FleetGPU.historyKey -> that card's reading
    val ane: Double,
    val bandwidth: Double,
    val mac: MacPoint?,
    val sensorMax: Map<SensorCategory, Double>,   // °C, the hottest sensor of each group
) {
    class GPUPoint(val load: Double, val vram: Double)

    /** What only a Mac reports. Rates are bytes per second. */
    class MacPoint(m: MachineMetrics) {
        val eUsage = (m.cpu.eUsagePercent ?: Double.NaN) / 100
        val pUsage = (m.cpu.pUsagePercent ?: Double.NaN) / 100
        val media = m.apple?.takeIf { it.bandwidth.hasRequestorSplit }
            ?.let { (it.bandwidth.mediaGBs / maxOf(it.mediaPeakGBs, 0.5)).coerceAtMost(1.0) } ?: Double.NaN
        val down = m.io?.netDownBytesPerSec ?: Double.NaN
        val up = m.io?.netUpBytesPerSec ?: Double.NaN
        val read = m.io?.diskReadBytesPerSec ?: Double.NaN
        val write = m.io?.diskWriteBytesPerSec ?: Double.NaN
    }

    val isGap: Boolean get() = cpu.isNaN()

    companion object {
        const val LIMIT = 150
        val GAP = FleetSample(Double.NaN, Double.NaN, emptyMap(), Double.NaN, Double.NaN, null, emptyMap())

        fun of(m: MachineMetrics) = FleetSample(
            cpu = m.cpu.usagePercent / 100,
            memory = if (m.memory.totalBytes > 0) m.memory.usedBytes.toDouble() / m.memory.totalBytes else Double.NaN,
            gpus = m.gpus.associate { it.historyKey to GPUPoint(it.utilizationPercent / 100, it.vramFraction) },
            ane = m.apple?.let(::ane) ?: 0.0,
            bandwidth = m.apple?.bandwidth?.let {
                val peak = it.totalPeakGBs ?: it.totalGBs
                if (peak > 0) minOf(1.0, it.totalGBs / peak) else 0.0
            } ?: 0.0,
            mac = if (m.kind == "mac") MacPoint(m) else null,
            sensorMax = m.sensorGroups.groupBy { it.category }.mapValues { (_, groups) -> groups.maxOf { it.maximum } },
        )

        /** Measured residency where there is one, else its power against its peak; unknown power is a gap, not idle. */
        private fun ane(a: FleetApple): Double = a.aneActiveFraction ?: when {
            !a.powerSample.railsKnown -> Double.NaN
            a.anePeakWatts > 0 -> minOf(1.0, a.aneWatts / a.anePeakWatts)
            else -> 0.0
        }
    }
}

typealias FleetHistory = List<FleetSample>

/** One GPU's load. A moment without that card is a gap, not an idle card. */
fun FleetHistory.gpuLoad(g: FleetGPU): List<Double> = map { it.gpus[g.historyKey]?.load ?: Double.NaN }
fun FleetHistory.vram(g: FleetGPU): List<Double> = map { it.gpus[g.historyKey]?.vram ?: Double.NaN }
fun FleetHistory.mac(reading: (FleetSample.MacPoint) -> Double): List<Double> = map { it.mac?.let(reading) ?: Double.NaN }
fun FleetHistory.sensorMax(c: SensorCategory): List<Double> = map { it.sensorMax[c] ?: Double.NaN }

/** A gauge's trace, or null for a reading the history does not keep: a disk fills over days. */
fun FleetHistory.trace(gauge: FleetSummary.Kind): List<Double>? = when (gauge) {
    FleetSummary.Kind.CPU -> map { it.cpu }
    FleetSummary.Kind.RAM -> map { it.memory }
    FleetSummary.Kind.GPU -> map { s -> s.gpus.values.maxOfOrNull { it.load } ?: Double.NaN }
    FleetSummary.Kind.VRAM -> map { s -> s.gpus.values.maxOfOrNull { it.vram } ?: Double.NaN }
    FleetSummary.Kind.DISK -> null
}

/** The highest reading, leaving gaps out: NaN would otherwise win or vanish at random. */
fun List<Double>.peak(): Double = filter { it.isFinite() }.maxOrNull() ?: 0.0
