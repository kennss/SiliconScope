//
//  File:      MachineScreen.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  One machine's page: its dashboard of tiles, or why there are no readings. A tile opens the cards
//             behind it. Counterpart of MachineView.swift.
//  Notes:     FleetEntry holds readings only while they may be shown, so a machine that stopped answering says so
//             here instead of leaving old numbers up. Readings from before a pause are dimmed until it answers
//             again.
//
package ai.calidalab.siliconscope.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import ai.calidalab.siliconscope.FleetModel
import ai.calidalab.siliconscope.R
import ai.calidalab.siliconscope.Sheet
import ai.calidalab.siliconscope.fleet.FleetEntry
import ai.calidalab.siliconscope.fleet.FleetState
import ai.calidalab.siliconscope.fleet.FleetStatus
import ai.calidalab.siliconscope.fleet.MachineTile
import ai.calidalab.siliconscope.fleet.powerSample
import ai.calidalab.siliconscope.ui.Role as TextRole

@Composable
fun MachineScreen(fleet: FleetModel, state: FleetState, entry: FleetEntry) {
    val m = entry.metrics
    Column(verticalArrangement = Arrangement.spacedBy(Space.card)) {
        Header(fleet, state, entry)
        if (m == null) NoReadings(fleet, state, entry) else {
            val history = state.history[entry.pairingKey].orEmpty()
            TileGrid(
                MachineTile.all(m, System.currentTimeMillis()), { it.kind.name }, isWide = false,
                Modifier.weight(1f).alpha(entry.status.opacity),
            ) { tile, size ->
                Box(Modifier.tap { fleet.sheet = Sheet.Detail(entry.pairingKey, tile.kind) }) { DashboardTile(tile, m, history, size) }
            }
        }
    }
}

@Composable
private fun Header(fleet: FleetModel, state: FleetState, entry: FleetEntry) {
    val menus = LocalMenus.current
    val anchor = remember { Anchor() }
    val isLow = isLowScreen
    Row(horizontalArrangement = Arrangement.spacedBy(Space.card), verticalAlignment = Alignment.CenterVertically) {
        HeaderIcon(R.drawable.ic_grid, "Fleet") { fleet.page = FleetModel.FLEET_PAGE }
        Dot(entry.status.color, 10.dp)
        Line(
            entry.displayName, Type.mono(TextRole.HEADLINE, strong = true), Palette.text,
            Modifier.weight(1f).semantics { heading() }, minScale = 0.6f,
        )
        if (state.entries.size > 1) PageDots(state.entries, entry)
        val power = @Composable {
            entry.metrics?.apple?.powerSample?.headerFigure?.let { (_, watts) ->
                Line(watts, Type.mono(if (isLow) TextRole.EMPHASIS else TextRole.DETAIL), Palette.text)
            }
        }
        val battery = @Composable { entry.metrics?.battery?.let { BatteryLabel(it) } }
        // What the Mac app's header has side by side. Upright, a phone has no room for that.
        if (isLow) Row(horizontalArrangement = Arrangement.spacedBy(Space.section), verticalAlignment = Alignment.CenterVertically) { power(); battery() }
        else Column(horizontalAlignment = Alignment.End) { power(); battery() }
        HeaderIcon(R.drawable.ic_more, "Machine options", Modifier.anchor(anchor)) {
            menus.show(anchor.coordinates, screenOptions(fleet) + MenuItem.Divider + machineActions(fleet, entry))
        }
    }
}

/** Every machine's status, in the order of the pages, with this page's ringed: one that stopped answering shows here too. */
@Composable
private fun PageDots(entries: List<FleetEntry>, current: FleetEntry) {
    Row(Modifier.clearAndSetSemantics {}) {
        for (e in entries) {
            val ring = if (e.pairingKey == current.pairingKey) Palette.dim else Color.Transparent
            Box(Modifier.size(12.dp).border(1.dp, ring, CircleShape), Alignment.Center) { Dot(e.status.color, 6.dp) }
        }
    }
}

@Composable
private fun NoReadings(fleet: FleetModel, state: FleetState, entry: FleetEntry) {
    Column(
        Modifier.fillMaxSize().padding(horizontal = Space.page),
        Arrangement.spacedBy(Space.section, Alignment.CenterVertically), Alignment.CenterHorizontally,
    ) {
        val style = Type.mono(TextRole.EMPHASIS)
        if (entry.pairingKey in state.waitingForTailscale) {
            Paragraph("Tailscale is off, so this machine can't be reached.", style, Palette.text, align = TextAlign.Center)
        }
        Paragraph(fleet.explanation(entry, state), style, Palette.dim, align = TextAlign.Center)
        if (entry.status == FleetStatus.PAIRING_REQUIRED) {
            Box(
                Modifier.clip(CircleShape).background(Palette.accent).tap { fleet.sheet = Sheet.Pair(entry) }
                    .semantics { role = Role.Button }.padding(horizontal = 18.dp, vertical = 9.dp),
            ) { Line("Pair", Type.system(17f, FontWeight.SemiBold), Color.White) }
        }
    }
}
