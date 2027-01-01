//
//  File:      ThrottleVerdict.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Whether an Apple chip's clocks are being held down by heat. One verdict for the Mac app (live, replay
//             and remote pages) and the iPhone app.
//  Notes:     Throttling is demand without response: the clock well below its reference is the missing response;
//             a hot die and real work are the demand.
//             ⚠️ The heat condition is the DIE TEMPERATURE, not thermal pressure alone, which lags: it stays "fair"
//             for a while after a heavy run, when the clock has already dropped because nothing asks for more.
//
import Foundation

public enum ThrottleVerdict {
    /// - usage: 0…1. `clockPeakMHz`: the highest GPU clock the machine has shown recently.
    /// - celsius: the hotter of the GPU and CPU die; the GPU sensor is absent on some machines.
    ///
    /// Measured, the two cases separate cleanly on temperature and not on utilisation: cooling down
    /// read 63 % at 0.4 W and 57 °C, a genuine throttle read 97 % at 39 W and 100 °C. **Utilisation is
    /// not demand** — 0.4 W is not a GPU being held back — which is why the watts are checked as well.
    public static func gpu(usage: Double, watts: Double, clockMHz: Double, clockPeakMHz: Double,
                           celsius: Double, pressure: ThermalSample.Pressure) -> Bool {
        clockPeakMHz > 0
            && celsius >= ThermalLimits.warnCelsius
            && usage > 0.3
            && watts > 1.0
            && pressure != .nominal
            && clockMHz < 0.85 * clockPeakMHz
    }

    /// - usage: the P-cluster's, 0…1. `clockMaxMHz`: the chip's top DVFS step, 0 when unknown.
    ///
    /// Cooling down after a run read 37 % busy at 60 °C; a genuine throttle read 41 % at 93 °C. Power is
    /// not used here: the P-cluster rail spikes on short bursts and reads high on an otherwise idle machine.
    public static func cpu(usage: Double, clockMHz: Double, clockMaxMHz: Double,
                           celsius: Double, pressure: ThermalSample.Pressure) -> Bool {
        clockMaxMHz > 0
            && celsius >= ThermalLimits.warnCelsius
            && usage > 0.3
            && pressure != .nominal
            && clockMHz < 0.85 * clockMaxMHz
    }

    /// How far a clock sits below its reference (0…1; 0 when at or above it, or when it is unknown).
    public static func clockDrop(clockMHz: Double, referenceMHz: Double) -> Double {
        guard referenceMHz > 0, clockMHz < referenceMHz else { return 0 }
        return 1 - clockMHz / referenceMHz
    }

    /// A throttled P-cluster's row: "1203 / 3228 MHz · −63% (thermal)".
    public static func ceilingText(clockMHz: Double, clockMaxMHz: Double) -> String {
        String(format: "%.0f / %.0f MHz · −%.0f%% (thermal)", clockMHz, clockMaxMHz,
               clockDrop(clockMHz: clockMHz, referenceMHz: clockMaxMHz) * 100)
    }
}

public extension TemperatureSample {
    /// The hotter of the CPU's average and its hottest sensor.
    var dieCelsius: Double { max(cpuMaxCelsius, cpuCelsius) }
}

public extension MachineMetrics {
    /// The chip's top P-cluster step; 0 from an agent that doesn't send the table.
    var cpuClockMaxMHz: Double { cpu.pFreqsMHz?.max() ?? 0 }

    var cpuThrottling: Bool {
        ThrottleVerdict.cpu(usage: (cpu.pUsagePercent ?? cpu.usagePercent) / 100, clockMHz: cpu.pFreqMHz ?? 0,
                            clockMaxMHz: cpuClockMaxMHz, celsius: temperatureSample.dieCelsius,
                            pressure: thermalSample.pressure)
    }

    var gpuThrottling: Bool {
        guard let apple, let g = gpus.first else { return false }
        let temperature = temperatureSample
        return ThrottleVerdict.gpu(usage: g.utilizationPercent / 100, watts: apple.power.gpuWatts,
                                   clockMHz: g.freqMHz ?? 0, clockPeakMHz: apple.gpuClockPeakMHz ?? 0,
                                   celsius: max(temperature.gpuCelsius, temperature.dieCelsius),
                                   pressure: thermalSample.pressure)
    }
}
