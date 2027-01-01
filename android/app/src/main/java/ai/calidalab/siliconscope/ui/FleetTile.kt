//
//  File:      FleetTile.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  One machine on the Fleet screen: its status and name, its temperature, and the two gauges that say
//             whether it is busy (FleetSummary), or why there are none. Counterpart of FleetTile.swift.
//  Notes:     Readings left over from before the app was last closed are dimmed until the machine answers again.
//
package ai.calidalab.siliconscope.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import ai.calidalab.siliconscope.fleet.FleetEntry
import ai.calidalab.siliconscope.fleet.FleetHistory
import ai.calidalab.siliconscope.fleet.FleetStatus
import ai.calidalab.siliconscope.fleet.FleetSummary
import ai.calidalab.siliconscope.fleet.fixed
import ai.calidalab.siliconscope.fleet.trace

/** Readings that are not current are dimmed. */
val FleetStatus.opacity: Float get() = if (this == FleetStatus.LIVE) 1f else 0.4f

/** [explanation] is shown in place of readings when there are none. [size] is the tile's. */
@Composable
fun FleetTile(entry: FleetEntry, history: FleetHistory, explanation: String, size: DpSize) {
    val isNarrow = size.width < 250.dp   // half the width of a phone: room for the name and one fact
    val summary = entry.metrics?.let { FleetSummary.of(it, System.currentTimeMillis()) }
    Column(Modifier.fillMaxSize().cardSurface().padding(vertical = Space.hair), Arrangement.spacedBy(Space.tight)) {
        Row(horizontalArrangement = Arrangement.spacedBy(Space.card), verticalAlignment = Alignment.CenterVertically) {
            Dot(entry.status.color, 10.dp)
            Line(entry.displayName, Type.mono(Role.HEADLINE, strong = true), Palette.text, Modifier.weight(1f), if (isNarrow) 0.7f else 1f)
            if (summary != null) Facts(summary, hasRate = !isNarrow, Modifier.alpha(entry.status.opacity))
            if (entry.status == FleetStatus.PAIRING_REQUIRED) {
                Line("Pair", Type.mono(Role.EMPHASIS, strong = true), Palette.accent)
            }
        }
        if (summary != null) {
            Row(Modifier.weight(1f).alpha(entry.status.opacity), Arrangement.spacedBy(Space.section)) {
                for (gauge in summary.gauges) {
                    Column(Modifier.weight(1f), Arrangement.spacedBy(Space.tight)) { Gauge(gauge, history, size.height) }
                }
            }
        } else {
            Box(Modifier.weight(1f).fillMaxWidth(), Alignment.CenterStart) {
                Paragraph(explanation, Type.mono(Role.BODY), Palette.dim)
            }
        }
    }
}

@Composable
private fun Facts(summary: FleetSummary, hasRate: Boolean, modifier: Modifier) {
    Row(modifier, Arrangement.spacedBy(Space.card)) {
        val style = Type.mono(Role.HEADLINE)
        if (hasRate) summary.tokensPerSec?.let { Line(fixed(it) + " tok/s", style, Palette.text) }
        summary.celsius?.let { Line(fixed(it) + "°C", style, Palette.textCelsius(it)) }
    }
}

@Composable
private fun ColumnScope.Gauge(g: FleetSummary.Gauge, history: FleetHistory, height: Dp) {
    val label = @Composable { m: Modifier -> Line(g.label, Type.mono(Role.BODY, strong = true), g.kind.color, m) }
    val number = @Composable { size: Float, m: Modifier -> BigNumber(fixed(g.percent), "%", size, m) }
    if (height > 200.dp) {
        label(Modifier)
        number(minOf(72f, height.value * 0.22f), Modifier)
    } else {
        Row(horizontalArrangement = Arrangement.spacedBy(Space.row)) {
            label(Modifier.alignByBaseline())
            number(maxOf(28f, height.value * 0.26f), Modifier.alignByBaseline())
        }
    }
    val trace = history.trace(g.kind)
    if (trace != null) WellChart(trace, g.kind.color, Modifier.weight(1f))
    else Bar("", g.percent / 100, "", Palette.heat(g.percent / 100))
}
