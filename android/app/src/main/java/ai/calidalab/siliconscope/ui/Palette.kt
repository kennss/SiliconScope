//
//  File:      Palette.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The colours of the Swift apps, by meaning: what a series is, how something is doing, the surfaces,
//             and the mappings that turn a reading into a colour. Counterpart of Palette.swift and KindStyle.swift.
//  Notes:     quiet() is for large areas: a thin line can be vivid where a block of the same colour can't.
//             Amber and red are kept for what wants attention. That all is well is the usual case, so it is grey,
//             not green.
//
package ai.calidalab.siliconscope.ui

import androidx.annotation.DrawableRes
import androidx.compose.ui.graphics.Color
import ai.calidalab.siliconscope.R
import ai.calidalab.siliconscope.fleet.AIRuntimeKind
import ai.calidalab.siliconscope.fleet.FleetReading
import ai.calidalab.siliconscope.fleet.FleetStatus
import ai.calidalab.siliconscope.fleet.FleetSummary
import ai.calidalab.siliconscope.fleet.MemorySample
import ai.calidalab.siliconscope.fleet.SensorCategory
import ai.calidalab.siliconscope.fleet.ThermalLimits
import ai.calidalab.siliconscope.fleet.ThermalPressure

object Palette {
    // What a series is.
    val eCPU = Color(0.84f, 0.66f, 0.32f)
    val pCPU = Color(0.33f, 0.55f, 0.87f)
    val gpu = Color(0.35f, 0.75f, 0.49f)
    val vram = Color(0.30f, 0.65f, 0.82f)
    val ane = Color(0.60f, 0.42f, 0.82f)
    val memory = Color(0.72f, 0.40f, 0.61f)
    val bandwidth = Color(0.30f, 0.73f, 0.76f)
    /** Inbound: download, disk read. */
    val flowIn = Color(0.30f, 0.70f, 0.58f)
    /** Outbound: upload, disk write. And the Media Engine, which is throughput too. */
    val flowOut = Color(0.86f, 0.54f, 0.26f)

    // What memory is made of: steps of one hue, the least reclaimable darkest.
    val wired = Color(0.54f, 0.22f, 0.43f)
    val active = memory
    val compressed = Color(0.81f, 0.69f, 0.77f)
    val free = Color.White.copy(alpha = 0.10f)

    // How something is doing.
    val calm = Color(0.52f, 0.55f, 0.60f)
    val warn = Color(0.87f, 0.66f, 0.28f)
    val critical = Color(0.88f, 0.37f, 0.37f)
    val good = Color(0.36f, 0.72f, 0.48f)

    // What everything is drawn on.
    val bg = Color(0.051f, 0.055f, 0.067f)
    val panel = Color(0.086f, 0.094f, 0.110f)
    val border = Color.White.copy(alpha = 0.065f)
    val text = Color(0.90f, 0.91f, 0.93f)
    val dim = Color(0.48f, 0.51f, 0.57f)
    val faint = Color(0.34f, 0.37f, 0.42f)
    val accent = Color(0.36f, 0.62f, 0.98f)

    // iOS's own colours in dark mode, for the status dots, menus and forms.
    val green = Color(0xFF30D158)
    val orange = Color(0xFFFF9230)
    val red = Color(0xFFFF4245)
    val gray = Color(0xFF8E8E93)
    val sheet = Color(0xFF1C1C1E)
    val group = Color(0xFF2C2C2E)
    val separator = Color.White.copy(alpha = 0.10f)
    val secondary = Color(0x99EBEBF5)
    val placeholder = Color(0x4DEBEBF5)

    /** How full something is, where that is itself the reading (a disk). 0…1. */
    fun heat(fraction: Double): Color = if (fraction < 0.55) calm else if (fraction < 0.82) warn else critical

    /** Not a share of a maximum: a healthy die at 55 °C would be amber. */
    fun heatCelsius(celsius: Double): Color =
        if (celsius < ThermalLimits.WARN_CELSIUS) calm else if (celsius < ThermalLimits.CRITICAL_CELSIUS) warn else critical

    /** A temperature as text: plain until it is worth a second look. */
    fun textCelsius(celsius: Double): Color = if (celsius >= ThermalLimits.WARN_CELSIUS) heatCelsius(celsius) else text
}

