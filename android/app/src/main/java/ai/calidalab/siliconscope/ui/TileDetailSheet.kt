//
//  File:      TileDetailSheet.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Everything behind one tile of a machine's dashboard, as the Mac app's cards. Counterpart of
//             TileDetailView.swift.
//  Notes:     It opens at half height, so an upright phone keeps the rest of the dashboard in view.
//
package ai.calidalab.siliconscope.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import ai.calidalab.siliconscope.FleetModel
import ai.calidalab.siliconscope.fleet.FleetHistory
import ai.calidalab.siliconscope.fleet.FleetReadout
import ai.calidalab.siliconscope.fleet.FleetState
import ai.calidalab.siliconscope.fleet.MachineMetrics
import ai.calidalab.siliconscope.fleet.MachineTile.Kind
import ai.calidalab.siliconscope.fleet.powerSample
import ai.calidalab.siliconscope.fleet.sensorGroups

@Composable
fun TileDetailSheet(fleet: FleetModel, state: FleetState, machine: String, kind: Kind, onClosed: () -> Unit) {
    val entry = state.entries.firstOrNull { it.pairingKey == machine }
    Sheet(
        entry?.displayName.orEmpty(), onClosed, Palette.bg, opensHalf = true,
        right = SheetButton("Done") { close -> close() },
    ) {
        Column(
            Modifier.verticalScroll(rememberScrollState()).padding(horizontal = Space.section).padding(bottom = Space.section)
                .navigationBarsPadding().alpha(entry?.status?.opacity?.takeIf { entry.metrics != null } ?: 1f),
            Arrangement.spacedBy(Space.card),
        ) {
            val m = entry?.metrics
            val history = state.history[machine].orEmpty()
            when {
                m == null -> if (entry != null) Paragraph(fleet.explanation(entry, state), Type.mono(Role.BODY), Palette.dim, Modifier.padding(top = Space.page))
                m.kind == "mac" -> MacCards(m, history, kind)
                else -> OtherCards(m, history, kind)
            }
        }
    }
}

@Composable
private fun MacCards(m: MachineMetrics, history: FleetHistory, kind: Kind) {
    when (kind) {
        Kind.CPU -> {
            IdentityLines(m)
            CPUCard(m, history)
            SensorsCard(m, history)
        }
        Kind.GPU -> m.gpus.firstOrNull()?.let { AcceleratorCard(m, it, history) }
        Kind.MEMORY -> MemoryBandwidthCard(m.memory, m.apple, history)
        Kind.STORAGE -> NetworkDiskCard(m.io, m.disks.orEmpty(), history)
        Kind.PROCESSES, Kind.CONTAINERS -> ProcessCard(m.processes.orEmpty())
        Kind.AI -> RuntimeCard(m)
    }
}

@Composable
private fun OtherCards(m: MachineMetrics, history: FleetHistory, kind: Kind) {
    when (kind) {
        Kind.CPU, Kind.MEMORY -> {
            if (kind == Kind.CPU) IdentityLines(m)
            HostCard(m, history)
            // Nothing for a machine that sends no temperatures: a VM, or an agent before 1.7.0.
            if (m.sensorGroups.isNotEmpty()) SensorsCard(m, history)
            if (kind == Kind.MEMORY) GPUCards(m, history)
        }
        Kind.GPU -> GPUCards(m, history)
        Kind.AI -> {
            RuntimeCard(m)
            GPUCards(m, history)
        }
        Kind.STORAGE -> StorageCard(m)
        Kind.PROCESSES, Kind.CONTAINERS -> ContainersCard(m)
    }
}

/** What the machine is, as the Mac app's headers say it; a Mac adds what it draws. */
@Composable
private fun IdentityLines(m: MachineMetrics) {
    Column(Modifier.fillMaxWidth().padding(horizontal = Space.tight), Arrangement.spacedBy(Space.hair)) {
        if (m.apple != null) {
            val (label, watts) = m.apple.powerSample.headerFigure
            Row(horizontalArrangement = Arrangement.spacedBy(Space.card)) {
                Line(m.apple.chip, Type.mono(Role.BODY), Palette.dim, Modifier.alignByBaseline(), minScale = 0.75f)
                Spacer(Modifier.weight(1f))
                if (label != null) Line(label, Type.mono(Role.DETAIL), Palette.faint, Modifier.alignByBaseline())
                Line(watts, Type.mono(Role.EMPHASIS), Palette.dim, Modifier.alignByBaseline())
            }
        }
        Paragraph(FleetReadout.hardware(m), Type.mono(Role.DETAIL), Palette.faint)
        Paragraph("${m.os} · agent ${m.agentVersion}", Type.mono(Role.DETAIL), Palette.faint)
    }
}
