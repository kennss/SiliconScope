//
//  File:      SharedCards.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The cards more than one kind of machine has: CPU and RAM, sensors, storage, containers, and its AI
//             runtimes. Counterpart of SharedCards.swift.
//  Notes:     A card draws nothing when the machine does not report its subject (null), which is not the same as
//             reporting that there is none (empty).
//
package ai.calidalab.siliconscope.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import ai.calidalab.siliconscope.R
import ai.calidalab.siliconscope.fleet.FleetAIRuntime
import ai.calidalab.siliconscope.fleet.FleetDisk
import ai.calidalab.siliconscope.fleet.FleetHistory
import ai.calidalab.siliconscope.fleet.FleetOllama
import ai.calidalab.siliconscope.fleet.FleetReadout
import ai.calidalab.siliconscope.fleet.FleetSensor
import ai.calidalab.siliconscope.fleet.FleetSummary
import ai.calidalab.siliconscope.fleet.FleetTokenRate
import ai.calidalab.siliconscope.fleet.MachineMetrics
import ai.calidalab.siliconscope.fleet.SensorGroup
import ai.calidalab.siliconscope.fleet.ThermalPressure
import ai.calidalab.siliconscope.fleet.ageMs
import ai.calidalab.siliconscope.fleet.detail
import ai.calidalab.siliconscope.fleet.fans
import ai.calidalab.siliconscope.fleet.fansText
import ai.calidalab.siliconscope.fleet.fixed
import ai.calidalab.siliconscope.fleet.formatBytesOfTotal
import ai.calidalab.siliconscope.fleet.hasRestarted
import ai.calidalab.siliconscope.fleet.note
import ai.calidalab.siliconscope.fleet.pressure
import ai.calidalab.siliconscope.fleet.restartedFirst
import ai.calidalab.siliconscope.fleet.running
import ai.calidalab.siliconscope.fleet.sensorGroups
import ai.calidalab.siliconscope.fleet.sensorMax
import ai.calidalab.siliconscope.fleet.sourceLabel

class Series(val label: String, val value: String, val color: Color, val values: List<Double>)

/** Two readings over time under a caption that names both, in the colours of their bars. */
@Composable
fun DualChart(title: String, first: Series, second: Series) = Card(title) {
    for (s in listOf(first, second)) {
        Line(
            buildAnnotatedString {
                withStyle(SpanStyle(s.color, fontWeight = FontWeight.Bold)) { append(s.label + " ") }
                append(s.value)
            },
            Type.mono(Role.DETAIL).copy(color = Palette.dim), minScale = 0.75f,
        )
    }
    for (s in listOf(first, second)) WellChart(s.values, s.color, Modifier.height(Sizes.well))
}

/** CPU and memory of a machine whose cores are all alike. A Mac has its own cards. */
@Composable
fun HostCard(m: MachineMetrics, history: FleetHistory) = DualChart(
    "CPU / RAM",
    Series("CPU", FleetReadout.cpu(m), Palette.pCPU, history.map { it.cpu }),
    Series("RAM", FleetReadout.ram(m), Palette.eCPU, history.map { it.memory }),
)

/** The temperature a sensor chart's full height stands for, °C. One for every group, so a taller bar is a hotter group. */
private const val HOT_CELSIUS = 100.0

/** How warm it runs: a Mac's thermal state and fans, and each group of sensors over time, which opens to its sensors. */
@Composable
fun SensorsCard(m: MachineMetrics, history: FleetHistory) {
    val groups = m.sensorGroups
    Card("Sensors") {
        // Only a Mac says either.
        if (m.pressure != ThermalPressure.UNKNOWN || !m.fans.isNullOrEmpty()) {
            Row(horizontalArrangement = Arrangement.spacedBy(Space.page)) {
                LabelledReading("Thermal", m.pressure.label, m.pressure.color)
                LabelledReading("Fans", m.fansText, Palette.text)
            }
            Hairline()
        }
        if (groups.isEmpty()) Note("no sensor readings")
        for (group in groups) {
            var isOpen by rememberSaveable(group.category) { mutableStateOf(false) }
            SensorGroupRow(group, isOpen) { isOpen = !isOpen }
            WellChart(history.sensorMax(group.category).map { it / HOT_CELSIUS }, group.category.color, Modifier.height(Sizes.sparkline))
            if (isOpen) Sensors(group.sensors)
        }
    }
}

