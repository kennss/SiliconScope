//
//  File:      DashboardTile.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  One subject of a machine as a gauge: its number, large, and under it the charts or lines behind it.
//             Counterpart of DashboardTile.swift.
//  Notes:     What the number is and which lines there are is MachineTile's. Heights here are in dp, from the size
//             the tile was given.
//
package ai.calidalab.siliconscope.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import ai.calidalab.siliconscope.fleet.FleetApple
import ai.calidalab.siliconscope.fleet.FleetDisk
import ai.calidalab.siliconscope.fleet.FleetHistory
import ai.calidalab.siliconscope.fleet.FleetReadout
import ai.calidalab.siliconscope.fleet.GIB
import ai.calidalab.siliconscope.fleet.MachineMetrics
import ai.calidalab.siliconscope.fleet.MachineTile
import ai.calidalab.siliconscope.fleet.cpuThrottling
import ai.calidalab.siliconscope.fleet.fixed
import ai.calidalab.siliconscope.fleet.formatBytesOfTotal
import ai.calidalab.siliconscope.fleet.formatRate
import ai.calidalab.siliconscope.fleet.gpuLoad
import ai.calidalab.siliconscope.fleet.gpuThrottling
import ai.calidalab.siliconscope.fleet.levels
import ai.calidalab.siliconscope.fleet.mac
import ai.calidalab.siliconscope.fleet.mediaText
import ai.calidalab.siliconscope.fleet.powerSample
import ai.calidalab.siliconscope.fleet.sample
import ai.calidalab.siliconscope.fleet.totalText
import ai.calidalab.siliconscope.fleet.vram

@Composable
fun DashboardTile(tile: MachineTile, m: MachineMetrics, history: FleetHistory, size: DpSize) =
    Tile(tile, m, history, size).Content()

private class Tile(val tile: MachineTile, val m: MachineMetrics, val history: FleetHistory, size: DpSize) {
    private val height = size.height.value
    /** On its side the phone gives a tile width instead of height, so the number moves up beside the title. */
    private val isLow = size.width > size.height * 1.2f
    private val numberSize = (height * if (isLow) 0.23f else 0.22f).coerceIn(30f, 56f)

    @Composable
    fun Content() {
        Column(Modifier.fillMaxSize().cardSurface(alert()).padding(vertical = Space.hair), Arrangement.spacedBy(Space.tight)) {
            if (isLow && tile.value.isEmpty()) {
                CardTitle(tile.title)
            } else if (isLow) {
                // A number that shrank leaves the row its height.
                Box(Modifier.fillMaxWidth().height((numberSize * 1.2f).dp), Alignment.BottomStart) {
                    Row(horizontalArrangement = Arrangement.spacedBy(Space.card)) {
                        CardTitle(tile.title, Modifier.alignByBaseline())
                        if (tile.celsius != null) Temperature(Modifier.alignByBaseline())
                        Spacer(Modifier.weight(1f))
                        Number(Modifier.alignByBaseline())
                    }
                }
            } else {
                Row {
                    CardTitle(tile.title, Modifier.alignByBaseline())
                    Spacer(Modifier.weight(1f))
                    Temperature(Modifier.alignByBaseline())
                }
                if (tile.value.isNotEmpty()) Number(Modifier)
            }
            when (tile.kind) {
                MachineTile.Kind.CPU -> Cpu()
                MachineTile.Kind.GPU -> Gpu()
                MachineTile.Kind.MEMORY -> Memory()
                MachineTile.Kind.STORAGE -> Storage()
                MachineTile.Kind.PROCESSES, MachineTile.Kind.CONTAINERS, MachineTile.Kind.AI -> Lines()
            }
        }
    }

    @Composable
    private fun Number(modifier: Modifier) =
        BigNumber(tile.value, tile.unit, numberSize, modifier, if (tile.value.any { it.isDigit() }) Palette.text else Palette.dim)

    /** A part without a sensor keeps the line's height, so the numbers of a row of tiles stay level. */
    @Composable
    private fun Temperature(modifier: Modifier) =
        Line(tile.celsius?.let { fixed(it) + "°C" } ?: " ", Type.mono(Role.HEADLINE), Palette.textCelsius(tile.celsius ?: 0.0), modifier)

    private fun alert(): Color? = when (tile.kind) {
        MachineTile.Kind.CPU -> if (m.cpuThrottling) Palette.critical else null
        MachineTile.Kind.GPU -> if (m.gpuThrottling) Palette.critical else null
        MachineTile.Kind.MEMORY -> m.memory.sample.pressure.alert
        else -> null
    }

    @Composable
    private fun ColumnScope.Well(label: String, value: String?, color: Color, values: List<Double>, role: Role = Role.DETAIL) =
        WellChart(values, color, Modifier.weight(1f), label, value, valueRole = role)

