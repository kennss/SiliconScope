//
//  File:      FleetSummaryTest.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What the Fleet screen and a machine's dashboard pick for each kind of machine, and that a reading the
//             machine did not send is left out.
//  Notes:     The cases of FleetSummaryTests.swift.
//
package ai.calidalab.siliconscope.fleet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class FleetSummaryTest {
    private val disk = listOf(FleetDisk("/", 100, 38))
    private fun container(name: String, restarts: Int = 0) = FleetContainer(name, "", "running", "Up 2 hours", restarts)
    private fun summary(m: MachineMetrics) = FleetSummary.of(m, NOW)
    private fun gauges(m: MachineMetrics) = summary(m).gauges.map { "${it.label} ${fixed(it.percent)}" }
    private fun tiles(m: MachineMetrics) = MachineTile.all(m, NOW)
    private fun tile(m: MachineMetrics, kind: MachineTile.Kind) = tiles(m).first { it.kind == kind }
    private fun MachineTile.said() = lines.map { "${it.key} ${it.value}".trim() }

    @Test fun aGpuBoxIsItsCard() {
        val m = machine(gpus = listOf(card(load = 87.0, celsius = 71.0, vram = 12)))
        assertEquals(listOf("GPU 87", "VRAM 50"), gauges(m))
        assertEquals(71.0, summary(m).celsius!!, 0.0)
    }

    @Test fun severalCardsShowTheOneClosestToItsLimit() {
        val m = machine(gpus = listOf(card(0, 87.0, 60.0, 6), card(1, 3.0, 82.0, 18)))
        assertEquals(listOf("GPU 87", "VRAM 75"), gauges(m))
        assertEquals(82.0, summary(m).celsius!!, 0.0)
    }

    @Test fun aMacIsItsCpuAndGpu() {
        val m = machine("mac", listOf(card(load = 30.0)), thermal = FleetThermal(cpuCelsius = 54.0, cpuMaxCelsius = 61.0))
        assertEquals(listOf("CPU 12", "GPU 30"), gauges(m))
        assertEquals(61.0, summary(m).celsius!!, 0.0)
    }

    @Test fun aServerIsItsCpuAndFullestDisk() {
        assertEquals(listOf("CPU 12", "DISK 62"), gauges(machine(disks = listOf(FleetDisk("/", 100, 90), FleetDisk("/data", 100, 38)))))
        assertEquals("no disks reported", listOf("CPU 12", "RAM 64"), gauges(machine()))
    }

    @Test fun aStaleDecodeRateIsDropped() {
        assertEquals(41.6, summary(machine(rateAgeSeconds = 5)).tokensPerSec!!, 0.0)
        assertNull(summary(machine(rateAgeSeconds = 600)).tokensPerSec)
    }

    @Test fun aMissingSensorIsLeftOut() {
        assertNull(summary(machine(gpus = listOf(card(load = 5.0, vram = 1)))).celsius)
        assertNull(summary(machine()).celsius)
    }

    @Test fun eachKindOfMachineGetsItsTilesInTheSamePlaces() {
        val box = machine(gpus = listOf(card(load = 87.0)), disks = disk, containers = listOf(container("web")))
        assertEquals("CPU GPU MEMORY STORAGE CONTAINERS AI", tiles(box).joinToString(" ") { it.kind.name })
        assertEquals("CPU MEMORY STORAGE", tiles(machine(disks = disk)).joinToString(" ") { it.kind.name })
        assertEquals("CPU GPU MEMORY STORAGE PROCESSES AI", tiles(decode(sample("mac"))).joinToString(" ") { it.kind.name })
    }

    @Test fun aMacsProcessesAreAListBusiestFirst() {
        val m = machine("mac", processes = listOf("idle" to 1.0, "busy" to 140.0, "some" to 12.0).map { FleetProcess(1, it.first, it.second, 0) })
        assertEquals("", tile(m, MachineTile.Kind.PROCESSES).value)
        assertEquals(listOf("busy 140%", "some 12%", "idle 1%"), tile(m, MachineTile.Kind.PROCESSES).said())
        assertFalse("an agent that sends none", tiles(machine("mac")).any { it.kind == MachineTile.Kind.PROCESSES })
    }

    @Test fun theAiTileLeadsWithTheRateOnlyWhileItIsFresh() {
        fun ai(age: Long?) = tile(machine(gpus = listOf(card(load = 87.0)), rateAgeSeconds = age), MachineTile.Kind.AI)
        assertEquals("42 tok/s", ai(5).value + " " + ai(5).unit)
        assertEquals("idle", ai(600).value)
        assertEquals("the last rate's age stays", "10 min ago", ai(600).lines.first().value)
        assertEquals(listOf("no runtime reported"), ai(null).said())
    }

    @Test fun theAiTileNamesWhoHoldsTheCards() {
        val ai = tile(decode(sample("linux-gpu")), MachineTile.Kind.AI)
        assertEquals(listOf("qwen3:14b just now", "ComfyUI 1 running · 2 queued", "qwen3:14b 12.0 GB", "ollama 12.0 GB", "whisper 9.0 GB"), ai.said())
    }

    @Test fun aRestartedContainerComesFirst() {
        val t = tile(machine(containers = listOf(container("web"), container("worker", 3))), MachineTile.Kind.CONTAINERS)
        assertEquals("2 running", t.value + " " + t.unit)
        assertEquals(listOf("worker restarted", "web"), t.said())
        assertEquals(listOf(FleetReading.Level.WARN, FleetReading.Level.NORMAL), t.lines.map { it.level })
    }

    @Test fun aMacsAiTile() {
        fun ai(r: FleetAIRuntime?) = tile(machine("mac", aiRuntime = r), MachineTile.Kind.AI)
        fun process(kind: String, gb: Long) = FleetRuntimeProcess(1, kind, 0.0, gb * GB)
        assertEquals(listOf("no runtime reported"), ai(null).said())
        assertEquals(listOf("no runtime running"), ai(FleetAIRuntime()).said())
        val idle = ai(FleetAIRuntime(listOf(process("ollama", 1), process("lmStudio", 2), process("ollama", 3))))
        assertEquals("idle", idle.value)
        assertEquals(listOf("Ollama 4.0 GB", "LM Studio 2.0 GB"), idle.said())
        fun answering(rate: Double?) = ai(
            FleetAIRuntime(listOf(process("ollama", 8)), FleetRuntimeAPI("ok", models = listOf(FleetRuntimeModel("gemma", 7 * GB, 0)), tokensPerSec = rate)),
        )
        assertEquals("1 loaded", answering(null).value + " " + answering(null).unit)
        assertEquals("38 tok/s", answering(38.0).value + " " + answering(38.0).unit)
    }

    @Test fun temperaturesAreOnTheTilesOfTheirParts() {
        fun sensors(category: String, vararg celsius: Double) = FleetSensorGroup(category, celsius.map { FleetSensor("", "", it) })
        val box = machine(
            gpus = listOf(card(load = 87.0, celsius = 71.0, vram = 12)),
            thermal = FleetThermal(cpuCelsius = 42.0, cpuMaxCelsius = 43.0, sensors = listOf(sensors("CPU", 42.0, 43.0), sensors("Memory", 37.0, 41.0))),
        )
        assertEquals(listOf(43.0, 71.0, 41.0, null), tiles(box).map { it.celsius })
        assertEquals("the hotter of CPU and GPU, never the memory", 71.0, summary(box).celsius!!, 0.0)
        assertTrue(FleetReadout.cpu(box).endsWith(" · 43°C"))
        assertTrue(FleetReadout.ram(box).endsWith(" GB · 41°C"))
        val old = machine(gpus = listOf(card(load = 87.0, celsius = 71.0)))
        assertEquals("an agent before 1.7.0", listOf(null, 71.0, null, null), tiles(old).map { it.celsius })
    }
}
