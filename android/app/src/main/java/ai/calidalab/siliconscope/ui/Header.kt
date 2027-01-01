//
//  File:      Header.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What the headers of the pages share: a button with room for a finger around its small glyph, and the
//             menus behind it. Counterpart of HeaderIcon, ScreenOptions and MachineActions in FleetView.swift and
//             MachineView.swift.
//  Notes:     The menus are data (MenuItem), drawn by Menu.kt.
//
package ai.calidalab.siliconscope.ui

import androidx.annotation.DrawableRes
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import ai.calidalab.siliconscope.FleetModel
import ai.calidalab.siliconscope.R
import ai.calidalab.siliconscope.Sheet
import ai.calidalab.siliconscope.fleet.FleetEntry
import ai.calidalab.siliconscope.fleet.FleetStatus

@Composable
fun HeaderIcon(@DrawableRes icon: Int, label: String, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Box(
        modifier.size(44.dp, 40.dp).tap(onClick = onClick).semantics { role = Role.Button; contentDescription = label },
        Alignment.Center,
    ) { Icon(icon, Palette.dim, 22.dp) }
}

/** The part of every page's menu that is about this phone rather than a machine. */
fun screenOptions(fleet: FleetModel): List<MenuItem> = buildList {
    add(MenuItem.Entry("Keep screen on", R.drawable.ic_sun, isOn = fleet.keepsScreenOn) { fleet.keepsScreenOn = !fleet.keepsScreenOn })
    add(MenuItem.Divider)
    for (seconds in FleetModel.REFRESH_CHOICES) {
        add(MenuItem.Entry("Refresh every $seconds s", isOn = fleet.refreshSeconds == seconds) { fleet.refreshSeconds = seconds })
    }
}

/** What can be done to a machine: from its tile's long press and from its page. */
fun machineActions(fleet: FleetModel, entry: FleetEntry): List<MenuItem> = listOf(
    MenuItem.Entry("Rename", R.drawable.ic_edit) { fleet.sheet = Sheet.Rename(entry) },
    if (entry.status == FleetStatus.PAIRING_REQUIRED) {
        MenuItem.Entry("Pair", R.drawable.ic_lock_open) { fleet.sheet = Sheet.Pair(entry) }
    } else {
        MenuItem.Entry("Forget pairing", R.drawable.ic_lock_slash, isDestructive = true) { fleet.poller.unpair(entry.pairingKey) }
    },
    MenuItem.Entry("Remove machine", R.drawable.ic_trash, isDestructive = true) { fleet.poller.remove(entry.pairingKey) },
)