    @Composable
    private fun ColumnScope.Cpu() {
        val levels = m.cpu.levels
        if (levels != null) {
            Well(levels.eLabel, m.cpu.eUsagePercent?.let(FleetReadout::percent), Palette.eCPU, history.mac { it.eUsage })
            Well(levels.pLabel, m.cpu.pUsagePercent?.let(FleetReadout::percent), Palette.pCPU, history.mac { it.pUsage })
        } else {
            Well("CPU", "load " + fixed(m.cpu.loadAvg1, 2), Palette.pCPU, history.map { it.cpu })
        }
    }

    /** Every card, as far as the tile goes. On a Mac, the chip's other engines share a row under it. */
    @Composable
    private fun ColumnScope.Gpu() {
        val apple = m.apple
        for (g in m.gpus.take(4)) {
            if (m.gpus.size > 1) {
                Well("GPU ${g.index}", FleetReadout.percent(g.utilizationPercent), Palette.gpu, history.gpuLoad(g))
            } else {
                // One size for the three readings of a Mac's tile: the one that fits the halves.
                Well(
                    "GPU", apple?.powerSample?.gpuText ?: FleetReadout.gpuPower(g), Palette.gpu, history.gpuLoad(g),
                    if (apple == null) Role.DETAIL else Role.CAPTION,
                )
            }
        }
        if (apple != null) Engines(apple)
    }

    /** Half a tile is too narrow for a name and its reading, so they stack and the row is taller for it. */
    @Composable
    private fun Engines(apple: FleetApple) {
        Row(Modifier.height((height * if (isLow) 0.31f else 0.27f).dp), Arrangement.spacedBy(Space.tight)) {
            WellChart(
                history.map { it.ane }, Palette.ane, Modifier.weight(1f), if (apple.aneActiveFraction == null) "ANE est." else "ANE",
                apple.aneActiveFraction?.let { FleetReadout.percent(it * 100) } ?: apple.powerSample.text(apple.powerSample.aneWatts),
                isStacked = true, valueRole = Role.CAPTION,
            )
            WellChart(
                history.mac { it.media }, Palette.flowOut, Modifier.weight(1f), "Media", apple.bandwidth.mediaText,
                isStacked = true, valueRole = Role.CAPTION,
            )
        }
    }

    @Composable
    private fun ColumnScope.Memory() {
        val s = m.memory.sample
        Well("RAM", share(s.used, s.total), if (m.kind == "mac") Palette.memory else Palette.eCPU, history.map { it.memory })
        val fullest = m.gpus.maxByOrNull { it.vramFraction }
        if (m.apple != null) {
            Well("BW", m.apple.bandwidth.totalText, Palette.bandwidth, history.map { it.bandwidth })
        } else if (fullest != null) {
            Well(
                if (m.gpus.size > 1) "VRAM ${fullest.index}" else "VRAM", share(fullest.vramUsedBytes, fullest.vramTotalBytes),
                Palette.vram, history.vram(fullest),
            )
        }
    }

    /** "4.9 / 63 GB", "35 / 64 GB": no more digits than leave the label its room. */
    private fun share(used: Long, total: Long): String {
        val gb = used / GIB
        return fixed(gb, if (gb < 9.95) 1 else 0) + " / " + fixed(total / GIB) + " GB"
    }

    /** A Mac's disk and, as on its card, the network over time; anything else has only its disks. */
    @Composable
    private fun ColumnScope.Storage() {
        val disks = m.disks.orEmpty()
        Column(Modifier.weight(1f), Arrangement.spacedBy(if (isLow) Space.tight else Space.row)) {
            val io = m.io
            if (io != null) {
                // A low tile keeps the height for the chart; the number above already says how full it is.
                disks.firstOrNull()?.let { DiskBar("", it, if (isLow) "" else size(it)) }
                Row(horizontalArrangement = Arrangement.spacedBy(Space.tight)) {
                    Line("↓ " + rate(io.netDownBytesPerSec), Type.mono(Role.DETAIL), Palette.flowIn, Modifier.weight(1f), minScale = 0.65f)
                    Box(Modifier.weight(1f), Alignment.CenterEnd) {
                        Line("↑ " + rate(io.netUpBytesPerSec), Type.mono(Role.DETAIL), Palette.flowOut, minScale = 0.65f)
                    }
                }
                MirroredWellChart(history.mac { it.up }, history.mac { it.down }, Palette.flowOut, Palette.flowIn, Modifier.weight(1f))
            } else {
                FittingRows(if (isLow) Space.tight else Space.row) {
                    for (disk in disks.sortedByDescending { it.usedFraction }) {
                        DiskBar(disk.mount, disk, if (disks.size == 1) size(disk) else FleetReadout.percent(disk.usedFraction * 100))
                    }
                }
            }
        }
    }

    @Composable
    private fun DiskBar(label: String, disk: FleetDisk, detail: String) =
        Bar(label, disk.usedFraction, detail, Palette.heat(disk.usedFraction))

    private fun size(disk: FleetDisk) = formatBytesOfTotal(disk.usedBytes, disk.totalBytes)
    private fun rate(bytesPerSec: Double?) = bytesPerSec?.let(::formatRate) ?: "—"

    @Composable
    private fun Lines() {
        FittingRows(Space.tight) { for (line in tile.lines) KV(line.key, line.value, line.level.color) }
    }
}
