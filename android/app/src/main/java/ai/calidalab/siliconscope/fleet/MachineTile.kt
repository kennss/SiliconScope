//
//  File:      MachineTile.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  One machine's dashboard as tiles: which ones it gets, in what order, the one number each leads with,
//             and the lines of the tiles that are text. Counterpart of MachineTile.swift, rule for rule.
//  Notes:     The places are the same for every kind of machine, so a tile is found by where it is: CPU, GPU,
//             memory, storage, what is running (a Mac's processes, a server's containers), and AI runtime last. A
//             subject the machine does not report gets no tile. The charts are the view's.
//
package ai.calidalab.siliconscope.fleet

/** [value] is empty for a tile that is only its lines. [celsius]: how hot the part is, where it has a sensor. */
data class MachineTile(
    val kind: Kind,
    val title: String,
    val value: String,
    val unit: String,
    val celsius: Double? = null,
    val lines: List<FleetReading> = emptyList(),
) {
    enum class Kind { CPU, GPU, MEMORY, STORAGE, PROCESSES, CONTAINERS, AI }

    companion object {
        fun all(m: MachineMetrics, now: Long): List<MachineTile> = listOfNotNull(
            percent(Kind.CPU, "CPU", m.cpu.usagePercent, m.celsius(SensorCategory.CPU)),
            gpu(m),
            if (m.memory.totalBytes > 0) {
                percent(Kind.MEMORY, "Memory", m.memory.sample.usedPercent, m.celsius(SensorCategory.MEMORY))
            } else null,
            // The fullest disk. A Mac's tile also has its network, and says so.
            m.disks?.maxOfOrNull { it.usedFraction }
                ?.let { percent(Kind.STORAGE, if (m.io == null) "Storage" else "SSD / Network", it * 100) },
            if (m.kind == "mac") processes(m) else containers(m),
            ai(m, now),
        )

        private fun percent(kind: Kind, title: String, value: Double, celsius: Double? = null) =
            MachineTile(kind, title, fixed(value), "%", celsius)

        /** With several cards, the busiest. A Mac's tile also has the chip's other engines under the GPU. */
        private fun gpu(m: MachineMetrics): MachineTile? = m.gpus.maxOfOrNull { it.utilizationPercent }?.let {
            percent(Kind.GPU, if (m.apple == null) "GPU" else "GPU / ANE", it, m.celsius(SensorCategory.GPU))
        }

        /** The busiest first. How many there are says nothing, so the tile has no number. */
        private fun processes(m: MachineMetrics): MachineTile? {
            val all = m.processes?.ifEmpty { null } ?: return null
            return MachineTile(
                Kind.PROCESSES, "Processes", "", "",
                lines = all.sortedByDescending { it.cpuPercent }.take(12)
                    .map { FleetReading(it.name, FleetReadout.percent(it.cpuPercent)) },
            )
        }

        /** How many run, and their names, the ones that came back after a crash first. */
        private fun containers(m: MachineMetrics): MachineTile? {
            val all = m.containers ?: return null
            return MachineTile(
                Kind.CONTAINERS, "Containers", all.size.toString(), "running",
                lines = all.restartedFirst.map {
                    if (it.hasRestarted) FleetReading(it.name, "restarted", FleetReading.Level.WARN) else FleetReading(it.name, "")
                },
            )
        }

        /**
         * What the machine's AI runtimes are doing. A Mac and a GPU box always have the tile, since running models is
         * what they are watched for; another machine only when it reports a runtime.
         */
        private fun ai(m: MachineMetrics, now: Long): MachineTile? {
            val rate = m.llm?.rate
            val ollama = m.llm?.ollama?.takeIf { it.running }
            val comfy = m.comfyui
            if (m.kind != "mac" && m.gpus.isEmpty() && rate == null && ollama == null && comfy == null) return null
            var lines = mutableListOf<FleetReading>()
            if (rate != null) lines += FleetReading(rate.model ?: rate.sourceLabel, FleetReadout.age(rate.ageMs(now)))
            if (comfy != null) lines += FleetReading("ComfyUI", FleetReadout.comfyUIQueue(comfy))
            val models = ollama?.loaded.orEmpty().map { it.name to it.sizeBytes } +
                m.aiRuntime?.api?.models.orEmpty().map { it.name to it.sizeBytes }
            if (ollama != null && ollama.loaded.isEmpty()) lines += FleetReading("Ollama", "no model")
            lines += models.map { (name, size) -> FleetReading(name, if (size > 0) FleetReadout.gigabytes(size) else "") }
            lines += m.aiRuntime?.running.orEmpty().map { FleetReading(it.kind.label, FleetReadout.gigabytes(it.memoryBytes)) }

            val fresh = m.freshTokensPerSec(now)
            val (value, unit) = when {
                fresh != null -> fixed(fresh) to "tok/s"
                comfy != null && comfy.running > 0 -> comfy.running.toString() to "running"
                models.isNotEmpty() -> models.size.toString() to "loaded"
                lines.isNotEmpty() -> "idle" to ""
                else -> "—" to ""
            }
            if (value == "—") {
                lines = mutableListOf(FleetReading(if (m.aiRuntime == null) "no runtime reported" else "no runtime running", ""))
            }
            // Who holds the cards' memory, the most first: often a runtime nobody asks by name. One line for a name,
            // whichever cards it is on; under 100 MB it is a window, not a workload.
            val named = lines.map { it.key }.toSet()
            lines += m.gpus.flatMap { it.processes }.groupBy { it.displayName }
                .map { (name, all) -> name to all.sumOf { it.vramBytes } }
                .filter { (name, bytes) -> bytes >= 100L shl 20 && name !in named }
                .sortedWith(compareByDescending<Pair<String, Long>> { it.second }.thenBy { it.first }).take(3)
                .map { (name, bytes) -> FleetReading(name, FleetReadout.gigabytes(bytes)) }
            return MachineTile(Kind.AI, "AI Runtime", value, unit, lines = lines)
        }
    }
}

/** Docker restarted it on its own at least once: it exited and was brought back, which "running" never tells. */
val FleetContainer.hasRestarted: Boolean get() = (restartCount ?: 0) > 0
val List<FleetContainer>.restartedFirst: List<FleetContainer> get() = partition { it.hasRestarted }.let { it.first + it.second }
