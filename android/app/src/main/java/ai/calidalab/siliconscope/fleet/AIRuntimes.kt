//
//  File:      AIRuntimes.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The AI runtimes SiliconScope knows by name, and what a Mac says about the ones it runs. Counterpart
//             of AIRuntimeKind.swift, AIRuntimeSample.swift and RuntimeAPISample.swift.
//  Notes:     A runtime this build does not know reads as OTHER instead of failing the payload it came in.
//
package ai.calidalab.siliconscope.fleet

/** [wire] is the name agents send. [servesAPI] is false for apps that run models in-process and open no port. */
enum class AIRuntimeKind(val wire: String, val label: String, val servesAPI: Boolean = true) {
    OLLAMA("ollama", "Ollama"),
    LLAMA_CPP("llamaCpp", "llama.cpp"),
    LM_STUDIO("lmStudio", "LM Studio"),
    MLX("mlx", "MLX"),
    RAPID_MLX("rapidMLX", "Rapid-MLX"),
    MLX_DSPARK("mlxDSpark", "mlx-dspark"),
    JAN("jan", "Jan"),
    GPT4ALL("gpt4all", "GPT4All"),
    VLLM("vllm", "vLLM"),
    EXO("exo", "exo"),
    OMLX("omlx", "oMLX"),
    MTPLX("mtplx", "MTPLX"),
    DS4("ds4", "DS4"),
    SPECTALO("spectalo", "Spectalo", servesAPI = false),
    SPECTALING("spectaling", "SpectaLing", servesAPI = false),
    OTHER("other", "AI runtime", servesAPI = false);

    companion object {
        fun of(wire: String) = entries.firstOrNull { it.wire == wire } ?: OTHER
    }
}

/** One runtime on a machine: everything its processes hold and use together. */
data class RuntimeUse(val kind: AIRuntimeKind, val memoryBytes: Long, val cpuPercent: Double)

/** The runtimes running there, the one holding the most memory first. */
val FleetAIRuntime.running: List<RuntimeUse>
    get() = processes.groupBy { AIRuntimeKind.of(it.kind) }
        .map { (kind, all) -> RuntimeUse(kind, all.sumOf { maxOf(0, it.memoryBytes) }, all.sumOf { it.cpuPercent }) }
        .sortedWith(compareByDescending<RuntimeUse> { it.memoryBytes }.thenBy { it.kind.label })

/** Why no model is shown for a runtime that is running. */
fun FleetAIRuntime.note(kind: AIRuntimeKind): String = when {
    !kind.servesAPI -> "on-device app — runs Core ML in-process, no local server"
    else -> when (api?.status) {
        null, "disabled" -> "loaded model not reported by this machine"
        "ok" -> "runtime running — no model loaded"
        "runningNoServer" -> "runtime running — start its local server for model + tok/s"
        "apiNotApplicable" -> "CLI runtime — no local API"
        else -> "runtime API unreachable"
    }
}

/** "12.2B · Q4_K_M · 7.1 GB · 8k ctx · 100% GPU", of which a runtime reports more or less. */
val FleetRuntimeModel.detail: String
    get() = listOfNotNull(
        parameterSize,
        quantization,
        if (sizeBytes > 0) fixed(sizeBytes / GIB, 1) + " GB" else null,
        contextLength?.takeIf { it > 0 }?.let { "${it / 1024}k ctx" },
        processorLabel,
    ).joinToString(" · ")

/** Where the model runs, or null when the runtime doesn't report sizes. */
private val FleetRuntimeModel.processorLabel: String?
    get() {
        if (sizeBytes <= 0) return null
        val gpu = Math.round(maxOf(0, sizeVRAMBytes).toDouble() / sizeBytes * 100).toInt()
        return when {
            gpu >= 99 -> "100% GPU"
            gpu <= 1 -> "100% CPU"
            else -> "${100 - gpu}%/$gpu% CPU/GPU"
        }
    }

val FleetTokenRate.sourceLabel: String get() = if (source == "lmstudio") "LM Studio" else source
fun FleetTokenRate.ageMs(now: Long): Long = maxOf(0, now - measuredAt)
