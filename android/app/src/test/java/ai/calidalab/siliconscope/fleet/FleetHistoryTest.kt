//
//  File:      FleetHistoryTest.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What a machine's charts are drawn from: moments that were not measured are gaps, never zeros.
//  Notes:     The cases of FleetMultiGPUTests.swift and FleetTrafficTests.swift that are about history.
//
package ai.calidalab.siliconscope.fleet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class FleetHistoryTest {
    private fun box(vararg gpus: FleetGPU) = FleetSample.of(machine(gpus = gpus.toList()))

    /** The indices shift when a card leaves, its UUID doesn't. */
    @Test fun aCardKeepsItsOwnHistory() {
        val a = card(0, load = 90.0).copy(uuid = "a")
        val b = card(1, load = 10.0).copy(uuid = "b")
        val history = listOf(box(a, b), box(b.copy(index = 0)))
        assertEquals(listOf(0.1, 0.1), history.gpuLoad(b))
        assertEquals(0.9, history.gpuLoad(a)[0], 0.0)
        assertTrue("not an idle card", history.gpuLoad(a)[1].isNaN())
        assertEquals(listOf(0.9, 0.1), history.trace(FleetSummary.Kind.GPU))
    }

    @Test fun aGapIsAGapInEveryTrace() {
        val history = listOf(FleetSample.of(decode(sample("mac"))), FleetSample.GAP)
        for (trace in listOf(history.trace(FleetSummary.Kind.CPU)!!, history.trace(FleetSummary.Kind.VRAM)!!, history.mac { it.down }, history.sensorMax(SensorCategory.CPU))) {
            assertTrue(trace[0].isFinite())
            assertTrue(trace[1].isNaN())
        }
        assertEquals("gaps don't count", history.trace(FleetSummary.Kind.CPU)!![0], history.trace(FleetSummary.Kind.CPU)!!.peak(), 0.0)
        assertNull("a disk fills over days", history.trace(FleetSummary.Kind.DISK))
    }

    @Test fun unknownPowerIsNotAnIdleNeuralEngine() {
        fun ane(window: Double?, active: Double? = null) =
            FleetSample.of(machine("mac", apple = apple(window = window).copy(aneWatts = 0.5, aneActiveFraction = active))).ane
        assertEquals(0.5, ane(null), 0.0)
        assertTrue(ane(0.0).isNaN())
        assertEquals("residency needs no watts", 0.25, ane(0.0, 0.25), 0.0)
    }

    @Test fun aMediaEngineThatWasNotMeasuredIsAGap() {
        fun media(b: FleetBandwidth) = FleetSample.of(machine("mac", apple = apple(bandwidth = b))).mac!!.media
        assertEquals(0.0, media(FleetBandwidth(6.0, 1.0, 0.0, 2.0, 9.0, isEstimated = false)), 0.0)
        assertTrue(media(FleetBandwidth(0.0, 0.0, 0.0, 0.0, 737.0, isEstimated = true)).isNaN())
    }
}
