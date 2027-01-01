//
//  File:      MachineMetrics.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The fleet wire schema: what one machine says about itself in GET /metrics. The Kotlin
//             counterpart of SiliconScopeFleet/MachineMetrics.swift and agent/collect/types.go.
//  Notes:     The JSON keys are the property names. A nullable field that is absent means "not reported",
//             never zero; an empty list means "none". Keys this app does not know are ignored, so a newer
//             agent still decodes. Every array is a WireList (see there, #33). Byte fields are absolute
//             bytes, `ts` and `measuredAt` unix ms, `kind` is "linux" or "mac". Enum-like fields stay
//             Strings: an unknown value must not take a whole machine offline.
//
package ai.calidalab.siliconscope.fleet

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/** How every payload is read. */
val WireJson = Json { ignoreUnknownKeys = true }

@Serializable
data class MachineMetrics(
    val machineId: String,
    val hostname: String,
    val os: String,
    val kind: String,
    val agentVersion: String,
    val ts: Long,
    val cpu: FleetCPU,
    val memory: FleetMemory,
    val gpus: WireList<FleetGPU> = emptyList(),
    val llm: FleetLLM? = null,
    val apple: FleetApple? = null,
    val disks: List<FleetDisk>? = null,
    val thermal: FleetThermal? = null,
    val io: FleetIO? = null,
    val aiRuntime: FleetAIRuntime? = null,
    val processes: List<FleetProcess>? = null,
    val battery: FleetBattery? = null,
    val containers: List<FleetContainer>? = null,
    val comfyui: FleetComfyUI? = null,
    /** Where the agent is reached over Tailscale, "100.101.102.103:7799". Read it with [Tailnet.endpoint]. */
    val tailnetAddress: String? = null,
)

@Serializable
data class FleetCPU(
    val cores: Int,
    val usagePercent: Double,
    val loadAvg1: Double,
    val eUsagePercent: Double? = null,
    val pUsagePercent: Double? = null,
    val eFreqMHz: Double? = null,
    val pFreqMHz: Double? = null,
    val eCores: Int? = null,
    val pCores: Int? = null,
    val model: String? = null,
    val eFreqsMHz: List<Double>? = null,
    val pFreqsMHz: List<Double>? = null,
    val eLevelName: String? = null,
    val pLevelName: String? = null,
)

@Serializable
data class FleetMemory(
    val totalBytes: Long,
    val usedBytes: Long,
    val availableBytes: Long,
    val wiredBytes: Long? = null,
    val activeBytes: Long? = null,
    val compressedBytes: Long? = null,
    val appMemoryBytes: Long? = null,
    val cachedFilesBytes: Long? = null,
    val swapUsedBytes: Long? = null,
    val swapTotalBytes: Long? = null,
    val pressure: String? = null,
)

@Serializable
data class FleetGPU(
    val index: Int,
    val uuid: String? = null,
    val name: String,
    val driver: String,
    val vramTotalBytes: Long,
    val vramUsedBytes: Long,
    val utilizationPercent: Double,
    val temperatureC: Double,
    val powerDrawW: Double,
    val powerLimitW: Double,
    val processes: WireList<FleetGPUProc> = emptyList(),
    val freqMHz: Double? = null,
    val memUtilPercent: Double? = null,
    val smClockMHz: Double? = null,
    val smClockMaxMHz: Double? = null,
    val memClockMHz: Double? = null,
    val memClockMaxMHz: Double? = null,
    val pstate: String? = null,
    val fanPercent: Double? = null,
    val encoderPercent: Double? = null,
    val decoderPercent: Double? = null,
    val throttleReasons: List<String>? = null,
) {
    /** 0…1 */
    val vramFraction: Double get() = if (vramTotalBytes > 0) vramUsedBytes.toDouble() / vramTotalBytes else 0.0

    /** What its history is keyed on: the UUID stays with the card when another one leaves and the indices shift. */
    val historyKey: String get() = uuid?.let { "uuid:$it" } ?: "index:$index"

    /** An older agent sends none of these, and then the detail card is left out rather than shown empty. */
    val hasExtendedDetail: Boolean
        get() = listOf(memUtilPercent, smClockMHz, memClockMHz, pstate, fanPercent, encoderPercent, decoderPercent, throttleReasons)
            .any { it != null }
}

@Serializable
data class FleetGPUProc(
    val pid: Int,
    val name: String,
    val vramBytes: Long,
    val container: String? = null,
    val script: String? = null,
    val user: String? = null,
    val kind: String? = null,
    val utilizationPercent: Double? = null,
    val memUtilPercent: Double? = null,
) {
    /**
     * A short name that tells GPU processes apart. Most are Python in a virtual environment, whose path always ends
     * in …/bin/python, so it is the environment's project that is named: ComfyUI/venv/bin/python is "ComfyUI".
     */
    val displayName: String
        get() {
            val parts = name.split('/').filter { it.isNotEmpty() }
            val last = parts.lastOrNull() ?: return name
            // /usr/bin/python3 is the system's, not an environment.
            if (!last.startsWith("python") || parts.size < 3 || parts[parts.size - 2] != "bin") return last
            val environment = parts[parts.size - 3]
            return when {
                environment == "usr" || environment == "local" -> last
                environment in GENERIC_ENVIRONMENTS && parts.size >= 4 -> parts[parts.size - 4]
                else -> environment
            }
        }
}

