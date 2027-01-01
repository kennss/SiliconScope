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

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp

private val Gap = 8.dp
private val LeastHeight = 112.dp

/**
 * [isWide]: each tile holds things side by side (a machine with two gauges), so an upright phone gives it the whole
 * width for as long as the tiles stay tall enough.
 */
@Composable
fun <T> TileGrid(items: List<T>, id: (T) -> Any, isWide: Boolean, modifier: Modifier = Modifier, tile: @Composable (T, DpSize) -> Unit) {
    BoxWithConstraints(modifier) {
        if (items.isEmpty()) return@BoxWithConstraints
        val width = maxWidth
        val rows = items.chunked(columns(items.size, isWide, isLandscape = width > maxHeight))
        val share = (maxHeight - Gap * (rows.size - 1)) / rows.size
        val height = maxOf(share, LeastHeight)
        Column(if (height > share) Modifier.verticalScroll(rememberScrollState()) else Modifier, Arrangement.spacedBy(Gap)) {
            for (row in rows) {
                // A short last row shares the width among the tiles it has.
                val size = DpSize((width - Gap * (row.size - 1)) / row.size, height)
                Row(horizontalArrangement = Arrangement.spacedBy(Gap)) {
                    for (item in row) key(id(item)) { Box(Modifier.size(size)) { tile(item, size) } }
                }
            }
        }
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
