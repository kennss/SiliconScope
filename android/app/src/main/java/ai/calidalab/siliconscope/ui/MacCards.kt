//
//  File:      MacCards.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  A Mac's readings in full, card for card the Mac app's dashboard: the two core levels, the GPU with
//             the engines beside it, memory and the traffic to it, processes, network and disk. Counterpart of
//             MacCards.swift.
//  Notes:     An Intel Mac sends no Apple block: it has one CPU chart, and no engines or bandwidth.
//
package ai.calidalab.siliconscope.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import ai.calidalab.siliconscope.fleet.FleetApple
import ai.calidalab.siliconscope.fleet.FleetDisk
import ai.calidalab.siliconscope.fleet.FleetGPU
import ai.calidalab.siliconscope.fleet.FleetHistory
import ai.calidalab.siliconscope.fleet.FleetIO
import ai.calidalab.siliconscope.fleet.FleetMemory
import ai.calidalab.siliconscope.fleet.FleetProcess
import ai.calidalab.siliconscope.fleet.FleetReadout
import ai.calidalab.siliconscope.fleet.FleetSample
import ai.calidalab.siliconscope.fleet.GIB
import ai.calidalab.siliconscope.fleet.MachineMetrics
import ai.calidalab.siliconscope.fleet.cpuCeilingText
import ai.calidalab.siliconscope.fleet.cpuClockMaxMHz
import ai.calidalab.siliconscope.fleet.cpuThrottling
import ai.calidalab.siliconscope.fleet.fixed
import ai.calidalab.siliconscope.fleet.formatProcessMemory
import ai.calidalab.siliconscope.fleet.formatRate
import ai.calidalab.siliconscope.fleet.gpuLoad
import ai.calidalab.siliconscope.fleet.gpuThrottling
import ai.calidalab.siliconscope.fleet.hasBreakdown
import ai.calidalab.siliconscope.fleet.laneText
import ai.calidalab.siliconscope.fleet.levels
import ai.calidalab.siliconscope.fleet.mac
import ai.calidalab.siliconscope.fleet.mediaText
import ai.calidalab.siliconscope.fleet.powerSample
import ai.calidalab.siliconscope.fleet.sample
import ai.calidalab.siliconscope.fleet.totalText
import ai.calidalab.siliconscope.fleet.vram

@Composable
fun CPUCard(m: MachineMetrics, history: FleetHistory) {
    fun level(percent: Double?, mhz: Double?) =
        listOfNotNull(percent?.let(FleetReadout::percent), mhz?.let { fixed(it) + " MHz" }).joinToString("  ")
    Card("CPU", if (m.cpuThrottling) Palette.critical else null) {
        if (m.cpuThrottling) {
            Bar("P ceiling", (m.cpu.pFreqMHz ?: 0.0) / maxOf(m.cpuClockMaxMHz, 1.0), m.cpuCeilingText, Palette.dim.quiet())
        }
        val levels = m.cpu.levels
        if (levels != null) {
            Well(levels.eLabel, level(m.cpu.eUsagePercent, m.cpu.eFreqMHz), Palette.eCPU, history.mac { it.eUsage })
            Well(levels.pLabel, level(m.cpu.pUsagePercent, m.cpu.pFreqMHz), Palette.pCPU, history.mac { it.pUsage })
        } else {
            Well("CPU", FleetReadout.percent(m.cpu.usagePercent), Palette.pCPU, history.map { it.cpu })
        }
    }
}

@Composable
fun AcceleratorCard(m: MachineMetrics, gpu: FleetGPU, history: FleetHistory) {
    val apple = m.apple
    Card(if (apple == null) "GPU" else "GPU / Media / Neural Engine", if (m.gpuThrottling) Palette.critical else null) {
        Well(
            "GPU",
            listOfNotNull(FleetReadout.percent(gpu.utilizationPercent), apple?.powerSample?.gpuText, gpu.freqMHz?.let { fixed(it) + " MHz" })
                .joinToString("  "),
            Palette.gpu, history.gpuLoad(gpu),
        )
        // The GPU's share of the machine's one memory.
        Well("VRAM", FleetReadout.gigabytes(gpu.vramUsedBytes), Palette.vram, history.vram(gpu))
        if (apple != null) {
            Row(horizontalArrangement = Arrangement.spacedBy(Space.tight)) {
                // Measured residency where there is one; otherwise its power against its peak.
                val active = apple.aneActiveFraction
                Well(
                    if (active != null) "ANE" else "ANE est.",
                    if (active != null) FleetReadout.percent(active * 100) else apple.powerSample.text(apple.powerSample.aneWatts),
                    Palette.ane, history.map { it.ane }, Modifier.weight(1f),
                )
                Well("Media", apple.bandwidth.mediaText, Palette.flowOut, history.mac { it.media }, Modifier.weight(1f))
            }
        }
    }
}

/** What the memory is made of and how tight it is, and the traffic to it. macOS's own pressure outlines the card. */
@Composable
fun MemoryBandwidthCard(memory: FleetMemory, apple: FleetApple?, history: FleetHistory) {
    Card(if (apple == null) "Memory" else "Memory & Bandwidth", memory.sample.pressure.alert) {
        if (apple != null) {
            TwoSections({ MemorySection(memory, titled = true) }, { BandwidthSection(apple, memory, history) })
        } else {
            MemorySection(memory, titled = false)
            MemoryTrend(memory, history)
        }
    }
}

