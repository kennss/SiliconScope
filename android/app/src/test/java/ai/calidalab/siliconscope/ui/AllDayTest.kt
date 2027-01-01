//
//  File:      AllDayTest.kt
//  Created:   2027-01-02
//  Updated:   2027-01-02
//  Developer: Kennt Kim / Calida Lab
//  Overview:  When a screen that is kept on goes dark and comes back, that its picture never stays in one place, and
//             how far a tile keeps from the display's rounded corners.
//  Notes:     Virtual time. snapshotFlow needs to be told about changes, as no frame clock runs here.
//
package ai.calidalab.siliconscope.ui

import androidx.compose.runtime.snapshots.Snapshot
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class AllDayTest {
    @Test fun anUntouchedScreenGoesDarkUntilItIsTouched() = runTest {
        val allDay = AllDay { testScheduler.currentTime }
        fun run(ms: Long) { Snapshot.sendApplyNotifications(); advanceTimeBy(ms); runCurrent() }
        val job = launch { allDay.run() }
        run(AllDay.DIM_AFTER_MS - 1_000)
        assertFalse(allDay.isDim)
        allDay.touched()
        run(AllDay.DIM_AFTER_MS - 1_000)
        assertFalse("a touch starts the wait again", allDay.isDim)
        run(1_000)
        assertTrue(allDay.isDim)
        allDay.touched()
        assertFalse(allDay.isDim)
        run(AllDay.DIM_AFTER_MS)
        assertTrue("and again", allDay.isDim)
        job.cancel()
        runCurrent()
        assertFalse("not once the screen may turn off by itself", allDay.isDim || allDay.isOn)
    }

    @Test fun thePictureMovesEveryMinute() = runTest {
        val allDay = AllDay { testScheduler.currentTime }
        val job = launch { allDay.run() }
        val places = List(9) { runCurrent(); allDay.shift.also { advanceTimeBy(AllDay.STEP_MS) } }
        assertEquals(9, places.toSet().size)
        job.cancel()
    }

    @Test fun tilesStayClearOfRoundedCorners() {
        assertEquals("a square display", 0f, clearOfCorner(0f, 10f, 12f), 0f)
        assertEquals("already clear at the side", 0f, clearOfCorner(40f, 28f, 12f), 0f)
        val reach = 40f - 12f
        val below = clearOfCorner(40f, 10f, 12f)
        assertEquals("touches the display's corner", reach * reach, (reach - 10f) * (reach - 10f) + (reach - below) * (reach - below), 0.01f)
    }
}
