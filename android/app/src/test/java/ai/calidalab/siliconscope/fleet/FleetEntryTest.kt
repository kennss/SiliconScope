//
//  File:      FleetEntryTest.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Pins what the viewer may say about a machine, and for how long it may show readings it can no longer
//             refresh.
//  Notes:     The cases of FleetEntryTests.swift.
//
package ai.calidalab.siliconscope.fleet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class FleetEntryTest {
    private val timeout = FleetFetchException.Failed("timed out")
    private val grace = FleetEntry.graceMs(3_000)
    private fun entry(lastSeen: Long? = null) = FleetEntry(FleetTarget(FleetAddress("box", "10.0.0.1", 7799), null, null), lastSeen = lastSeen)
    private val live = entry().received(machine(hostname = "box-1"), NOW)
    private fun FleetEntry.failed(after: Long, e: FleetFetchException = timeout) = failed(e, NOW + after, 3_000)
    private fun FleetEntry.says(after: Long = 0) = problemText(NOW + after, is24Hour = true)

    @Test fun anAnswerMakesItLive() {
        assertEquals(FleetStatus.CONNECTING, entry().status)
        assertEquals(FleetStatus.LIVE, live.status)
        assertEquals(NOW, live.lastSeen)
        assertNull(live.says())
    }

    /** One lost request is not an outage, and the readings are still recent enough to show. */
    @Test fun oneFailureWithinTheGraceKeepsTheReadings() {
        assertEquals(FleetStatus.LIVE, live.failed(grace).status)
        assertNotNull(live.failed(grace).metrics)
        assertEquals("asked less often, they may be older", FleetStatus.LIVE, live.failed(timeout, NOW + 22_000, 10_000).status)
    }

    @Test fun silencePastTheGraceDropsTheReadings() {
        val e = live.failed(grace + 1)
        assertEquals(FleetStatus.NO_RESPONSE, e.status)
        assertNull(e.metrics)
        assertEquals("the name must not change when the readings go", "box-1", e.displayName)
        assertTrue(e.says(60_000)!!.startsWith("No response · last seen "))
    }

    /** Never reached: a setup problem, so the transport's own words are what helps. */
    @Test fun neverReachedShowsTheError() {
        assertEquals("timed out", entry().failed(0).says())
    }

    @Test fun downSinceBeforeThisLaunchStillSaysWhen() {
        assertTrue(entry(NOW).failed(7_200_000).says(7_200_000)!!.startsWith("No response · last seen "))
    }

    /** No grace for these two: the machine answered, and the answer was no. */
    @Test fun refusalsDropTheReadingsAtOnce() {
        val unpaired = live.failed(3_000, FleetFetchException.Unauthorized())
        assertEquals(FleetStatus.PAIRING_REQUIRED, unpaired.status)
        assertNull(unpaired.metrics)
        val rekeyed = live.failed(3_000, FleetFetchException.CertificateMismatch())
        assertEquals(FleetStatus.CERTIFICATE_CHANGED, rekeyed.status)
        assertNull(rekeyed.metrics)
    }

    @Test fun itRecovers() {
        val e = live.failed(60_000).received(machine(), NOW + 63_000)
        assertEquals(FleetStatus.LIVE, e.status)
        assertNull(e.error)
    }

    /** The app reopened after an hour: hour-old readings may stay on screen but are not live. */
    @Test fun readingsFromBeforeAPauseAreNotLive() {
        assertEquals(FleetStatus.LIVE, live.resumed(NOW + 5_000, 3_000).status)
        val e = live.resumed(NOW + 3_600_000, 3_000)
        assertEquals(FleetStatus.CONNECTING, e.status)
        assertNotNull(e.metrics)
        assertNull(e.failed(3_606_000).metrics)
    }

    @Test fun lastSeenNamesTheDayWhenItWasNotToday() {
        val e = entry(NOW)
        assertTrue(Regex("\\d\\d:\\d\\d").matches(e.lastSeenText(NOW, true)!!))
        assertTrue(Regex("\\d{1,2}:\\d\\d [AP]M").matches(e.lastSeenText(NOW, false)!!))
        assertTrue(Regex("\\w{3} \\d{1,2} at \\d\\d:\\d\\d").matches(e.lastSeenText(NOW + 3 * 86_400_000L, true)!!))
    }
}