private val GENERIC_ENVIRONMENTS = setOf("venv", ".venv", "env", ".env", "virtualenv")

@Serializable
data class FleetDisk(
    val mount: String,
    val totalBytes: Long,
    val freeBytes: Long,
    val fsType: String? = null,
) {
    /** Used is derived; the agent sends only total and free. */
    val usedBytes: Long get() = maxOf(0, totalBytes - freeBytes)
    val usedFraction: Double
        get() = if (totalBytes > 0) minOf(usedBytes, totalBytes).toDouble() / totalBytes else 0.0
}

@Serializable
data class FleetLLM(val ollama: FleetOllama? = null, val rate: FleetTokenRate? = null)

@Serializable
data class FleetOllama(
    val running: Boolean,
    val models: WireList<FleetLLMModel> = emptyList(),
    val loaded: WireList<FleetLLMModel> = emptyList(),
)

@Serializable
data class FleetLLMModel(val name: String, val sizeBytes: Long)

/** A runtime's own count of its last finished decode, so it is always somewhat old: [measuredAt] says how old. */
@Serializable
data class FleetTokenRate(
    val tokensPerSec: Double,
    val source: String,
    val model: String? = null,
    val measuredAt: Long,
    val ttftSec: Double? = null,
)

@Serializable
data class FleetContainer(
    val name: String,
    val image: String,
    val state: String,
    val status: String,
    val restartCount: Int? = null,
)

@Serializable
data class FleetComfyUI(val version: String? = null, val port: Int, val running: Int, val pending: Int)

@Serializable
data class FleetThermal(
    val pressure: String? = null,
    val cpuCelsius: Double? = null,
    val cpuMaxCelsius: Double? = null,
    val gpuCelsius: Double? = null,
    val batteryCelsius: Double? = null,
    val sensors: WireList<FleetSensorGroup> = emptyList(),
    val fanRPMs: List<Double>? = null,
)

@Serializable
data class FleetSensorGroup(val category: String, val sensors: WireList<FleetSensor> = emptyList())

@Serializable
data class FleetSensor(val rawName: String, val name: String, val celsius: Double)

@Serializable
data class FleetIO(
    val diskReadBytesPerSec: Double? = null,
    val diskWriteBytesPerSec: Double? = null,
    val netDownBytesPerSec: Double? = null,
    val netUpBytesPerSec: Double? = null,
)

@Serializable
data class FleetAIRuntime(
    val processes: WireList<FleetRuntimeProcess> = emptyList(),
    val api: FleetRuntimeAPI? = null,
)

@Serializable
data class FleetRuntimeProcess(val pid: Int, val kind: String, val cpuPercent: Double, val memoryBytes: Long)

@Serializable
data class FleetRuntimeAPI(
    val status: String,
    val source: String? = null,
    val models: WireList<FleetRuntimeModel> = emptyList(),
    val tokensPerSec: Double? = null,
)

@Serializable
data class FleetRuntimeModel(
    val name: String,
    val sizeBytes: Long,
    val sizeVRAMBytes: Long,
    val parameterSize: String? = null,
    val quantization: String? = null,
    val contextLength: Int? = null,
)

@Serializable
data class FleetProcess(val pid: Int, val name: String, val cpuPercent: Double, val memoryBytes: Long)

@Serializable
data class FleetBattery(val percent: Double, val isCharging: Boolean, val isPluggedIn: Boolean)

/** What only Apple Silicon has; null from every other machine. */
@Serializable
data class FleetApple(
    val chip: String,
    val aneWatts: Double,
    val anePeakWatts: Double,
    val mediaGBs: Double,
    val mediaPeakGBs: Double,
    val socWatts: Double,
    val power: FleetPower,
    val bandwidth: FleetBandwidth,
    val fanRPMs: WireList<Double> = emptyList(),
    val gpuFreqsMHz: List<Double>? = null,
    val gpuClockPeakMHz: Double? = null,
    val aneActiveFraction: Double? = null,
)

@Serializable
data class FleetPower(
    val cpuWatts: Double,
    val eCpuWatts: Double,
    val pCpuWatts: Double,
    val gpuWatts: Double,
    val aneWatts: Double,
    val dramWatts: Double,
    /** null = live, > 0 = an average over that many seconds, 0 = not known yet (macOS 27, #65). */
    val windowSeconds: Double? = null,
    val gpuWindowSeconds: Double? = null,
    val systemWatts: Double? = null,
)

@Serializable
data class FleetBandwidth(
    val cpuGBs: Double,
    val gpuGBs: Double,
    val mediaGBs: Double,
    val otherGBs: Double,
    val totalGBs: Double,
    val isEstimated: Boolean,
    val totalPeakGBs: Double? = null,
    val aneGBs: Double? = null,
    /** The total is only known to be under this (GB/s); [totalGBs] is 0 then. */
    val belowGBs: Double? = null,
)