/** The same hue with less of itself: saturation × 0.62, brightness × 0.86. */
fun Color.quiet(): Color {
    val high = maxOf(red, green, blue)
    val spread = high - minOf(red, green, blue)
    val sector = when {
        spread == 0f -> 0f
        high == red -> (green - blue) / spread + if (green < blue) 6 else 0
        high == green -> (blue - red) / spread + 2
        else -> (red - green) / spread + 4
    }
    return Color.hsv((sector * 60) % 360, if (high > 0) spread / high * 0.62f else 0f, high * 0.86f, alpha)
}

val FleetStatus.color: Color
    get() = when (this) {
        FleetStatus.CONNECTING -> Palette.gray
        FleetStatus.LIVE -> Palette.green
        FleetStatus.PAIRING_REQUIRED -> Palette.orange
        FleetStatus.NO_RESPONSE, FleetStatus.CERTIFICATE_CHANGED -> Palette.red
    }

/** As on the Mac app's Fleet tiles, where RAM is amber beside the CPU's blue. */
val FleetSummary.Kind.color: Color
    get() = when (this) {
        FleetSummary.Kind.CPU -> Palette.pCPU
        FleetSummary.Kind.GPU -> Palette.gpu
        FleetSummary.Kind.VRAM -> Palette.vram
        FleetSummary.Kind.RAM -> Palette.eCPU
        FleetSummary.Kind.DISK -> Palette.calm
    }

val FleetReading.Level.color: Color
    get() = when (this) {
        FleetReading.Level.NORMAL -> Palette.text
        FleetReading.Level.WARN -> Palette.warn
        FleetReading.Level.CRITICAL -> Palette.critical
    }

val SensorCategory.color: Color
    get() = when (this) {
        SensorCategory.CPU -> Palette.pCPU
        SensorCategory.GPU -> Palette.gpu
        SensorCategory.MEMORY -> Palette.memory
        SensorCategory.BATTERY -> Palette.eCPU
        SensorCategory.OTHER -> Palette.dim
    }

val MemorySample.Pressure.color: Color
    get() = when (this) {
        MemorySample.Pressure.NORMAL -> Palette.calm
        MemorySample.Pressure.WARNING -> Palette.warn
        MemorySample.Pressure.CRITICAL -> Palette.critical
    }

/** A card's outline: none while there is nothing to see. */
val MemorySample.Pressure.alert: Color? get() = if (this == MemorySample.Pressure.NORMAL) null else color

val ThermalPressure.color: Color
    get() = when (this) {
        ThermalPressure.NOMINAL -> Palette.calm
        ThermalPressure.FAIR -> Palette.warn
        ThermalPressure.SERIOUS, ThermalPressure.CRITICAL -> Palette.critical
        ThermalPressure.UNKNOWN -> Palette.dim
    }

/** On-device apps take the colour of the Neural Engine, which is what they keep busy. */
val AIRuntimeKind.color: Color
    get() = if (this == AIRuntimeKind.SPECTALO || this == AIRuntimeKind.SPECTALING) Palette.ane else Palette.accent

/** The Material symbol nearest to the one the Swift apps show. */
@get:DrawableRes
val AIRuntimeKind.icon: Int
    get() = when (this) {
        AIRuntimeKind.OLLAMA -> R.drawable.ic_box
        AIRuntimeKind.LLAMA_CPP -> R.drawable.ic_terminal
        AIRuntimeKind.LM_STUDIO -> R.drawable.ic_window
        AIRuntimeKind.MLX -> R.drawable.ic_chip
        AIRuntimeKind.RAPID_MLX -> R.drawable.ic_rabbit
        AIRuntimeKind.MLX_DSPARK -> R.drawable.ic_spark
        AIRuntimeKind.MTPLX -> R.drawable.ic_forward
        AIRuntimeKind.DS4 -> R.drawable.ic_fish
        AIRuntimeKind.EXO -> R.drawable.ic_cluster
        AIRuntimeKind.SPECTALO -> R.drawable.ic_captions
        AIRuntimeKind.SPECTALING -> R.drawable.ic_wave
        AIRuntimeKind.JAN, AIRuntimeKind.GPT4ALL, AIRuntimeKind.VLLM, AIRuntimeKind.OMLX, AIRuntimeKind.OTHER -> R.drawable.ic_brain
    }
