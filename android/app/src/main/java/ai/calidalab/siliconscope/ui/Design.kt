//
//  File:      Design.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The sizes of the design: the one scale they all share, type roles, spacing, radii, and the dimensions
//             of charts, dots and table columns. Counterpart of DesignTokens.swift.
//  Notes:     An iOS point is a dp here. The scale is 1.35 (the roles are sized for a Mac's dense panel) times the
//             phone's own text size, held to 0.85…1.5, which is what a page's rows can take. DesignScale()
//             therefore turns the system's scaling of sp off: it is in the scale already.
//             Roboto Mono stands in for SF Mono, with a little tracking so the same text is as wide. Inter stands
//             in for SF Pro.
//
package ai.calidalab.siliconscope.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.LineHeightStyle
import androidx.compose.ui.text.style.TextMotion
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import ai.calidalab.siliconscope.R
import kotlin.math.roundToInt

private const val PHONE_SCALE = 1.35f
private val LocalScale = staticCompositionLocalOf { PHONE_SCALE }

/** Needed once per window: a sheet is a window of its own and starts again from the system's density. */
@Composable
fun DesignScale(content: @Composable () -> Unit) {
    val textSize = LocalConfiguration.current.fontScale.coerceIn(0.85f, 1.5f)
    CompositionLocalProvider(
        LocalScale provides PHONE_SCALE * textSize,
        LocalDensity provides Density(LocalDensity.current.density, fontScale = 1f),
        content = content,
    )
}

/** Rounded to half a point, as in the Swift apps. */
private fun halves(v: Float) = (v * 2).roundToInt() / 2f

@Composable
@ReadOnlyComposable
private fun scaled(v: Float): Dp = halves(v * LocalScale.current).dp

object Space {
    val hair: Dp @Composable @ReadOnlyComposable get() = scaled(1f)
    val tight: Dp @Composable @ReadOnlyComposable get() = scaled(4f)
    val row: Dp @Composable @ReadOnlyComposable get() = scaled(6f)
    val card: Dp @Composable @ReadOnlyComposable get() = scaled(8f)
    val section: Dp @Composable @ReadOnlyComposable get() = scaled(12f)
    val page: Dp @Composable @ReadOnlyComposable get() = scaled(20f)
}

object Radius {
    val card: Dp @Composable @ReadOnlyComposable get() = scaled(9f)
    val well: Dp @Composable @ReadOnlyComposable get() = scaled(2f) * 2
    val swatch: Dp @Composable @ReadOnlyComposable get() = scaled(2f)
}

object Sizes {
    val iconSmall: Dp @Composable @ReadOnlyComposable get() = scaled(9f)
    val iconLarge: Dp @Composable @ReadOnlyComposable get() = scaled(11f)
    val swatch: Dp @Composable @ReadOnlyComposable get() = scaled(8f)
    val dot: Dp @Composable @ReadOnlyComposable get() = scaled(6f)
    val sparkline: Dp @Composable @ReadOnlyComposable get() = scaled(26f)
    val well: Dp @Composable @ReadOnlyComposable get() = scaled(46f)
    val mirrored: Dp @Composable @ReadOnlyComposable get() = scaled(66f)
    val columnPID: Dp @Composable @ReadOnlyComposable get() = scaled(44f)
    val columnCPU: Dp @Composable @ReadOnlyComposable get() = scaled(54f)
    val columnMemory: Dp @Composable @ReadOnlyComposable get() = scaled(64f)
}

/** What a text is. Its size and weight follow from that; [floor] is the smallest size it may have. */
enum class Role(val base: Float, val floor: Float, val plain: FontWeight, val strong: FontWeight, val tracking: Float = 0f) {
    /** A card's title. */
    SECTION_MAJOR(9.5f, 8.5f, FontWeight.SemiBold, FontWeight.SemiBold, 1.5f),
    /** A heading inside a card. */
    SECTION_MINOR(9f, 8.5f, FontWeight.SemiBold, FontWeight.SemiBold, 1.2f),
    CAPTION(9f, 8.5f, FontWeight.Normal, FontWeight.SemiBold),
    DETAIL(10.5f, 9.5f, FontWeight.Normal, FontWeight.Medium),
    BODY(11f, 9.5f, FontWeight.Normal, FontWeight.Medium),
    EMPHASIS(12f, 11f, FontWeight.Medium, FontWeight.SemiBold),
    HEADLINE(14f, 11f, FontWeight.SemiBold, FontWeight.Bold),
}

private val Mono = FontFamily(
    Font(R.font.roboto_mono_regular, FontWeight.Normal),
    Font(R.font.roboto_mono_medium, FontWeight.Medium),
    Font(R.font.roboto_mono_semibold, FontWeight.SemiBold),
    Font(R.font.roboto_mono_bold, FontWeight.Bold),
)
private val Sans = FontFamily(
    Font(R.font.inter_regular, FontWeight.Normal),
    Font(R.font.inter_semibold, FontWeight.SemiBold),
)

object Type {
    /** Readings, and everything in line with them. */
    @Composable
    @ReadOnlyComposable
    fun mono(role: Role, strong: Boolean = false): TextStyle =
        mono(size(role), if (strong) role.strong else role.plain)

    fun mono(size: TextUnit, weight: FontWeight): TextStyle = style(Mono, size, weight, 0.0187f)

    /** A heading, which stands in no column. */
    @Composable
    @ReadOnlyComposable
    fun heading(role: Role): TextStyle =
        size(role).let { style(Sans, it, role.plain, sansTracking(it.value) + role.tracking / it.value) }

    /** Titles, menus and forms: iOS's own text styles, by their size at the phone's default text size. */
    @Composable
    @ReadOnlyComposable
    fun system(points: Float, weight: FontWeight = FontWeight.Normal): TextStyle =
        halves(points * LocalScale.current / PHONE_SCALE).let { style(Sans, it.sp, weight, sansTracking(it)) }

    @Composable
    @ReadOnlyComposable
    private fun size(role: Role): TextUnit = maxOf(halves(role.base * LocalScale.current), role.floor).sp

    /** SF Pro closes up as it grows, which Inter does not. In em, measured against iOS at 13 and 17 points. */
    private fun sansTracking(size: Float): Float = -0.007f - 0.005f * (size - 13f).coerceIn(0f, 5f)

    /** Both SF faces have lines of 1.193 em. */
    private fun style(family: FontFamily, size: TextUnit, weight: FontWeight, tracking: Float) = TextStyle(
        fontFamily = family, fontSize = size, fontWeight = weight, letterSpacing = tracking.em, lineHeight = 1.193.em,
        lineHeightStyle = LineHeightStyle(LineHeightStyle.Alignment.Center, LineHeightStyle.Trim.None),
        // Widths in fractions of a pixel, as on iOS. Rounded, a text shrunk to fit would not quite fit.
        textMotion = TextMotion.Animated,
    )
}
