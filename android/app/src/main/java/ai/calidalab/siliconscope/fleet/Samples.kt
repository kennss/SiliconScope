//
//  File:      Samples.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  A machine's wire values read the way the Swift apps read them: what is known, what is not, and what
//             follows from it. Counterpart of MachineMetrics+Samples.swift and the sample types it fills.
//  Notes:     What a machine did not send stays unknown (null, UNKNOWN, a dash), never a zero that looks like a
//             reading.
//             Watts need care: on macOS 27 the energy counters move only every few minutes (#65), so a wattage is
//             live, an average, or not known yet, and only PowerSample can tell which.
//
package ai.calidalab.siliconscope.fleet

/** What the memory is made of, from a machine that says so; otherwise all that is used counts as active. */
class MemorySample(m: FleetMemory) {
    enum class Pressure { NORMAL, WARNING, CRITICAL }

    private val isSplit = m.wiredBytes != null && m.activeBytes != null && m.compressedBytes != null
    val total = maxOf(0, m.totalBytes)
    val wired = if (isSplit) maxOf(0, m.wiredBytes!!) else 0
    val active = maxOf(0, if (isSplit) m.activeBytes!! else m.usedBytes)
    val compressed = if (isSplit) maxOf(0, m.compressedBytes!!) else 0
    val used = wired + active + compressed
    val free = maxOf(0, total - used)
    val pressure = when (m.pressure) {
        "warning" -> Pressure.WARNING
        "critical" -> Pressure.CRITICAL
        else -> Pressure.NORMAL
    }
    val usedPercent get() = share(used) * 100
    /** The part that can't easily be reclaimed, as Activity Monitor counts it. */
    val pressurePercent get() = share(wired + compressed) * 100

    fun share(bytes: Long): Double = if (total > 0) bytes.toDouble() / total else 0.0
}

/** Whether the machine sent how its memory divides; without it only used and total are known. */
val FleetMemory.hasBreakdown: Boolean get() = wiredBytes != null && activeBytes != null && compressedBytes != null
val FleetMemory.sample: MemorySample get() = MemorySample(this)

/** A Mac's watts, with how they were measured: null live, over 0 an average of so many seconds, 0 not known yet. */
class PowerSample(private val power: FleetPower, private val socWatts: Double) {
    val aneWatts get() = power.aneWatts
    val railsKnown = power.windowSeconds.let { it == null || it > 0 }
    private val railsAveraged = (power.windowSeconds ?: 0.0) > LIVE_SECONDS
    private val gpuWindow = power.gpuWindowSeconds ?: power.windowSeconds
    private val gpuKnown = gpuWindow == null || gpuWindow > 0
    private val gpuAveraged = (gpuWindow ?: 0.0) > LIVE_SECONDS

    /** "~" marks an average over a span a reader should be told about. */
    fun text(watts: Double): String =
        if (!railsKnown) "—" else (if (railsAveraged) "~" else "") + fixed(watts, 1) + " W"

    /** Judged on the GPU's own basis, which is often live while every other rail is not. */
    val gpuText: String
        get() = if (!gpuKnown) "—" else (if (gpuAveraged) "~" else "") + fixed(power.gpuWatts, 1) + " W"

    /** The header's one figure and, when it isn't simply the live SoC, what it is. */
    val headerFigure: Pair<String?, String>
        get() = when {
            railsKnown && !railsAveraged -> null to text(socWatts)
            power.systemWatts != null -> "system" to fixed(power.systemWatts, 1) + " W"
            else -> basisNote to text(socWatts)
        }

    private val basisNote: String?
        get() {
            if (!railsKnown) return "power pending"
            val seconds = power.windowSeconds ?: return null
            return if (seconds >= 90) "avg over ${fixed(seconds / 60)} min" else "avg over ${fixed(seconds)} s"
        }

    private companion object {
        /** An M5 updates its counters in batches read over about 10 s, which is still the present. */
        const val LIVE_SECONDS = 15.0
    }
}

val FleetApple.powerSample: PowerSample get() = PowerSample(power, socWatts)

