//
//  File:      DetailParts.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What the detail cards need beside the atoms: a card as tall as its content, a labelled chart, two
//             sections side by side where there is room, and a list that opens. Counterpart of DetailParts.swift.
//  Notes:     Charts cover what the app has seen since it opened, at most 120 answers.
//
package ai.calidalab.siliconscope.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.layout.Placeable
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.constrainHeight

/** A phone on its side: wide, and low. From the configuration, whose dp DesignScale doesn't change. */
val isLowScreen: Boolean
    @Suppress("ConfigurationScreenWidthHeight") @Composable @ReadOnlyComposable get() = LocalConfiguration.current.screenHeightDp < 480

/** [alert] outlines it, for a reading that wants attention. */
@Composable
fun Card(title: String, alert: Color? = null, content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxWidth().cardSurface(alert).padding(vertical = Space.tight), Arrangement.spacedBy(Space.tight)) {
        CardTitle(title)
        content()
    }
}

/** A labelled chart at its usual height. [value] is left out where a row beside the chart already says it. */
@Composable
fun Well(label: String, value: String?, color: Color, values: List<Double>, modifier: Modifier = Modifier) =
    WellChart(values, color, modifier.height(Sizes.well), label, value)

@Composable
fun Section(content: @Composable ColumnScope.() -> Unit) = Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(Space.tight), content = content)

/** The two halves of a card that holds two subjects: side by side on a phone on its side, else one above the other. */
@Composable
fun TwoSections(first: @Composable ColumnScope.() -> Unit, second: @Composable ColumnScope.() -> Unit) {
    if (isLowScreen) {
        Row(horizontalArrangement = Arrangement.spacedBy(Space.section * 2)) {
            Column(Modifier.weight(1f), Arrangement.spacedBy(Space.tight), content = first)
            Column(Modifier.weight(1f), Arrangement.spacedBy(Space.tight), content = second)
        }
    } else {
        Column(verticalArrangement = Arrangement.spacedBy(Space.card)) {
            Section(first)
            Hairline()
            Section(second)
        }
    }
}

/** The first few rows of a list, and the rest on request. */
@Composable
fun <T> ExpandingList(items: List<T>, shown: Int, openLabel: (Int) -> String = { "Show all $it" }, row: @Composable (T) -> Unit) {
    var isOpen by rememberSaveable { mutableStateOf(false) }
    Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(Space.row)) {
        for (item in if (isOpen) items else items.take(shown)) row(item)
        if (items.size > shown) {
            Line(
                if (isOpen) "Show less" else openLabel(items.size), Type.mono(Role.BODY), Palette.accent,
                Modifier.tap { isOpen = !isOpen }.padding(vertical = Space.tight),
            )
        }
    }
}

/** As many of the rows as fit whole: a line cut in half is worse than one left out. The first is always there. */
@Composable
fun FittingRows(spacing: Dp, modifier: Modifier = Modifier, rows: @Composable () -> Unit) {
    Layout(rows, modifier) { measurables, constraints ->
        val gap = spacing.roundToPx()
        val free = constraints.copy(minWidth = 0, minHeight = 0, maxHeight = Constraints.Infinity)
        val shown = mutableListOf<Placeable>()
        var height = 0
        for (measurable in measurables) {
            val row = measurable.measure(free)
            val bottom = height + (if (shown.isEmpty()) 0 else gap) + row.height
            if (shown.isNotEmpty() && bottom > constraints.maxHeight) break
            shown += row
            height = bottom
        }
        layout(constraints.maxWidth, constraints.constrainHeight(height)) {
            var y = 0
            for (row in shown) {
                row.place(0, y)
                y += row.height + gap
            }
        }
    }
}

/** A name with its readings, and a quieter line under it. */
@Composable
fun NamedRow(name: String, value: String = "", detail: String? = null, flag: String? = null, nameColor: Color = Palette.text) {
    Column(Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}, Arrangement.spacedBy(Space.hair)) {
        Row(horizontalArrangement = Arrangement.spacedBy(Space.row)) {
            Line(name, Type.mono(Role.BODY), nameColor, Modifier.weight(1f), overflow = TextOverflow.MiddleEllipsis)
            Line(value, Type.mono(Role.BODY), Palette.text)
        }
        if (detail != null || flag != null) {
            Row(horizontalArrangement = Arrangement.spacedBy(Space.row)) {
                Line(detail.orEmpty(), Type.mono(Role.CAPTION), Palette.dim, Modifier.weight(1f))
                if (flag != null) Line(flag, Type.mono(Role.CAPTION), Palette.warn)
            }
        }
    }
}

/** That a list is empty, or why something isn't shown. */
@Composable
fun Note(text: String) = Paragraph(text, Type.mono(Role.DETAIL), Palette.dim)
