//
//  File:      FleetReadoutTest.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The wording of readings, rounding included, and which of a Mac's watts may be shown as readings.
//  Notes:     The cases of FleetReadoutTests.swift and RemoteSampleTests.swift.
//
package ai.calidalab.siliconscope.fleet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class FleetReadoutTest {
    private fun nvidia(reasons: List<String>? = null, limit: Double = 390.0) = card(load = 97.0, celsius = 71.0).copy(
        powerDrawW = 349.6, powerLimitW = limit, memUtilPercent = 63.0, smClockMHz = 1800.0, smClockMaxMHz = 2130.0,
        pstate = "P2", fanPercent = 78.0, decoderPercent = 12.0, throttleReasons = reasons,
    )

    /** As C's printf rounds, which the Swift apps use: ties to even, on the exact binary value. */
    @Test fun numbersRoundAsInTheSwiftApps() {
        assertEquals(listOf("0", "2", "2", "4"), listOf(0.5, 1.5, 2.5, 3.5).map { fixed(it) })
        assertEquals("0.12", fixed(0.125, 2))
        assertEquals("1.1", fixed(1.05, 1))   // 1.05 is stored a little above
        assertEquals("—", fixed(Double.NaN))
    }

    @Test fun wattsPrecision() {
        assertEquals(listOf("0.0", "9.9", "10", "388"), listOf(0.04, 9.94, 9.96, 387.6).map(FleetReadout::watts))
    }

    @Test fun units() {
        assertEquals(listOf("512 B/s", "2 KB/s", "3.1 MB/s", "1.2 GB/s"), listOf(512.0, 2000.0, 3.1e6, 1.2e9).map(::formatRate))
        assertEquals("2.26 / 4.00 TB", formatBytesOfTotal(2_255_158_904_222, 3_996_329_328_640))
        assertEquals("60 / 500 GB", formatBytesOfTotal(60_000_000_000, 500_000_000_000))
        assertEquals(listOf("356 MB", "10.8 GB"), listOf(356L shl 20, 11_107L shl 20).map(::formatProcessMemory))
    }

    @Test fun aMacsWattsSayHowTheyWereMeasured() {
        fun power(a: FleetApple) = a.powerSample
        assertEquals("unknown is not zero", "—", power(apple(window = 0.0)).gpuText)
        assertEquals("the GPU's own clock", "0.3 W", power(apple(window = 0.0, gpuWindow = 2.0, gpuWatts = 0.3)).gpuText)
        assertEquals("~5.0 W", power(apple(window = 1800.0, gpuWatts = 5.0)).gpuText)
        assertEquals(null to "20.0 W", power(apple(soc = 20.0)).headerFigure)
        assertEquals("system" to "39.9 W", power(apple(window = 0.0, system = 39.9)).headerFigure)
        assertEquals("power pending" to "—", power(apple(window = 0.0)).headerFigure)
        assertEquals("avg over 30 min" to "~20.0 W", power(apple(window = 1800.0, soc = 20.0)).headerFigure)
    }

    @Test fun bandwidthLanesAreReadingsOnlyWhereTheyWereRead() {
        val split = FleetBandwidth(6.0, 41.0, 0.0, 2.0, 52.0, isEstimated = false, aneGBs = 3.0)
        assertEquals(listOf("41 GB/s", "0.0 GB/s", "52 GB/s"), listOf(split.laneText(split.gpuGBs), split.mediaText, split.totalText))
        val total = FleetBandwidth(0.0, 0.0, 0.0, 0.0, 737.0, isEstimated = true)
        assertEquals(listOf("—", "737 GB/s"), listOf(total.mediaText, total.totalText))
        assertEquals("< 128 GB/s", total.copy(totalGBs = 0.0, belowGBs = 128.0).totalText)
    }

    @Test fun gpuDetailListsWhatTheCardReports() {
        val lines = FleetReadout.gpuDetail(nvidia(emptyList()))
        assertEquals(listOf("Memory bandwidth", "Core clock", "Fan", "NVENC / NVDEC", "Clocks held by"), lines.map { it.key })
        assertEquals(listOf("63% busy", "1800 / 2130 MHz · P2", "78%", "— / 12%", "nothing"), lines.map { it.value })
        assertFalse("not said is not nothing", FleetReadout.gpuDetail(nvidia()).any { it.key == "Clocks held by" })
        assertEquals(listOf("350 / 390 W", "350 W"), listOf(nvidia(), nvidia(limit = 0.0)).map(FleetReadout::gpuPower))
    }

    @Test fun whatHoldsTheClocksDownIsFlaggedByItsCause() {
        fun level(vararg reasons: String) = FleetReadout.gpuDetail(nvidia(reasons.toList())).last().level
        assertEquals(FleetReading.Level.NORMAL, level("power cap"))
        assertEquals(FleetReading.Level.WARN, level("power cap", "thermal (software)"))
        assertEquals(FleetReading.Level.CRITICAL, level("thermal (software)", "hardware slowdown"))
    }

    @Test fun hardware() {
        val mac = FleetCPU(10, 0.0, 0.0, eCores = 2, pCores = 8, eLevelName = "Efficiency", pLevelName = "Performance")
        assertEquals("10 cores 2E+8P · 64 GB RAM", FleetReadout.hardware(machine("mac", cpu = mac, apple = apple())))
        assertEquals("8 cores · 64 GB RAM · RTX 3090 24 GB", FleetReadout.hardware(machine(gpus = listOf(card()))))
        assertEquals("8 cores · 64 GB RAM · 2× RTX 3090 24 GB", FleetReadout.hardware(machine(gpus = listOf(card(), card(1)))))
        assertEquals("6 Super + 12 Performance", CoreLevels(6, 12, "Super", "Performance").summary)
    }

    @Test fun ageIsCoarse() {
        assertEquals(listOf("just now", "3 min ago", "2 h ago", "2 d ago"), listOf(10L, 200, 7300, 200_000).map { FleetReadout.age(it * 1000) })
    }

    @Test fun throttlingIsDemandWithoutResponse() {
        fun mac(celsius: Double, clock: Double) = machine(
            "mac", listOf(card(load = 95.0).copy(freqMHz = clock * 1296 / 3228)),
            cpu = FleetCPU(10, 80.0, 1.0, pUsagePercent = 90.0, pFreqMHz = clock, pFreqsMHz = listOf(600.0, 3228.0)),
            thermal = FleetThermal("serious", celsius - 5, celsius), apple = apple(gpuWatts = 30.0, clockPeak = 1296.0),
        )
        for ((celsius, clock, expected) in listOf(Triple(97.0, 1500.0, true), Triple(97.0, 3200.0, false), Triple(60.0, 1500.0, false))) {
            assertEquals(expected, mac(celsius, clock).cpuThrottling)
            assertEquals(expected, mac(celsius, clock).gpuThrottling)
        }
        assertTrue(mac(97.0, 1203.0).cpuCeilingText.startsWith("1203 / 3228 MHz · −63%"))
    }
}
