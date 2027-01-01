//
//  File:      Fixtures.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Machines for the tests: the sample payloads in test/resources/fleet, and ones built by hand.
//  Notes:     The samples are shaped like real answers, with every identifier made up.
//
package ai.calidalab.siliconscope.fleet

const val NOW = 1_798_761_600_000L
const val GB: Long = 1L shl 30

fun sample(name: String): String =
    checkNotNull(object {}.javaClass.getResource("/fleet/$name.json")) { "no sample $name" }.readText()

fun decode(json: String): MachineMetrics = WireJson.decodeFromString(MachineMetrics.serializer(), json)

fun machine(
    kind: String = "linux",
    gpus: List<FleetGPU> = emptyList(),
    rateAgeSeconds: Long? = null,
    disks: List<FleetDisk>? = null,
    thermal: FleetThermal? = null,
    containers: List<FleetContainer>? = null,
    aiRuntime: FleetAIRuntime? = null,
    processes: List<FleetProcess>? = null,
    apple: FleetApple? = null,
    cpu: FleetCPU = FleetCPU(cores = 8, usagePercent = 12.4, loadAvg1 = 0.0),
    hostname: String = "m",
    tailnetAddress: String? = null,
) = MachineMetrics(
    machineId = "m", hostname = hostname, os = "", kind = kind, agentVersion = "1.5.0", ts = 0, cpu = cpu,
    memory = FleetMemory(totalBytes = 64 * GB, usedBytes = 41 * GB, availableBytes = 0), gpus = gpus,
    llm = rateAgeSeconds?.let {
        FleetLLM(rate = FleetTokenRate(tokensPerSec = 41.6, source = "llama.cpp", measuredAt = NOW - it * 1000))
    },
    disks = disks, thermal = thermal, containers = containers, aiRuntime = aiRuntime, processes = processes, apple = apple,
    tailnetAddress = tailnetAddress,
)

fun card(index: Int = 0, load: Double = 0.0, celsius: Double = 0.0, vram: Long = 0) = FleetGPU(
    index = index, name = "RTX 3090", driver = "", vramTotalBytes = 24 * GB, vramUsedBytes = vram * GB,
    utilizationPercent = load, temperatureC = celsius, powerDrawW = 0.0, powerLimitW = 0.0,
)

fun apple(
    window: Double? = null, gpuWindow: Double? = null, gpuWatts: Double = 0.0, system: Double? = null, soc: Double = 0.0,
    bandwidth: FleetBandwidth = FleetBandwidth(0.0, 0.0, 0.0, 0.0, 0.0, isEstimated = false), clockPeak: Double? = null,
) = FleetApple(
    chip = "M", aneWatts = 0.0, anePeakWatts = 1.0, mediaGBs = 0.0, mediaPeakGBs = 1.0, socWatts = soc,
    power = FleetPower(0.0, 0.0, 0.0, gpuWatts, 0.0, 0.0, window, gpuWindow, system), bandwidth = bandwidth,
    gpuClockPeakMHz = clockPeak,
)