@Composable
private fun LabelledReading(key: String, value: String, color: Color) {
    Row(Modifier.semantics(mergeDescendants = true) {}, Arrangement.spacedBy(Space.row)) {
        Line(key, Type.mono(Role.BODY), Palette.dim)
        Line(value, Type.mono(Role.BODY, strong = true), color, minScale = 0.75f)
    }
}

@Composable
private fun SensorGroupRow(group: SensorGroup, isOpen: Boolean, toggle: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().tap("show or hide this group's sensors", onClick = toggle)
            .semantics { stateDescription = if (isOpen) "Expanded" else "Collapsed" }.padding(top = Space.tight),
        Arrangement.spacedBy(Space.row), Alignment.CenterVertically,
    ) {
        Icon(if (isOpen) R.drawable.ic_chevron_down else R.drawable.ic_chevron_right, Palette.dim, Sizes.iconLarge)
        Spacer(Modifier.size(Sizes.swatch).background(group.category.color, RoundedCornerShape(Radius.swatch)))
        Line(group.category.label, Type.mono(Role.BODY, strong = true), Palette.text)
        Line("(${group.sensors.size})", Type.mono(Role.DETAIL), Palette.faint)
        Box(Modifier.weight(1f), Alignment.CenterEnd) {
            Line(
                "avg ${fixed(group.average)}°C · max ${fixed(group.maximum)}°C", Type.mono(Role.DETAIL),
                Palette.heatCelsius(group.maximum), minScale = 0.75f,
            )
        }
    }
}

/** As many columns of at least 150 dp as fit. */
@Composable
private fun Sensors(sensors: List<FleetSensor>) {
    BoxWithConstraints {
        val gap = Space.section
        val columns = ((maxWidth + gap) / (150.dp + gap)).toInt().coerceAtLeast(1)
        Column(verticalArrangement = Arrangement.spacedBy(Space.tight)) {
            for (row in sensors.chunked(columns)) {
                Row(horizontalArrangement = Arrangement.spacedBy(gap)) {
                    for (sensor in row) {
                        Row(Modifier.weight(1f).semantics(mergeDescendants = true) {}, Arrangement.spacedBy(Space.row)) {
                            Line(sensor.name, Type.mono(Role.DETAIL), Palette.dim, Modifier.weight(1f), minScale = 0.75f)
                            Line(fixed(sensor.celsius) + "°C", Type.mono(Role.DETAIL, strong = true), Palette.heatCelsius(sensor.celsius))
                        }
                    }
                    repeat(columns - row.size) { Spacer(Modifier.weight(1f)) }
                }
            }
        }
    }
}

@Composable
fun StorageCard(m: MachineMetrics) {
    if (!m.disks.isNullOrEmpty()) Card("Storage") { DiskBars(m.disks) }
}

/** A disk has no colour of its own: how full it is, is the reading. [onlyLabel]: what to call a machine's only disk. */
@Composable
fun DiskBars(disks: List<FleetDisk>, onlyLabel: String? = null) {
    for (disk in disks) {
        val label = if (disks.size == 1 && onlyLabel != null) onlyLabel else disk.mount
        Bar(label, disk.usedFraction, formatBytesOfTotal(disk.usedBytes, disk.totalBytes), Palette.heat(disk.usedFraction))
    }
}

/** Running containers, the ones Docker had to bring back first. */
@Composable
fun ContainersCard(m: MachineMetrics) {
    val containers = m.containers ?: return
    Card("Containers") {
        if (containers.isEmpty()) Note("none running")
        else ExpandingList(containers.restartedFirst, shown = 5) { c ->
            NamedRow(c.name, detail = c.status, flag = if (c.hasRestarted) "restarted ${c.restartCount}×" else null)
        }
    }
}

