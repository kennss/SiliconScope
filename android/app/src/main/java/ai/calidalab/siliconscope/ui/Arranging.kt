//
//  File:      Arranging.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Dragging a tile of a TileGrid to another place: the tile follows the finger, the others make room,
//             and letting go keeps the new order.
//  Notes:     Holding a tile opens its menu, as before; only moving the finger after that starts a drag. So the
//             press is recognised in one place, the tile's own long click, which calls hold().
//             The grid, which stays put, watches the finger, not the tile, which doesn't. Positions are in pixels,
//             from the top left of the grid's content.
//
package ai.calidalab.siliconscope.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.VectorConverter
import androidx.compose.animation.core.animateOffsetAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.spring
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.offset
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.PointerInputScope
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.DpRect
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.round
import androidx.compose.ui.zIndex
import kotlinx.coroutines.launch

/** [onLift]: a drag has begun. [onArranged]: a tile was let go, with all ids in their new order. */
@Stable
class Arranging(private val onLift: () -> Unit, private val onArranged: (List<String>) -> Unit) {
    private var held: String? = null
    private var ids = emptyList<String>()
    private var slots = emptyList<Rect>()
    private var scroll: ScrollState? = null

    /** The order on screen from the start of a drag until the tile has come to rest; else the list's own holds. */
    private var order by mutableStateOf<List<String>?>(null)
    internal var dragged by mutableStateOf<String?>(null)
        private set
    private var finger by mutableStateOf(Offset.Zero)   // in the grid's window, which doesn't scroll
    private var grip = Offset.Zero                      // where in the tile the finger is
    private val landing = Animatable(Offset.Zero, Offset.VectorConverter)
    private var isLanding by mutableStateOf(false)

    internal val isActive get() = order != null

    /** The tile is being held down. */
    fun hold(id: String) { held = id }

    internal fun laidOut(ids: List<String>, slots: List<Rect>, scroll: ScrollState) {
        this.ids = ids
        this.slots = slots
        this.scroll = scroll
    }

    /** Machines may come and go during a drag. */
    internal fun orderOf(ids: List<String>): List<String> = order?.let { o -> o.filter { it in ids } + ids.filter { it !in o } } ?: ids

    internal fun place(): Offset = if (isLanding) landing.value else finger + scrolled() - grip

    private fun scrolled() = Offset(0f, scroll?.value?.toFloat() ?: 0f)

    private fun lift(from: Offset): Boolean {
        val id = held ?: return false
        val slot = slots.getOrNull(ids.indexOf(id)) ?: return false
        if (ids.size < 2) return false
        grip = from + scrolled() - slot.topLeft
        finger = from
        order = ids
        dragged = id
        onLift()
        return true
    }

    private fun moveTo(position: Offset) {
        finger = position
        makeRoom()
    }

    /** The dragged tile takes the place its centre is nearest to. */
    private fun makeRoom() {
        val id = dragged ?: return
        val now = orderOf(ids)
        val own = slots.getOrNull(now.indexOf(id)) ?: return
        val centre = place() + Offset(own.width / 2, own.height / 2)
        val nearest = slots.indices.minBy { (slots[it].center - centre).getDistanceSquared() }
        if (nearest != now.indexOf(id)) order = now.moved(id, nearest)
    }

    private suspend fun land() {
        val arranged = orderOf(ids)
        landing.snapTo(place())
        isLanding = true
        if (arranged != ids) onArranged(arranged)
        try {
            slots.getOrNull(arranged.indexOf(dragged))?.let { landing.animateTo(it.topLeft, Glide) }
        } finally {
            reset()
        }
    }

    private fun reset() {
        dragged = null
        order = null
        isLanding = false
    }

    /** A grid too long for the screen moves along while the tile is held against its top or bottom. */
    internal suspend fun scrollAtEdges(height: Float, edge: Float) {
        val scroll = scroll ?: return
        if (scroll.maxValue == 0) return
        while (dragged != null && !isLanding) {
            withFrameNanos {}
            val past = when {
                finger.y < edge -> finger.y - edge
                finger.y > height - edge -> finger.y - (height - edge)
                else -> 0f
            }
            if (past != 0f) {
                scroll.dispatchRawDelta(past * 0.15f)
                makeRoom()
            }
        }
    }

    /** Runs for as long as the grid is on screen. */
    internal suspend fun watch(input: PointerInputScope, land: (suspend () -> Unit) -> Unit) = input.awaitEachGesture {
        held = null
        // Before the tiles and the pages get to see it, or they would take the movement for a swipe.
        val down = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
        if (isActive) return@awaitEachGesture   // the last tile hasn't come to rest
        var last = down.position
        var heldAt: Offset? = null
        var isDragging = false
        try {
            while (true) {
                val change = awaitPointerEvent(PointerEventPass.Initial).changes.firstOrNull { it.id == down.id } ?: break
                if (!change.pressed) {
                    if (isDragging) change.consume()
                    break
                }
                if (!isDragging && held != null) {
                    val from = heldAt ?: last.also { heldAt = it }
                    isDragging = (change.position - from).getDistance() > viewConfiguration.touchSlop && lift(from)
                }
                if (isDragging) {
                    change.consume()
                    moveTo(change.position)
                }
                last = change.position
            }
            if (isDragging) {
                isDragging = false
                land(::land)
            }
        } finally {
            if (isDragging) reset()   // the grid went away under the finger
        }
    }
}

private val Glide = spring(Spring.DampingRatioNoBouncy, Spring.StiffnessMediumLow, Offset(0.5f, 0.5f))

internal fun List<String>.moved(id: String, to: Int): List<String> = (this - id).toMutableList().apply { add(to, id) }

/** On the grid: watches for a held tile being moved. */
@Composable
internal fun Modifier.arranges(arranging: Arranging): Modifier {
    val scope = rememberCoroutineScope()
    return pointerInput(arranging) { arranging.watch(this) { land -> scope.launch { land() } } }
}

/** On a tile: puts it in its slot, or under the finger, or on its way to the slot it was given by a drag. */
@Composable
internal fun Modifier.placed(id: String, slot: DpRect, arranging: Arranging?): Modifier {
    val target = with(LocalDensity.current) { Offset(slot.left.toPx(), slot.top.toPx()) }
    if (arranging == null) return offset { target.round() }
    val gliding by animateOffsetAsState(target, if (arranging.isActive) Glide else snap(), label = "slot")
    val isDragged = arranging.dragged == id
    return zIndex(if (isDragged) 1f else 0f)
        // Without a drag a new place is taken at once: the phone was turned, or a machine was added.
        .offset { (if (isDragged) arranging.place() else if (arranging.isActive) gliding else target).round() }
        .graphicsLayer { if (isDragged) { scaleX = 1.03f; scaleY = 1.03f } }
}

/** For the grid's window: keeps a long grid moving while a tile is held at its edge. */
@Composable
internal fun ScrollAtEdges(arranging: Arranging, height: Float) {
    val edge = with(LocalDensity.current) { 56.dp.toPx() }
    LaunchedEffect(arranging.dragged) { if (arranging.dragged != null) arranging.scrollAtEdges(height, edge) }
}
