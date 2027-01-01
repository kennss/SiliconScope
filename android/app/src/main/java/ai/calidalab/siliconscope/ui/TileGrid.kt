//
//  File:      TileGrid.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Lays tiles out to fill the screen, upright or on its side, and the number they lead with. Counterpart
//             of TileGrid.swift.
//  Notes:     A phone on a stand is read from across a desk, so the numbers take their size from the tile, not from
//             the phone's text size. Only when tiles would become too low to read does the grid scroll.
//
package ai.calidalab.siliconscope.ui

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpOffset
import androidx.compose.ui.unit.DpRect
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.size
import androidx.compose.ui.unit.sp

private val Gap = 8.dp
private val LeastHeight = 112.dp

/**
 * [isWide]: each tile holds things side by side (a machine with two gauges), so an upright phone gives it the whole
 * width for as long as the tiles stay tall enough. With [arranging], a held tile can be dragged to another place.
 */
@Composable
fun <T> TileGrid(
    items: List<T>, id: (T) -> String, isWide: Boolean, modifier: Modifier = Modifier, arranging: Arranging? = null,
    tile: @Composable (T, DpSize) -> Unit,
) {
    BoxWithConstraints(modifier) {
        if (items.isEmpty()) return@BoxWithConstraints
        val slots = slots(items.size, isWide, maxWidth, maxHeight)
        val scroll = rememberScrollState()
        val ids = items.map(id)
        val order = arranging?.orderOf(ids) ?: ids
        if (arranging != null) {
            val edges = with(LocalDensity.current) { slots.map { Rect(it.left.toPx(), it.top.toPx(), it.right.toPx(), it.bottom.toPx()) } }
            SideEffect { arranging.laidOut(ids, edges, scroll) }
            ScrollAtEdges(arranging, constraints.maxHeight.toFloat())
        }
        Box((if (arranging != null) Modifier.arranges(arranging) else Modifier).fillMaxSize().verticalScroll(scroll)) {
            Box(Modifier.fillMaxWidth().height(slots.last().bottom)) {
                // Composed in the order of the list and only placed in the order of the drag, so a dragged tile stays the same one.
                for (item in items) key(id(item)) {
                    val slot = slots[order.indexOf(id(item))]
                    Box(Modifier.placed(id(item), slot, arranging).size(slot.size)) { tile(item, slot.size) }
                }
            }
        }
    }
}

/** Where each tile goes, in order: rows that fill [height], but no lower than can be read. */
internal fun slots(tiles: Int, isWide: Boolean, width: Dp, height: Dp): List<DpRect> {
    val columns = columns(tiles, isWide, isLandscape = width > height)
    val rows = (tiles + columns - 1) / columns
    val tall = maxOf((height - Gap * (rows - 1)) / rows, LeastHeight)
    return List(tiles) { i ->
        // A short last row shares the width among the tiles it has.
        val inRow = minOf(columns, tiles - i / columns * columns)
        val wide = (width - Gap * (inRow - 1)) / inRow
        DpRect(DpOffset((wide + Gap) * (i % columns), (tall + Gap) * (i / columns)), DpSize(wide, tall))
    }
}

internal fun columns(tiles: Int, isWide: Boolean, isLandscape: Boolean): Int = when {
    isLandscape -> if (tiles == 4) 2 else tiles.coerceIn(1, 3)
    else -> if (tiles <= (if (isWide) 5 else 3)) 1 else 2
}

/** A gauge's number with its unit, [size] dp high where there is room. Signs follow the number; a word stands apart. */
@Composable
fun BigNumber(value: String, unit: String, size: Float, modifier: Modifier = Modifier, color: Color = Palette.text) = Line(
    buildAnnotatedString {
        append(value)
        withStyle(SpanStyle(Palette.dim, 0.5.em, FontWeight.Medium)) { append(if (unit in setOf("", "%", "°C")) unit else " $unit") }
    },
    Type.mono(size.sp, FontWeight.SemiBold).copy(color = color), modifier, minScale = 0.5f,
)
