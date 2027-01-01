//
//  File:      FleetScreen.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The first page: every machine as a tile, all on one screen, in the order of their names or the one
//             the user gave them, whatever their state, so a machine is always found in the same place. Counterpart
//             of FleetView.swift, which has no order of the user's own.
//  Notes:     Problems with this phone rather than a machine (no Tailscale, no local-network permission) are said
//             once, above the tiles.
//
package ai.calidalab.siliconscope.ui

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import ai.calidalab.siliconscope.FleetModel
import ai.calidalab.siliconscope.R
import ai.calidalab.siliconscope.Sheet
import ai.calidalab.siliconscope.fleet.FleetEntry
import ai.calidalab.siliconscope.fleet.FleetState
import ai.calidalab.siliconscope.fleet.FleetStatus
import ai.calidalab.siliconscope.ui.Role as TextRole

@Composable
fun FleetScreen(fleet: FleetModel, state: FleetState) {
    val context = LocalContext.current
    val menus = LocalMenus.current
    val arranging = remember(fleet, menus) { Arranging(onLift = menus::close, onArranged = fleet.poller::arrange) }
    Column(verticalArrangement = Arrangement.spacedBy(Space.card)) {
        Header(fleet, state)
        if (state.localNetworkBlocked && !fleet.isAskingForLocalNetwork) {
            Notice("Local network access is off, so machines at home can't be found.", "Open Settings") { openSettings(context) }
        }
        if (state.waitingForTailscale.isNotEmpty()) {
            Notice("Tailscale is off, so machines away from this network can't be reached.")
        }
        if (state.entries.isEmpty()) EmptyList() else {
            TileGrid(state.entries, { it.pairingKey }, isWide = true, Modifier.weight(1f), arranging) { entry, size ->
                PressableTile(fleet, entry, state.entries, arranging) { FleetTile(entry, state.history[entry.pairingKey].orEmpty(), fleet.explanation(entry, state), size) }
            }
        }
    }
}

/** A tap opens the machine, a long press its menu, and moving on from there drags the tile to another place. */
@Composable
private fun PressableTile(
    fleet: FleetModel, entry: FleetEntry, all: List<FleetEntry>, arranging: Arranging, tile: @Composable () -> Unit,
) {
    val menus = LocalMenus.current
    val haptics = LocalHapticFeedback.current
    val anchor = remember { Anchor() }
    Box(
        Modifier.anchor(anchor).tap(
            onLongClick = {
                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                arranging.hold(entry.pairingKey)
                menus.show(anchor.coordinates, machineActions(fleet, entry), lifted = tile)
            },
            dims = arranging.dragged != entry.pairingKey,   // it is carried, not pressed
        ) {
            // A machine that needs its token has nothing else to show, so its tile goes straight to pairing.
            if (entry.status == FleetStatus.PAIRING_REQUIRED) fleet.sheet = Sheet.Pair(entry) else fleet.page = entry.pairingKey
        }.semantics { customActions = moves(fleet, entry, all) },
    ) { tile() }
}

/** Dragging, for someone who uses the phone by ear. */
private fun moves(fleet: FleetModel, entry: FleetEntry, all: List<FleetEntry>): List<CustomAccessibilityAction> {
    val names = all.map { it.pairingKey }
    val place = names.indexOf(entry.pairingKey)
    fun move(label: String, to: Int) =
        if (to in names.indices) CustomAccessibilityAction(label) { fleet.poller.arrange(names.moved(entry.pairingKey, to)); true } else null
    return listOfNotNull(move("Move earlier", place - 1), move("Move later", place + 1))
}

@Composable
private fun Header(fleet: FleetModel, state: FleetState) {
    val menus = LocalMenus.current
    val anchor = remember { Anchor() }
    Row(horizontalArrangement = Arrangement.spacedBy(Space.section), verticalAlignment = Alignment.CenterVertically) {
        Line("Fleet", Type.mono(TextRole.HEADLINE, strong = true), Palette.text, Modifier.weight(1f).semantics { heading() })
        HeaderIcon(R.drawable.ic_add, "Add machine") { fleet.sheet = Sheet.Add(null) }
        HeaderIcon(R.drawable.ic_more, "Options", Modifier.anchor(anchor)) {
            menus.show(anchor.coordinates, screenOptions(fleet) + removedMachines(fleet, state.hidden))
        }
    }
}

/** Removing a machine found on the network only hides it, so the way back is on the same screen. */
private fun removedMachines(fleet: FleetModel, hidden: List<String>): List<MenuItem> =
    if (hidden.isEmpty()) emptyList()
    else listOf(MenuItem.Divider, MenuItem.Heading("Removed")) + hidden.map { MenuItem.Entry("Show $it") { fleet.poller.restore(it) } }

/** Everyone sees this first, so it says the whole way in. */
@Composable
private fun EmptyList() {
    val links = LocalUriHandler.current
    Column(Modifier.verticalScroll(rememberScrollState()).padding(14.dp), Arrangement.spacedBy(12.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            CircularProgressIndicator(Modifier.size(18.dp), Palette.dim, 2.dp)
            Paragraph("Looking for machines on this network…", Type.system(15f), Palette.text)
        }
        Paragraph(
            "On a Mac, open SiliconScope's Settings, turn on Share this Mac to Fleet and click Show QR Code, then scan it with +. " +
                "On a Linux machine, run the agent installer and open the pairing link it prints, or paste it with +.",
            Type.system(15f), Palette.dim,
        )
        Paragraph(
            "How to add a machine", Type.system(15f), Palette.accent,
            Modifier.tap { links.openUri("https://github.com/kennss/SiliconScope/blob/main/docs/fleet.md") }.semantics { role = Role.Button },
        )
    }
}

/** Something about this phone that keeps machines out of reach, with what to do about it. */
@Composable
private fun Notice(text: String, action: String? = null, perform: () -> Unit = {}) {
    Column(
        Modifier.fillMaxWidth().background(Palette.warn.copy(alpha = 0.16f), RoundedCornerShape(Radius.card)).padding(Space.card),
        Arrangement.spacedBy(6.dp),
    ) {
        Paragraph(text, Type.system(13f), Palette.text)
        if (action != null) Paragraph(action, Type.system(13f), Palette.accent, Modifier.tap(onClick = perform).semantics { role = Role.Button })
    }
}

fun openSettings(context: Context) =
    context.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", context.packageName, null)))
