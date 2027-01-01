//
//  File:      FleetSummary.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The few readings that answer "is it busy, is it hot" for one machine, for the screen that shows every
//             machine at once: two gauges, a temperature, and the decode rate while it is fresh. Counterpart of
//             FleetSummary.swift, rule for rule.
//  Notes:     The choice depends on the machine: a box with an NVIDIA card is its card, a Mac is its CPU and GPU,
//             anything else its CPU and its fullest disk. The same two every time, never the busier of several: at
//             similar loads that would change what the number means from one answer to the next. With several
//             cards, each gauge is the card closest to its limit.
//             A reading the machine did not send is left out, never shown as zero.
//
package ai.calidalab.siliconscope.fleet

/** [celsius]: the hotter of its CPU and GPU. [tokensPerSec]: dropped once stale, as there is no room for its age. */
data class FleetSummary(val gauges: List<Gauge>, val celsius: Double?, val tokensPerSec: Double?) {
    enum class Kind { CPU, GPU, VRAM, RAM, DISK }

    /** [percent] is 0…100. */
    data class Gauge(val kind: Kind, val percent: Double) {
        val label: String get() = kind.name
    }

    companion object {
        /** How long a finished decode's rate still describes the present. */
        const val FRESH_RATE_MS = 120_000L

        fun of(m: MachineMetrics, now: Long): FleetSummary {
            val cpu = Gauge(Kind.CPU, m.cpu.usagePercent)
            val gpu = m.gpus.maxOfOrNull { it.utilizationPercent }?.let { Gauge(Kind.GPU, it) }
            val fullest = m.disks?.maxOfOrNull { it.usedFraction }
            return FleetSummary(
                gauges = when {
                    m.kind == "mac" -> listOfNotNull(cpu, gpu ?: ram(m))
                    gpu != null -> listOf(gpu, Gauge(Kind.VRAM, m.gpus.maxOf { it.vramFraction } * 100))
                    fullest != null -> listOf(cpu, Gauge(Kind.DISK, fullest * 100))
                    else -> listOfNotNull(cpu, ram(m))
                },
                celsius = listOfNotNull(m.celsius(SensorCategory.CPU), m.celsius(SensorCategory.GPU)).maxOrNull(),
                tokensPerSec = m.freshTokensPerSec(now),
            )
        }

        private fun ram(m: MachineMetrics): Gauge? =
            if (m.memory.totalBytes > 0) Gauge(Kind.RAM, m.memory.usedBytes.toDouble() / m.memory.totalBytes * 100) else null
    }
}

/** The decode rate that still describes the present: the last one seen finishing, else what a Mac's runtime says. */
fun MachineMetrics.freshTokensPerSec(now: Long): Double? {
    llm?.rate?.let { return if (it.ageMs(now) < FleetSummary.FRESH_RATE_MS) it.tokensPerSec else null }
    return aiRuntime?.api?.tokensPerSec?.takeIf { it > 0 }
}
