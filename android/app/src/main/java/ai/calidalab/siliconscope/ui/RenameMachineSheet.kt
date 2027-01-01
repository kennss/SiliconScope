//
//  File:      RenameMachineSheet.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Gives a machine a name of the user's own in this list. Counterpart of RenameMachineView.swift.
//  Notes:     Only the label changes, never the pairing key, so the token and the pinned certificate stay.
//
package ai.calidalab.siliconscope.ui

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import ai.calidalab.siliconscope.fleet.FleetEntry
import ai.calidalab.siliconscope.fleet.FleetPoller

@Composable
fun RenameMachineSheet(poller: FleetPoller, entry: FleetEntry, onClosed: () -> Unit) {
    var name by remember { mutableStateOf(entry.displayName) }
    Sheet(
        "Rename machine", onClosed, Palette.sheet,
        left = SheetButton("Cancel") { close -> close() },
        right = SheetButton("Save", isStrong = true) { close -> poller.rename(entry.pairingKey, name); close() },
    ) {
        Column(Modifier.padding(horizontal = 16.dp).padding(top = 6.dp)) {
            FormSection(
                footer = "A name for this phone's own list. Leave it empty to go back to the name the machine reports.",
                rows = arrayOf({ FormField("Name", name, { name = it }, isMono = false) }),
            )
        }
    }
}
