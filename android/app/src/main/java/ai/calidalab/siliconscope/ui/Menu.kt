//
//  File:      Menu.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The app's menus: a dark pane of glass over the page, from a button or from a long press on a tile,
//             which then stands out while the rest dims.
//  Notes:     iOS's look, drawn here, since Android has no such menu. MenuHost records the page while a menu is
//             open, and the pane draws that picture again, blurred, behind itself. Before Android 12 nothing can be
//             blurred, so the pane is nearly solid there.
//             Positions are in the host's own coordinates, in pixels.
//
package ai.calidalab.siliconscope.ui

import android.os.Build
import androidx.activity.compose.BackHandler
import androidx.annotation.DrawableRes
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.spring
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.BlurEffect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.TileMode
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.layer.GraphicsLayer
import androidx.compose.ui.graphics.layer.drawLayer
import androidx.compose.ui.graphics.rememberGraphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.layout
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.paneTitle
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.round
import ai.calidalab.siliconscope.R
import kotlin.math.roundToInt

sealed interface MenuItem {
    /** [isOn]: null for an action, else whether this choice is the current one. */
    data class Entry(
        val text: String, @param:DrawableRes val icon: Int? = null, val isDestructive: Boolean = false,
        val isOn: Boolean? = null, val onClick: () -> Unit,
    ) : MenuItem
    data class Heading(val text: String) : MenuItem
    data object Divider : MenuItem
}

/** [anchor]: what was pressed. [lifted]: draws it again above the dimmed page, for a long press. */
internal class OpenMenu(val anchor: Rect, val items: List<MenuItem>, val lifted: (@Composable () -> Unit)?)

@Stable
class Menus {
    private var host: LayoutCoordinates? = null
    internal var open by mutableStateOf<OpenMenu?>(null)
        private set

    internal fun attach(coordinates: LayoutCoordinates) { host = coordinates }

    fun show(from: LayoutCoordinates?, items: List<MenuItem>, lifted: (@Composable () -> Unit)? = null) {
        val host = host ?: return
        if (from == null || !from.isAttached || !host.isAttached) return
        open = OpenMenu(host.localBoundingBoxOf(from), items, lifted)
    }

    fun close() { open = null }
}

val LocalMenus = staticCompositionLocalOf<Menus> { error("no MenuHost") }

/** Where something is, for a menu to open at. Not state: nothing is drawn from it. */
class Anchor { var coordinates: LayoutCoordinates? = null }

fun Modifier.anchor(anchor: Anchor) = onGloballyPositioned { anchor.coordinates = it }

@Composable
fun MenuHost(menus: Menus, content: @Composable () -> Unit) {
    val page = rememberGraphicsLayer()
    val open = menus.open
    Box(Modifier.fillMaxSize().onGloballyPositioned(menus::attach)) {
        Box(
            Modifier.fillMaxSize().drawWithContent {
                if (menus.open == null) drawContent() else {
                    page.record { this@drawWithContent.drawContent() }
                    drawLayer(page)
                }
            },
        ) { content() }
        if (open != null) Overlay(open, page, menus::close)
    }
}

private val Width = 250.dp
private val Shape = RoundedCornerShape(34.dp)
private val White = Color.White
private val Destructive = Color(0xFFFF5257)

@Composable
private fun Overlay(menu: OpenMenu, page: GraphicsLayer, close: () -> Unit) {
    BackHandler(onBack = close)
    val shown = remember(menu) { Animatable(0f) }
    LaunchedEffect(menu) { shown.animateTo(1f, spring(dampingRatio = 0.8f, stiffness = 600f)) }
    val isContext = menu.lifted != null
    Box(
        Modifier.fillMaxSize()
            .drawBehind { if (isContext) drawRect(Color.Black.copy(alpha = 0.5f * shown.value.coerceIn(0f, 1f))) }
            .pointerInput(close) { detectTapGestures { close() } },
    ) {
        if (menu.lifted != null) {
            val size = with(LocalDensity.current) { menu.anchor.size.toDpSize() }
            Box(
                Modifier.layout { measurable, _ ->
                    val placeable = measurable.measure(Constraints())
                    layout(0, 0) { placeable.place(menu.anchor.topLeft.round()) }
                }.graphicsLayer { scaleX = 1f + 0.02f * shown.value; scaleY = scaleX }.size(size),
            ) { menu.lifted.invoke() }
        }
        var place by remember(menu) { mutableStateOf(IntOffset.Zero) }
        Pane(
            menu, page, close, { place },
            Modifier.layout { measurable, constraints ->
                val margin = 10.dp.roundToPx()
                val pane = measurable.measure(Constraints(maxWidth = Width.roundToPx(), maxHeight = constraints.maxHeight - margin * 2))
                place = position(menu, pane.width, pane.height, constraints, margin, gap = 16.dp.roundToPx(), overlap = 20.dp.roundToPx())
                layout(constraints.maxWidth, constraints.maxHeight) { pane.place(place) }
            }.graphicsLayer {
                val grown = 0.6f + 0.4f * shown.value
                scaleX = grown
                scaleY = grown
                alpha = shown.value.coerceIn(0f, 1f)
                transformOrigin = TransformOrigin(if (isContext) 0.2f else 0.9f, if (place.y > menu.anchor.top) 0f else 1f)
            },
        )
    }
}

