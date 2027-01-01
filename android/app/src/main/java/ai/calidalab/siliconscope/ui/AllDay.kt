//
//  File:      AllDay.kt
//  Created:   2027-01-02
//  Updated:   2027-01-02
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What "Keep screen on" brings for a phone that stands on a desk all day. An OLED display keeps a mark of
//             a picture that stays on it, the sooner the brighter it is. So the page moves a few points once a minute,
//             the system's bars, which can't be moved, are hidden, and a screen nobody touches is darkened.
//  Notes:     The screen is darkened by a shade over the picture: on an OLED display that is less light, whatever
//             brightness the phone is set to or chooses by itself. Every window of the app needs allDay(), so a sheet
//             calls it too.
//
package ai.calidalab.siliconscope.ui

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import android.os.Build
import android.os.SystemClock
import android.view.RoundedCorner
import android.view.Window
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.DialogWindowProvider
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.lifecycle.compose.LifecycleStartEffect
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlin.math.sqrt

/** [now] is in ms and runs on while the phone sleeps. */
@Stable
class AllDay(private val now: () -> Long = SystemClock::elapsedRealtime) {
    var isOn by mutableStateOf(false)
        private set
    /** Nobody has touched the screen for a while. */
    var isDim by mutableStateOf(false)
        private set
    private var step by mutableIntStateOf(0)
    private var touchedAt = now()

    /** How far the page is from its place. */
    val shift: DpOffset get() = Places[step % Places.size]

    fun touched() {
        touchedAt = now()
        isDim = false
    }

    /** Runs for as long as the screen is kept on. */
    suspend fun run() = try {
        isOn = true
        touched()
        coroutineScope {
            launch { while (true) { delay(STEP_MS); step++ } }
            while (true) {
                val rest = touchedAt + DIM_AFTER_MS - now()
                if (rest > 0) delay(rest) else {
                    isDim = true
                    snapshotFlow { isDim }.first { !it }
                }
            }
        }
    } finally {
        isOn = false
        isDim = false
        step = 0
    }

    companion object {
        const val STEP_MS = 60_000L
        const val DIM_AFTER_MS = 180_000L
        /** Around the centre. */
        private val Places = listOf(0 to 0, 4 to 0, 4 to 4, 0 to 4, -4 to 4, -4 to 0, -4 to -4, 0 to -4, 4 to -4)
            .map { (x, y) -> DpOffset(x.dp, y.dp) }
    }
}

val LocalAllDay = staticCompositionLocalOf<AllDay> { error("no AllDay") }

/** Once, for the activity: [isOn] is the user's choice, [scene] what is on screen, as a change of it is someone's doing. */
@Composable
fun RunAllDay(allDay: AllDay, isOn: Boolean, vararg scene: Any?) {
    val view = LocalView.current
    DisposableEffect(isOn) {
        view.keepScreenOn = isOn
        onDispose { view.keepScreenOn = false }
    }
    LaunchedEffect(isOn) { if (isOn) allDay.run() }
    LaunchedEffect(*scene) { allDay.touched() }
    LifecycleStartEffect(allDay) {
        allDay.touched()
        onStopOrDispose {}
    }
}

/** On what fills a window: hides the system's bars there, notices touches, and darkens it when there are none. */
@Composable
fun Modifier.allDay(allDay: AllDay): Modifier {
    HideSystemBars(allDay.isOn)
    val shade by animateFloatAsState(if (allDay.isDim) SHADE else 0f, tween(if (allDay.isDim) 2_000 else 150), label = "shade")
    return pointerInput(allDay) {
        awaitPointerEventScope {
            while (true) {
                awaitPointerEvent(PointerEventPass.Initial)
                allDay.touched()
            }
        }
    }.drawWithContent {
        drawContent()
        if (shade > 0f) drawRect(Color.Black, alpha = shade)
    }
}

/** Half the value of a colour is about a quarter of its light, and still easy to read on black. */
private const val SHADE = 0.5f

/** A swipe from the edge brings them back for a moment. */
@Composable
private fun HideSystemBars(isHidden: Boolean) {
    val view = LocalView.current
    val window = (view.parent as? DialogWindowProvider)?.window ?: view.context.window() ?: return
    DisposableEffect(window, isHidden) {
        val bars = WindowCompat.getInsetsController(window, view)
        if (isHidden) {
            bars.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            bars.hide(WindowInsetsCompat.Type.systemBars())
        }
        onDispose { if (isHidden) bars.show(WindowInsetsCompat.Type.systemBars()) }
    }
}

private tailrec fun Context.window(): Window? = when (this) {
    is Activity -> window
    is ContextWrapper -> baseContext.window()
    else -> null
}

/**
 * The room a tile with corners of [tileRadius], [side] away from the edge, needs below it to stay clear of the display's
 * rounded corners. The navigation bar leaves more than that, but it may be hidden.
 */
@Composable
internal fun clearOfCorners(side: Dp, tileRadius: Dp): Dp {
    if (Build.VERSION.SDK_INT < 31) return 0.dp
    val insets = LocalView.current.rootWindowInsets ?: return 0.dp
    val radius = maxOf(
        insets.getRoundedCorner(RoundedCorner.POSITION_BOTTOM_LEFT)?.radius ?: 0,
        insets.getRoundedCorner(RoundedCorner.POSITION_BOTTOM_RIGHT)?.radius ?: 0,
    )
    return with(LocalDensity.current) { clearOfCorner(radius.toDp().value, side.value, tileRadius.value).dp }
}

/** The tile's corner is a circle that must lie within the display's. */
internal fun clearOfCorner(displayRadius: Float, side: Float, tileRadius: Float): Float {
    val reach = displayRadius - tileRadius
    val across = reach - side
    return if (across <= 0) 0f else reach - sqrt(reach * reach - across * across)
}