@Composable
private fun ColumnScope.MemorySection(memory: FleetMemory, titled: Boolean) {
    val s = memory.sample
    if (titled) SectionLabel("Memory")
    Row(verticalAlignment = Alignment.CenterVertically) {
        Line(fixed(s.used / GIB, 1) + " / " + fixed(s.total / GIB) + " GB", Type.mono(Role.HEADLINE, strong = true), Palette.text, Modifier.weight(1f))
        Line(FleetReadout.percent(s.usedPercent), Type.mono(Role.BODY), Palette.dim)
    }
    if (!memory.hasBreakdown) return
    val parts = listOf(
        Triple("Wired", s.wired, Palette.wired), Triple("Active", s.active, Palette.active),
        Triple("Compressed", s.compressed, Palette.compressed), Triple("Free", s.free, Palette.free),
    )
    StackedBar(parts.map { (_, bytes, color) -> s.share(bytes) to color })
    for ((name, bytes, color) in parts) KV(name, FleetReadout.gigabytes(bytes), swatch = color)
    Bar("Pressure", s.pressurePercent / 100, FleetReadout.percent(s.pressurePercent), s.pressure.color.quiet())
    memory.appMemoryBytes?.let { KV("App Memory", FleetReadout.gigabytes(it)) }
    memory.cachedFilesBytes?.let { KV("Cached", FleetReadout.gigabytes(it)) }
    memory.swapUsedBytes?.let { KV("Swap", FleetReadout.gigabytes(it)) }
}

@Composable
private fun ColumnScope.BandwidthSection(apple: FleetApple, memory: FleetMemory, history: FleetHistory) {
    val b = apple.bandwidth
    SectionLabel("Bandwidth")
    // Against its own observed peak, so a full bar is its recent maximum, not a warning.
    Bar("Total", b.totalGBs / maxOf(b.totalPeakGBs ?: 0.0, 1.0), b.totalText, Palette.bandwidth.quiet())
    KV("CPU", b.laneText(b.cpuGBs))
    KV("GPU", b.laneText(b.gpuGBs))
    KV("Media", b.laneText(b.mediaGBs))
    b.aneGBs?.let { KV("ANE", b.laneText(it)) }
    KV("Other", b.laneText(b.otherGBs))
    Well("BW", null, Palette.bandwidth, history.map { it.bandwidth })
    MemoryTrend(memory, history)
}

@Composable
private fun MemoryTrend(memory: FleetMemory, history: FleetHistory) =
    Well("Mem", FleetReadout.percent(memory.sample.usedPercent), Palette.memory, history.map { it.memory })

/** The Mac app's table, busiest first. Upright, the PID gives its width to the name. */
@Composable
fun ProcessCard(processes: List<FleetProcess>) {
    val showsPID = isLowScreen
    Card("Processes") {
        val heading = Type.mono(Role.SECTION_MINOR)
        TableRow(
            if (showsPID) ({ Line("PID", heading, Palette.faint) }) else null,
            { Line("CPU%", heading, Palette.faint) }, { Line("MEMORY", heading, Palette.faint) },
            { Line("NAME", heading, Palette.faint) },
        )
        ExpandingList(processes.sortedByDescending { it.cpuPercent }, shown = 8) { p ->
            val style = Type.mono(Role.BODY)
            TableRow(
                if (showsPID) ({ Line(p.pid.toString(), Type.mono(Role.CAPTION), Palette.faint) }) else null,
                { Line(fixed(p.cpuPercent, 1), style, Palette.heat(p.cpuPercent / 100)) },
                { Line(formatProcessMemory(p.memoryBytes), style, Palette.dim) },
                { Line(p.name, style, Palette.text, overflow = TextOverflow.MiddleEllipsis) },
            )
        }
    }
}

@Composable
private fun TableRow(pid: (@Composable () -> Unit)?, cpu: @Composable () -> Unit, memory: @Composable () -> Unit, name: @Composable () -> Unit) {
    Row(Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}, Arrangement.spacedBy(Space.row), Alignment.CenterVertically) {
        if (pid != null) Box(Modifier.width(Sizes.columnPID)) { pid() }
        Box(Modifier.width(Sizes.columnCPU), Alignment.CenterEnd) { cpu() }
        Box(Modifier.width(Sizes.columnMemory), Alignment.CenterEnd) { memory() }
        Box(Modifier.weight(1f)) { name() }
    }
}

/** Upload and write above the line, download and read below it, each against its own printed peak. */
@Composable
fun NetworkDiskCard(io: FleetIO?, disks: List<FleetDisk>, history: FleetHistory) {
    fun rate(bytesPerSec: Double?) = bytesPerSec?.let(::formatRate) ?: "—"
    Card("Network & Disk") {
        TwoSections(
            {
                SectionLabel("Network")
                KV("↓ Download", rate(io?.netDownBytesPerSec), Palette.flowIn)
                KV("↑ Upload", rate(io?.netUpBytesPerSec), Palette.flowOut)
                Trend(history, { it.up }, { it.down })
            },
            {
                SectionLabel("Disk")
                KV("Read", rate(io?.diskReadBytesPerSec), Palette.flowIn)
                KV("Write", rate(io?.diskWriteBytesPerSec), Palette.flowOut)
                DiskBars(disks, onlyLabel = "Used")
                Trend(history, { it.write }, { it.read })
            },
        )
    }
}

@Composable
private fun Trend(history: FleetHistory, up: (FleetSample.MacPoint) -> Double, down: (FleetSample.MacPoint) -> Double) =
    MirroredWellChart(history.mac(up), history.mac(down), Palette.flowOut, Palette.flowIn, Modifier.height(Sizes.mirrored))
