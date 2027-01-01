//
//  File:      BarChart.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The bar charts: one series in its own recessed well, or two rates around one baseline. Counterpart of
//             BarChart.swift.
//  Notes:     One bar is one sample, on a fixed pitch and on whole pixels: a wider chart shows more of the past,
//             not fatter bars.
//             A gap (NaN) draws nothing, a measured zero one pixel, so "zero" and "not measured" can be told apart.
//
package ai.calidalab.siliconscope.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Paint
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import ai.calidalab.siliconscope.fleet.formatRate
import ai.calidalab.siliconscope.fleet.peak
import kotlin.math.abs
import kotlin.math.roundToInt

/** The recessed box a chart sits in. Guides are left out of one too low for them to be more than texture. */
@Composable
private fun Modifier.well(guides: Boolean): Modifier {
    val shape = RoundedCornerShape(Radius.well)
    return clip(shape).background(Palette.bg.copy(alpha = 0.7f)).border(0.5.dp, Palette.border, shape).drawBehind {
        if (guides && size.height >= 30.dp.toPx()) {
            for (k in 1..3) {
                val y = (size.height * k / 4).roundToInt().toFloat()
                drawLine(Color.White.copy(alpha = 0.05f), Offset(0f, y), Offset(size.width, y), 0.5.dp.toPx())
            }
        }
    }
}

/** A bar and the gap after it, in whole pixels. */
private class Pitch(density: Density) {
    val bar = with(density) { 3.dp.toPx() }.roundToInt().coerceAtLeast(1)
    val step = bar + with(density) { 1.dp.toPx() }.roundToInt().coerceAtLeast(1)

    /** How many samples a chart this wide shows. A printed peak must be taken over exactly these. */
    fun fitting(width: Float): Int = ((width + step - bar) / step).toInt().coerceAtLeast(0)
}

/** Where the bars stand: on the bottom edge, or on the middle line, rising from it or hanging. */
private enum class Side { FULL, UPPER, LOWER }

/** The newest at the right edge. [top] is the value that fills the height. */
private fun DrawScope.bars(values: List<Double>, top: Double, side: Side, color: Color) {
    if (top <= 0 || size.width <= 0 || size.height <= 0) return
    val pitch = Pitch(this)
    val middle = (size.height / 2).roundToInt().toFloat()
    val base = if (side == Side.FULL) size.height else middle
    val extent = when (side) {
        Side.FULL -> -size.height
        Side.UPPER -> -(middle - 1)
        Side.LOWER -> size.height - middle - 1
    }
    // One gradient over the whole extent: a bar's tip is as strong as its height has earned.
    val paint = Paint()
    Brush.verticalGradient(
        listOf(color.quiet().copy(alpha = 0.35f), color.copy(alpha = 0.95f)),
        startY = if (side == Side.FULL) size.height else size.height / 2,
        endY = if (side == Side.LOWER) size.height else 0f,
    ).applyTo(size, paint, 1f)
    drawIntoCanvas { canvas ->
        values.takeLast(pitch.fitting(size.width)).asReversed().forEachIndexed { k, v ->
            if (!v.isFinite()) return@forEachIndexed
            val x = (size.width - pitch.bar - k * pitch.step).roundToInt().toFloat()
            val height = ((v / top).coerceIn(0.0, 1.0) * abs(extent)).roundToInt().coerceAtLeast(1)
            val y = if (extent < 0) base - height else base
            canvas.drawRect(Rect(Offset(x, y), Size(pitch.bar.toFloat(), height.toFloat())), paint)
        }
    }
}

/**
 * One series on 0…1. Its label and [value] have a strip of their own at the top, so a reading at 100% doesn't run
 * under them. [isStacked]: the value under the label, for a well too narrow for both.
 */
@Composable
fun WellChart(
    values: List<Double>, color: Color, modifier: Modifier = Modifier, label: String? = null, value: String? = null,
    isStacked: Boolean = false, valueRole: Role = Role.DETAIL,
) {
    Column(modifier.fillMaxWidth().well(guides = true)) {
        if (label != null) {
            val name = @Composable { m: Modifier -> Line(label, Type.mono(Role.CAPTION, strong = true), color, m, minScale = 0.8f) }
            val reading = @Composable { if (value != null) Line(value, Type.mono(valueRole), Palette.text, minScale = 0.7f) }
            if (isStacked) {
                Column(Modifier.padding(start = Space.tight, top = Space.hair)) { name(Modifier); reading() }
            } else {
                Row(
                    Modifier.padding(horizontal = Space.tight).padding(top = Space.hair),
                    Arrangement.spacedBy(Space.tight), Alignment.CenterVertically,
                ) { name(Modifier.weight(1f)); reading() }
            }
        }
        Spacer(Modifier.fillMaxWidth().weight(1f).drawBehind { bars(values, 1.0, Side.FULL, color) })
    }
}

/**
 * Two rates around one baseline, each on 0…its own peak. Upload and download differ by orders of magnitude, so one
 * axis would flatten one of them; two stay honest because each peak is printed.
 */
@Composable
fun MirroredWellChart(up: List<Double>, down: List<Double>, upColor: Color, downColor: Color, modifier: Modifier = Modifier) {
    BoxWithConstraints(modifier.fillMaxWidth()) {
        val shown = with(LocalDensity.current) { Pitch(this).fitting(maxWidth.toPx()) }
        val upPeak = up.takeLast(shown).peak()
        val downPeak = down.takeLast(shown).peak()
        Column(Modifier.fillMaxSize(), Arrangement.spacedBy(Space.hair)) {
            Line(
                buildAnnotatedString {
                    append("peak ")
                    withStyle(SpanStyle(upColor.copy(alpha = 0.85f))) { append("↑ " + formatRate(upPeak) + " ") }
                    withStyle(SpanStyle(downColor.copy(alpha = 0.85f))) { append("↓ " + formatRate(downPeak)) }
                },
                Type.mono(Role.CAPTION).copy(color = Palette.faint), minScale = 0.65f,
            )
            Box(
                Modifier.fillMaxWidth().weight(1f).well(guides = false).drawBehind {
                    val middle = (size.height / 2).roundToInt().toFloat()
                    drawRect(Color.White.copy(alpha = 0.10f), Offset(0f, middle), Size(size.width, 1f))
                    bars(up, upPeak, Side.UPPER, upColor)
                    bars(down, downPeak, Side.LOWER, downColor)
                },
            )
        }
    }
}
