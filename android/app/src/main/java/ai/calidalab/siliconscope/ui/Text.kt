//
//  File:      Text.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Text that fits: one line that shrinks before it is cut, and a paragraph that wraps.
//  Notes:     A reading cut short is a different reading, so a Line first gets smaller, down to minScale, as
//             SwiftUI's minimumScaleFactor does. It keeps the height and the baseline of its full size, so a row of
//             tiles stays level.
//
package ai.calidalab.siliconscope.ui

import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.Composable
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.neverEqualPolicy
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.FirstBaseline
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.text
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.constrainHeight
import androidx.compose.ui.unit.constrainWidth
import kotlin.math.roundToInt

private class Fitted(val layout: TextLayoutResult, val top: Float)

@Composable
fun Line(
    text: String, style: TextStyle, color: Color, modifier: Modifier = Modifier,
    minScale: Float = 1f, overflow: TextOverflow = TextOverflow.Ellipsis,
) = Line(AnnotatedString(text), style.copy(color = color), modifier, minScale, overflow)

@Composable
fun Line(
    text: AnnotatedString, style: TextStyle, modifier: Modifier = Modifier,
    minScale: Float = 1f, overflow: TextOverflow = TextOverflow.Ellipsis,
) {
    val measurer = rememberTextMeasurer(cacheSize = 2)
    val fitted = remember { mutableStateOf<Fitted?>(null, neverEqualPolicy()) }   // written in layout, read in draw
    Layout(
        modifier = modifier.semantics { this.text = text }
            .drawBehind { fitted.value?.let { drawText(it.layout, topLeft = Offset(0f, it.top)) } },
    ) { _, constraints ->
        val full = measurer.measure(text, style, softWrap = false, maxLines = 1)
        val room = constraints.maxWidth
        val fit = if (full.size.width <= room) full else {
            // A hair under, or rounding would cut the last letter of a text that just fits.
            val scale = maxOf(minScale, room / full.size.width.toFloat() * 0.995f)
            measurer.measure(
                text, style.copy(fontSize = style.fontSize * scale), overflow, softWrap = false, maxLines = 1,
                constraints = Constraints(maxWidth = room),
            )
        }
        fitted.value = Fitted(fit, full.firstBaseline - fit.firstBaseline)
        layout(
            constraints.constrainWidth(fit.size.width), constraints.constrainHeight(full.size.height),
            mapOf(FirstBaseline to full.firstBaseline.roundToInt()),
        ) {}
    }
}

@Composable
fun Paragraph(text: String, style: TextStyle, color: Color, modifier: Modifier = Modifier, align: TextAlign = TextAlign.Start) =
    BasicText(text, modifier, style.copy(color = color, textAlign = align, lineHeight = style.lineHeight * 1.08f))