/** The models a machine serves and how fast: the last decode rate with its age, ComfyUI's queue, a Mac's runtime, Ollama. */
@Composable
fun RuntimeCard(m: MachineMetrics) {
    val rate = m.llm?.rate
    val ollama = m.llm?.ollama?.takeIf { it.running }
    Card("AI Runtime") {
        if (rate == null && m.comfyui == null && ollama == null && m.aiRuntime == null) Note("not reported by this machine")
        if (rate != null) RateRows(rate)
        m.comfyui?.let { KV("ComfyUI" + (it.version?.let { v -> " $v" } ?: ""), FleetReadout.comfyUIQueue(it)) }
        if (m.aiRuntime != null) RuntimeRows(m.aiRuntime)
        if (ollama != null) OllamaRows(ollama)
    }
}

/** The rate and its age are one fact: without the age, a rate from an hour ago reads as live. */
@Composable
private fun RateRows(r: FleetTokenRate) {
    val age = r.ageMs(System.currentTimeMillis())
    val style = Type.mono(Role.DETAIL)
    Column(verticalArrangement = Arrangement.spacedBy(Space.hair)) {
        Row(horizontalArrangement = Arrangement.spacedBy(Space.row)) {
            val color = if (age < FleetSummary.FRESH_RATE_MS) Palette.text else Palette.dim
            Line(fixed(r.tokensPerSec, 1), Type.mono(Role.EMPHASIS, strong = true), color, Modifier.alignByBaseline())
            Line("tok/s", style, Palette.dim, Modifier.alignByBaseline())
            Spacer(Modifier.weight(1f))
            Line(FleetReadout.age(age), style, Palette.dim, Modifier.alignByBaseline())
        }
        val firstToken = r.ttftSec?.takeIf { it > 0 }?.let { "first token ${fixed(it, 2)}s" }
        Paragraph(listOfNotNull(r.sourceLabel, r.model, firstToken).joinToString(" · "), style, Palette.dim)
    }
}

/** The runtime holding the most memory, and what it has loaded. */
@Composable
private fun RuntimeRows(runtime: FleetAIRuntime) {
    val first = runtime.running.firstOrNull()
    Row(horizontalArrangement = Arrangement.spacedBy(Space.card), verticalAlignment = Alignment.CenterVertically) {
        if (first == null) {
            Icon(R.drawable.ic_brain, Palette.faint, Sizes.iconLarge * 1.3f)
            Line("No local AI runtime detected", Type.mono(Role.EMPHASIS), Palette.dim, minScale = 0.75f)
        } else {
            Icon(first.kind.icon, first.kind.color, Sizes.iconLarge * 1.3f)
            Line(first.kind.label, Type.mono(Role.HEADLINE, strong = true), Palette.text)
            Line(
                "RAM ${FleetReadout.gigabytes(first.memoryBytes)} · CPU ${FleetReadout.percent(first.cpuPercent)}",
                Type.mono(Role.DETAIL), Palette.dim, minScale = 0.75f,
            )
        }
    }
    if (first == null) return
    val api = runtime.api
    if (api?.status != "ok" || api.models.isEmpty()) return Note(runtime.note(first.kind))
    api.models.forEachIndexed { i, model ->
        NamedRow(model.name, if (i == 0) api.tokensPerSec?.let { fixed(it) + " tok/s" }.orEmpty() else "", model.detail)
    }
}

@Composable
private fun OllamaRows(o: FleetOllama) {
    val loaded = o.loaded.map { it.name }.toSet()
    KV("Ollama", if (loaded.isEmpty()) "no model loaded" else "${o.loaded.size} loaded", if (loaded.isEmpty()) Palette.dim else Palette.text)
    val (first, rest) = o.models.partition { it.name in loaded }
    ExpandingList(first + rest, shown = loaded.size, openLabel = { "Show all $it models" }) { model ->
        val isLoaded = model.name in loaded
        Row(
            Modifier.semantics(mergeDescendants = true) { if (isLoaded) stateDescription = "loaded" },
            Arrangement.spacedBy(Space.row), Alignment.CenterVertically,
        ) {
            Dot(if (isLoaded) Palette.green else Palette.faint, Sizes.dot)
            NamedRow(model.name, FleetReadout.gigabytes(model.sizeBytes), nameColor = if (isLoaded) Palette.green else Palette.text)
        }
    }
}