/** False when only a total was read. The lanes are then not measurements, and must not read as "moved nothing". */
val FleetBandwidth.hasRequestorSplit: Boolean
    get() = belowGBs == null && !(totalGBs > 0 && cpuGBs + gpuGBs + mediaGBs + otherGBs + (aneGBs ?: 0.0) == 0.0)

/** "< 128 GB/s" when it was below what the chip's counters resolve. */
val FleetBandwidth.totalText: String get() = belowGBs?.let { "< ${fixed(it)} GB/s" } ?: "${fixed(totalGBs)} GB/s"

fun FleetBandwidth.laneText(gbs: Double, decimals: Int = 0): String =
    if (hasRequestorSplit) "${fixed(gbs, decimals)} GB/s" else "—"

val FleetBandwidth.mediaText: String get() = laneText(mediaGBs, 1)

enum class ThermalPressure(val label: String) {
    NOMINAL("nominal"), FAIR("fair"), SERIOUS("serious"), CRITICAL("critical"), UNKNOWN("unknown");

    companion object {
        fun of(text: String?) = entries.firstOrNull { it.label == text } ?: UNKNOWN
    }
}

enum class SensorCategory(val label: String) {
    CPU("CPU"), GPU("GPU"), MEMORY("Memory"), BATTERY("Battery"), OTHER("Other");

    companion object {
        fun of(text: String) = entries.firstOrNull { it.label == text } ?: OTHER
    }
}

data class SensorGroup(val category: SensorCategory, val sensors: List<FleetSensor>) {
    val average get() = if (sensors.isEmpty()) 0.0 else sensors.sumOf { it.celsius } / sensors.size
    val maximum get() = sensors.maxOfOrNull { it.celsius } ?: 0.0
}

val MachineMetrics.pressure: ThermalPressure get() = ThermalPressure.of(thermal?.pressure)
val MachineMetrics.sensorGroups: List<SensorGroup>
    get() = thermal?.sensors.orEmpty().map { SensorGroup(SensorCategory.of(it.category), it.sensors) }

/** null = not known; empty = the machine says it has none. Agents before the thermal block sent them with the chip. */
val MachineMetrics.fans: List<Double>? get() = thermal?.fanRPMs ?: apple?.fanRPMs

/** "1546 / 1637 rpm". "fanless" is a claim, so with no reading at all it is a dash (#69). */
val MachineMetrics.fansText: String
    get() = fans?.let { all -> if (all.isEmpty()) "fanless" else all.joinToString(" / ") { fixed(it) } + " rpm" } ?: "—"

/** The hottest reading of a part in °C; null where there is no such sensor, which an agent may also say with 0. */
fun MachineMetrics.celsius(part: SensorCategory): Double? {
    val sensors = thermal?.sensors.orEmpty().filter { it.category == part.label }.flatMap { g -> g.sensors.map { it.celsius } }
    val readings = when (part) {
        // The agent's own pick first: which of a Mac's sensors are on the die is for it to say.
        SensorCategory.CPU -> listOfNotNull(thermal?.cpuMaxCelsius, thermal?.cpuCelsius)
        SensorCategory.GPU -> sensors.ifEmpty { gpus.map { it.temperatureC } + listOfNotNull(thermal?.gpuCelsius) }
        else -> sensors
    }
    return readings.ifEmpty { sensors }.maxOrNull()?.takeIf { it > 0 }
}

/** How a Mac's two core levels are named, from what macOS calls them. */
data class CoreLevels(val pCount: Int, val eCount: Int, val pName: String?, val eName: String?) {
    val pLabel get() = pName ?: "P-cores"
    val eLabel get() = eName ?: "E-cores"

    /** "2E+8P" for the familiar pair, "6 Super + 12 Performance" for a chip whose levels have other names. */
    val summary: String
        get() {
            val isClassic = pName == null || eName == null ||
                (pName.startsWith("perf", ignoreCase = true) && eName.startsWith("eff", ignoreCase = true))
            return if (isClassic) "${eCount}E+${pCount}P" else "$pCount $pName + $eCount $eName"
        }
}

/** null on a machine without two core levels (Linux, an Intel Mac). */
val FleetCPU.levels: CoreLevels?
    get() = if (pCores != null && eCores != null && eCores > 0) CoreLevels(pCores, eCores, pLevelName, eLevelName) else null
