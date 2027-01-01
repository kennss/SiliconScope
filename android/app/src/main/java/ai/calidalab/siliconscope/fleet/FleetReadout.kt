//
//  File:      FleetReadout.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  How a machine's readings are worded, as in the Swift apps, so a value the machine could not measure
//             is left out instead of printed as 0. Counterpart of FleetReadout.swift.
//  Notes:     Pure functions. Zeros from a Linux agent pass through: it turns an unsupported nvidia-smi value into
//             0 and the wire has no flag for it. Ages are in ms.
//
package ai.calidalab.siliconscope.fleet

/** One line of a card: what it is, what it reads, and whether it is worth a second look. */
data class FleetReading(val key: String, val value: String, val level: Level = Level.NORMAL) {
    enum class Level { NORMAL, WARN, CRITICAL }
}

object FleetReadout {
    fun percent(v: Double?): String = v?.let { fixed(it) + "%" } ?: "—"

    /** One decimal below 10 W, whole watts above: a GPU at 0.5 W is not at 0. */
    fun watts(w: Double): String = fixed(w, if (w < 9.95) 1 else 0)

    /** Memory, in GB of 1024³. */
    fun gigabytes(bytes: Long): String = fixed(bytes / GIB, 1) + " GB"
    fun wholeGigabytes(bytes: Long): String = "${Math.round(bytes / GIB)} GB"

    /** "120 / 350 W", or the draw alone where the card reports no limit. */
    fun gpuPower(g: FleetGPU): String =
        if (g.powerLimitW > 0) "${watts(g.powerDrawW)} / ${watts(g.powerLimitW)} W" else "${watts(g.powerDrawW)} W"

    fun gpuTemperature(g: FleetGPU): String = "${g.temperatureC.toInt()}°C"

    fun vram(g: FleetGPU): String = gigabytes(g.vramUsedBytes) + " / " + gigabytes(g.vramTotalBytes)

    /** A server's processor: "12% · load 0.48 · 35°C". */
    fun cpu(m: MachineMetrics): String = listOfNotNull(
        percent(m.cpu.usagePercent), "load " + fixed(m.cpu.loadAvg1, 2), temperature(m.celsius(SensorCategory.CPU)),
    ).joinToString(" · ")

    /** A server's memory: "4.9 GB / 62.7 GB · 41°C", the warmest of its modules. */
    fun ram(m: MachineMetrics): String = listOfNotNull(
        gigabytes(m.memory.usedBytes) + " / " + gigabytes(m.memory.totalBytes), temperature(m.celsius(SensorCategory.MEMORY)),
    ).joinToString(" · ")

    private fun temperature(celsius: Double?): String? = celsius?.let { fixed(it) + "°C" }

    /** The card beyond load and VRAM: bandwidth-bound? held back, and by what? Only the lines it reports. */
    fun gpuDetail(g: FleetGPU): List<FleetReading> = buildList {
        g.memUtilPercent?.let { add(FleetReading("Memory bandwidth", fixed(it) + "% busy")) }
        if (g.smClockMHz != null) {
            add(FleetReading("Core clock", clock(g.smClockMHz, g.smClockMaxMHz) + (g.pstate?.let { " · $it" } ?: "")))
        } else if (g.pstate != null) {
            add(FleetReading("P-state", g.pstate))
        }
        g.memClockMHz?.let { add(FleetReading("Memory clock", clock(it, g.memClockMaxMHz))) }
        g.fanPercent?.let { add(FleetReading("Fan", percent(it))) }
        if (g.encoderPercent != null || g.decoderPercent != null) {
            add(FleetReading("NVENC / NVDEC", percent(g.encoderPercent) + " / " + percent(g.decoderPercent)))
        }
        g.throttleReasons?.let {
            add(FleetReading("Clocks held by", if (it.isEmpty()) "nothing" else it.joinToString(", "), throttleLevel(it)))
        }
    }

    private fun clock(now: Double, max: Double?): String =
        if (max != null) "${fixed(now)} / ${fixed(max)} MHz" else fixed(now) + " MHz"

    /** A power cap is the card working at its configured limit. Heat is worth a look; a hardware slowdown is wrong. */
    private fun throttleLevel(reasons: List<String>): FleetReading.Level = when {
        reasons.any { it.startsWith("hardware") || it.startsWith("power brake") } -> FleetReading.Level.CRITICAL
        reasons.any { it.startsWith("thermal") } -> FleetReading.Level.WARN
        else -> FleetReading.Level.NORMAL
    }

    /** Everything about a GPU process but its name: "pid 4121 · kennt · train.py · comfyui". */
    fun processDetail(p: FleetGPUProc): String {
        val kind = when (p.kind) {
            "graphics" -> "graphics"
            "compute+graphics" -> "compute + graphics"
            else -> null   // computing is the usual case
        }
        return listOfNotNull("pid ${p.pid}", kind, p.user, p.script, p.container).joinToString(" · ")
    }

    /** "24 cores · 62 GB RAM · RTX 3090 24 GB", or for a Mac, whose chip is named beside it, "10 cores 2E+8P · 64 GB RAM". */
    fun hardware(m: MachineMetrics): String {
        val cores = "${m.cpu.cores} cores"
        val ram = wholeGigabytes(m.memory.totalBytes) + " RAM"
        if (m.apple != null) return cores + (m.cpu.levels?.let { " " + it.summary } ?: "") + " · " + ram
        return listOfNotNull(cores, ram, inventory(m.gpus)).joinToString(" · ")
    }

    /** "2× NVIDIA GeForce RTX 3090 24 GB" for identical cards, else each in order; null without any. */
    private fun inventory(gpus: List<FleetGPU>): String? {
        val labels = gpus.map { it.name + " " + wholeGigabytes(it.vramTotalBytes) }
        return when {
            labels.isEmpty() -> null
            labels.size > 1 && labels.toSet().size == 1 -> "${labels.size}× ${labels[0]}"
            else -> labels.joinToString(" + ")
        }
    }

    fun comfyUIQueue(c: FleetComfyUI): String =
        if (c.running + c.pending == 0) "idle" else "${c.running} running · ${c.pending} queued"

    /** Coarse on purpose: the point is whether a rate still describes what the machine is doing. */
    fun age(ms: Long): String {
        val seconds = ms / 1000
        return when {
            seconds < 45 -> "just now"
            seconds < 3_600 -> "${seconds / 60} min ago"
            seconds < 86_400 -> "${seconds / 3_600} h ago"
            else -> "${seconds / 86_400} d ago"
        }
    }
}
