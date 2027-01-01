//
//  File:      Atoms.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The pieces every card is made of: its surface and title, a meter, a composition bar with its legend,
//             a label with its reading, a battery. Counterpart of Atoms.swift and BatteryLabel.
//  Notes:     A Bar's fill is a series' own colour, quietened, or the state ramp for something whose fullness is
//             the reading.
//
package ai.calidalab.siliconscope.ui

import androidx.annotation.DrawableRes
import androidx.compose.foundation.Image
import androidx.compose.foundation.IndicationNodeFactory
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.interaction.InteractionSource
import androidx.compose.foundation.interaction.PressInteraction
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.ContentDrawScope
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.node.DelegatableNode
import androidx.compose.ui.node.DrawModifierNode
import androidx.compose.ui.node.invalidateDraw
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import ai.calidalab.siliconscope.fleet.FleetBattery
import ai.calidalab.siliconscope.fleet.fixed
import kotlinx.coroutines.launch

@Composable
fun CardTitle(title: String, modifier: Modifier = Modifier) =
    Line(title.uppercase(), Type.heading(Role.SECTION_MAJOR), Palette.dim, modifier.semantics { heading() })

@Composable
fun SectionLabel(text: String) = Line(text.uppercase(), Type.heading(Role.SECTION_MINOR), Palette.faint)

/** The surface a card is drawn on, outlined in [alert] when a reading on it wants attention. */
@Composable
fun Modifier.cardSurface(alert: Color? = null): Modifier {
    val shape = RoundedCornerShape(Radius.card)
    return clip(shape).background(Palette.panel).border(if (alert == null) 1.dp else 1.5.dp, alert ?: Palette.border, shape)
        .padding(horizontal = Space.card, vertical = Space.tight)
}

@Composable
fun Dot(color: Color, size: Dp, modifier: Modifier = Modifier) =
    Spacer(modifier.size(size).background(color, CircleShape))

@Composable
fun Icon(@DrawableRes id: Int, color: Color, size: Dp, modifier: Modifier = Modifier) =
    Image(painterResource(id), contentDescription = null, modifier.size(size), colorFilter = ColorFilter.tint(color))

/** A filled track under a label and its reading, or alone when both are empty. [value] is 0…1. */
@Composable
fun Bar(label: String, value: Double, detail: String, fill: Color, modifier: Modifier = Modifier) {
    Column(modifier.fillMaxWidth(), Arrangement.spacedBy(Space.hair)) {
        if (label.isNotEmpty() || detail.isNotEmpty()) {
            Ends(Space.row) {
                Line(label, Type.mono(Role.DETAIL), Palette.dim, Modifier.weight(1f))
                Line(detail, Type.mono(Role.BODY), Palette.text, minScale = 0.8f)
            }
        }
        Spacer(
            Modifier.fillMaxWidth().height(5.dp).drawBehind {
                val round = CornerRadius(size.height / 2)
                drawRoundRect(Color.White.copy(alpha = 0.06f), cornerRadius = round)
                val width = (size.width * value.coerceIn(0.0, 1.0).toFloat()).coerceAtLeast(2.dp.toPx())
                drawRoundRect(fill, size = Size(width, size.height), cornerRadius = round)
            },
        )
    }
}

/** One quantity divided: each part's share, 0…1, and its colour. */
@Composable
fun StackedBar(parts: List<Pair<Double, Color>>) = Spacer(
    Modifier.fillMaxWidth().height(8.dp).clip(CircleShape).drawBehind {
        var x = 0f
        for ((share, color) in parts) {
            val width = size.width * share.coerceIn(0.0, 1.0).toFloat()
            drawRect(color.quiet(), Offset(x, 0f), Size(width, size.height))
            x += width
        }
    },
)

/** A label and its reading. The reading keeps its size; the label gives way first. */
@Composable
fun KV(key: String, value: String, color: Color = Palette.text, swatch: Color? = null) {
    Ends(Space.tight) {
        Row(Modifier.weight(1f), Arrangement.spacedBy(Space.row), Alignment.CenterVertically) {
            if (swatch != null) Spacer(Modifier.size(Sizes.swatch).background(swatch, RoundedCornerShape(Radius.swatch)))
            Line(key, Type.mono(Role.BODY), Palette.dim, minScale = 0.8f)
        }
        Line(value, Type.mono(Role.BODY), color, minScale = 0.85f)
    }
}

