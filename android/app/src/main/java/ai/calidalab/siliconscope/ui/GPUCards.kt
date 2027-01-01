//
//  File:      GPUCards.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  An NVIDIA box's cards in full: load and VRAM over time, what the card reports beyond them, and who is
//             using it. Counterpart of GPUCards.swift.
//  Notes:     With several cards, the chips at the top choose the one the rest describes.
//
package ai.calidalab.siliconscope.ui

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import ai.calidalab.siliconscope.fleet.FleetGPU
import ai.calidalab.siliconscope.fleet.FleetHistory
import ai.calidalab.siliconscope.fleet.FleetReadout
import ai.calidalab.siliconscope.fleet.MachineMetrics
import ai.calidalab.siliconscope.fleet.gpuLoad
import ai.calidalab.siliconscope.fleet.vram

@Composable
fun GPUCards(m: MachineMetrics, history: FleetHistory) {
    // By historyKey: the first card until one is picked, or once the picked one is gone.
    var chosen by rememberSaveable { mutableStateOf<String?>(null) }
    val gpu = m.gpus.firstOrNull { it.historyKey == chosen } ?: m.gpus.firstOrNull() ?: return
    val several = m.gpus.size > 1
    val name = if (several) "GPU ${gpu.index}" else "GPU"
    if (several) Chips(m.gpus, gpu) { chosen = it.historyKey }
    DualChart(
        "$name / VRAM",
        Series(
            "GPU",
            listOf(FleetReadout.percent(gpu.utilizationPercent), FleetReadout.gpuPower(gpu), FleetReadout.gpuTemperature(gpu)).joinToString(" · "),
            Palette.gpu, history.gpuLoad(gpu),
        ),
        Series("VRAM", FleetReadout.vram(gpu), Palette.vram, history.vram(gpu)),
    )
    if (gpu.hasExtendedDetail) {
        Card("$name Detail") { for (line in FleetReadout.gpuDetail(gpu)) KV(line.key, line.value, line.level.color) }
    }
    Card(if (several) "GPU Processes · $name" else "GPU Processes") {
        if (gpu.processes.isEmpty()) Note("nothing is using the GPU")
        else ExpandingList(gpu.processes, shown = 5) { p ->
            NamedRow(
                p.displayName,
                listOfNotNull(p.utilizationPercent?.let(FleetReadout::percent), FleetReadout.gigabytes(p.vramBytes)).joinToString("  "),
                FleetReadout.processDetail(p),
            )
        }
    }
}

@Composable
private fun Chips(gpus: List<FleetGPU>, chosen: FleetGPU, choose: (FleetGPU) -> Unit) {
    Row(Modifier.horizontalScroll(rememberScrollState()), Arrangement.spacedBy(Space.card)) {
        for (g in gpus) {
            val isChosen = g.historyKey == chosen.historyKey
            Column(
                Modifier.width(250.dp).tap { choose(g) }.semantics { selected = isChosen }.cardSurface(if (isChosen) Palette.gpu else null),
                Arrangement.spacedBy(Space.tight),
            ) {
                val style = Type.mono(Role.CAPTION)
                Row(horizontalArrangement = Arrangement.spacedBy(Space.row)) {
                    Line("GPU ${g.index}", style.copy(fontWeight = FontWeight.Bold), Palette.text)
                    Line(g.name, style, Palette.dim, Modifier.weight(1f), overflow = TextOverflow.MiddleEllipsis)
                    Line(FleetReadout.gpuTemperature(g), style, Palette.dim)
                }
                Bar("GPU", g.utilizationPercent / 100, FleetReadout.percent(g.utilizationPercent), Palette.gpu.quiet())
                Bar("VRAM", g.vramFraction, FleetReadout.vram(g), Palette.vram.quiet())
            }
        }
    }
}