/** Over its button and in line with the page's right edge; or under the lifted tile, above it if there is no room. */
private fun position(menu: OpenMenu, width: Int, height: Int, room: Constraints, margin: Int, gap: Int, overlap: Int): IntOffset {
    val anchor = menu.anchor
    val x = if (menu.lifted != null) anchor.left else anchor.right - width
    val below = if (menu.lifted != null) anchor.bottom + gap else anchor.bottom - overlap
    val y = if (below + height <= room.maxHeight - margin || menu.lifted == null) below else anchor.top - gap - height
    return IntOffset(
        x.roundToInt().coerceIn(margin, maxOf(margin, room.maxWidth - width - margin)),
        y.roundToInt().coerceIn(margin, maxOf(margin, room.maxHeight - height - margin)),
    )
}

@Composable
private fun Pane(menu: OpenMenu, page: GraphicsLayer, close: () -> Unit, place: () -> IntOffset, modifier: Modifier) {
    val blurs = Build.VERSION.SDK_INT >= 31
    Box(modifier.width(Width).clip(Shape).pointerInput(Unit) { detectTapGestures {} }.semantics { paneTitle = "Menu" }) {
        if (blurs) {
            Spacer(
                Modifier.matchParentSize().graphicsLayer { renderEffect = BlurEffect(18.dp.toPx(), 18.dp.toPx(), TileMode.Clamp) }
                    .drawBehind {
                        drawRect(Palette.bg)
                        translate(-place().x.toFloat(), -place().y.toFloat()) { drawLayer(page) }
                    },
            )
        }
        Spacer(
            Modifier.matchParentSize().background(Color(0xFF323438).copy(alpha = if (blurs) 0.72f else 0.97f))
                .border(0.5.dp, White.copy(alpha = 0.16f), Shape),
        )
        Column(Modifier.verticalScroll(rememberScrollState()).padding(vertical = 10.dp)) {
            val hasChecks = menu.items.any { it is MenuItem.Entry && it.isOn == true }   // then every row leaves them room
            for (item in menu.items) {
                when (item) {
                    MenuItem.Divider -> Spacer(
                        Modifier.padding(horizontal = 24.dp, vertical = 9.dp).fillMaxWidth().height(0.5.dp).background(White.copy(alpha = 0.18f)),
                    )
                    is MenuItem.Heading -> Box(Modifier.heightIn(min = 30.dp).padding(start = if (hasChecks) 41.dp else 27.dp), Alignment.CenterStart) {
                        Line(item.text, Type.system(13f, FontWeight.SemiBold), White.copy(alpha = 0.45f))
                    }
                    is MenuItem.Entry -> EntryRow(item, hasChecks) { close(); item.onClick() }
                }
            }
        }
    }
}

@Composable
private fun EntryRow(item: MenuItem.Entry, hasChecks: Boolean, onClick: () -> Unit) {
    val color = if (item.isDestructive) Destructive else White
    Row(
        Modifier.fillMaxWidth().heightIn(min = 42.dp).tap(onClick = onClick)
            .semantics { role = Role.Button; item.isOn?.let { selected = it } }
            .padding(start = if (hasChecks) 16.dp else 27.dp, end = 20.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (hasChecks) Box(Modifier.width(25.dp)) { if (item.isOn == true) Icon(R.drawable.ic_check, color, 16.dp) }
        if (item.icon != null) {
            Icon(item.icon, color, 22.dp)
            Spacer(Modifier.width(15.dp))
        }
        Line(item.text, Type.system(17f), color, minScale = 0.8f)
    }
}