/** What is on the left takes the room that what is on the right leaves. */
@Composable
private fun Ends(gap: Dp, content: @Composable RowScope.() -> Unit) =
    Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(gap), Alignment.CenterVertically, content)

@Composable
fun Hairline(modifier: Modifier = Modifier) = Spacer(modifier.fillMaxWidth().height(0.5.dp).background(Palette.border))

/** The charge, to the nearest quarter and in numbers; red when low. */
@Composable
fun BatteryLabel(battery: FleetBattery) {
    val color = if (battery.isCharging) Palette.calm else Palette.dim
    val quarters = if (battery.isCharging) 4 else ((battery.percent + 12) / 25).toInt().coerceIn(0, 4)
    Row(horizontalArrangement = Arrangement.spacedBy(Space.tight), verticalAlignment = Alignment.CenterVertically) {
        val height = Sizes.iconLarge * 0.72f
        Spacer(Modifier.size(height * 2.05f, height).drawBehind { battery(color, quarters, battery.isCharging) })
        Line(fixed(battery.percent) + "%", Type.mono(Role.EMPHASIS), if (battery.percent < 20) Palette.critical else Palette.text)
    }
}

private fun DrawScope.battery(color: Color, quarters: Int, isCharging: Boolean) {
    val line = size.height * 0.1f
    val body = Size(size.width * 0.9f, size.height)
    val inset = line * 2
    drawRoundRect(
        color.copy(alpha = 0.6f), Offset(line / 2, line / 2), Size(body.width - line, body.height - line),
        CornerRadius(size.height * 0.28f), Stroke(line),
    )
    val capHeight = size.height * 0.36f
    drawRoundRect(
        color.copy(alpha = 0.6f), Offset(body.width + line * 0.7f, (size.height - capHeight) / 2),
        Size(size.width - body.width - line * 0.7f, capHeight), CornerRadius(line),
    )
    drawRoundRect(
        color, Offset(inset, inset), Size((body.width - inset * 2) * quarters / 4f, body.height - inset * 2),
        CornerRadius(size.height * 0.14f),
    )
    if (isCharging) {
        val x = body.width / 2
        val h = size.height
        val bolt = Path().apply {
            moveTo(x + h * 0.12f, -h * 0.12f); lineTo(x - h * 0.36f, h * 0.58f); lineTo(x - h * 0.02f, h * 0.58f)
            lineTo(x - h * 0.12f, h * 1.12f); lineTo(x + h * 0.36f, h * 0.42f); lineTo(x + h * 0.02f, h * 0.42f); close()
        }
        drawPath(bolt, Palette.bg, style = Stroke(h * 0.22f))
        drawPath(bolt, color)
    }
}

/** A tap without Android's ripple: unless told not to, it dims while the finger is down, as on iOS. */
@Composable
fun Modifier.tap(label: String? = null, onLongClick: (() -> Unit)? = null, dims: Boolean = true, onClick: () -> Unit): Modifier =
    combinedClickable(interactionSource = null, indication = if (dims) DimWhilePressed else null, onClickLabel = label, onLongClick = onLongClick, onClick = onClick)

private object DimWhilePressed : IndicationNodeFactory {
    override fun create(interactionSource: InteractionSource): DelegatableNode = DimNode(interactionSource)
    override fun hashCode() = -1
    override fun equals(other: Any?) = other === this
}

private class DimNode(private val source: InteractionSource) : Modifier.Node(), DrawModifierNode {
    private var isPressed = false

    override fun onAttach() {
        coroutineScope.launch {
            source.interactions.collect {
                when (it) {
                    is PressInteraction.Press -> isPressed = true
                    is PressInteraction.Release, is PressInteraction.Cancel -> isPressed = false
                }
                invalidateDraw()
            }
        }
    }

    override fun ContentDrawScope.draw() {
        drawContent()
        if (isPressed) drawRect(Palette.bg.copy(alpha = 0.35f))
    }
}
