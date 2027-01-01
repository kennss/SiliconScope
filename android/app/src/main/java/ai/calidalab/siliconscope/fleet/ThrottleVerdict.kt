//
//  File:      ThrottleVerdict.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Whether an Apple chip's clocks are being held down by heat. Counterpart of ThrottleVerdict.swift and
//             ThermalLimits.swift.
//  Notes:     Throttling is demand without response: the clock well below its reference is the missing response; a
//             hot die and real work are the demand. Utilisation alone is not demand, and thermal pressure alone
//             lags, so a machine cooling down after a run must not read as throttled.
//
package ai.calidalab.siliconscope.fleet

/** The temperatures at which a die is worth a second look. It idles in the 40s and works well into the 70s. */
object ThermalLimits {
    const val WARN_CELSIUS = 80.0
    const val CRITICAL_CELSIUS = 95.0
}

private const val HELD_BELOW = 0.85     // of the reference clock
private const val BUSY_PERCENT = 30.0

/** The chip's top P-cluster step; 0 from an agent that doesn't send the table. */
val MachineMetrics.cpuClockMaxMHz: Double get() = cpu.pFreqsMHz?.maxOrNull() ?: 0.0

private val MachineMetrics.dieCelsius: Double
    get() = maxOf(thermal?.cpuMaxCelsius ?: 0.0, thermal?.cpuCelsius ?: 0.0)

val MachineMetrics.cpuThrottling: Boolean
    get() = cpuClockMaxMHz > 0 &&
        dieCelsius >= ThermalLimits.WARN_CELSIUS &&
        (cpu.pUsagePercent ?: cpu.usagePercent) > BUSY_PERCENT &&
        pressure != ThermalPressure.NOMINAL &&
        (cpu.pFreqMHz ?: 0.0) < HELD_BELOW * cpuClockMaxMHz

val MachineMetrics.gpuThrottling: Boolean
    get() {
        val apple = apple ?: return false
        val gpu = gpus.firstOrNull() ?: return false
        val peak = apple.gpuClockPeakMHz ?: 0.0
        return peak > 0 &&
            maxOf(dieCelsius, thermal?.gpuCelsius ?: gpu.temperatureC) >= ThermalLimits.WARN_CELSIUS &&
            gpu.utilizationPercent > BUSY_PERCENT &&
            apple.power.gpuWatts > 1.0 &&
            pressure != ThermalPressure.NOMINAL &&
            (gpu.freqMHz ?: 0.0) < HELD_BELOW * peak
    }

/** A throttled P-cluster's row: "1203 / 3228 MHz · −63% (thermal)". */
val MachineMetrics.cpuCeilingText: String
    get() {
        val clock = cpu.pFreqMHz ?: 0.0
        val drop = if (cpuClockMaxMHz > 0 && clock < cpuClockMaxMHz) 1 - clock / cpuClockMaxMHz else 0.0
        return "${fixed(clock)} / ${fixed(cpuClockMaxMHz)} MHz · −${fixed(drop * 100)}% (thermal)"
    }
