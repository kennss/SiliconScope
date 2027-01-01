//
//  File:      TileGridTest.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Where the tiles of a grid go, and what moving one does to the order.
//  Notes:     Sizes are those of a phone's page, in dp.
//
package ai.calidalab.siliconscope.ui

import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.height
import androidx.compose.ui.unit.width
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class TileGridTest {
    @Test fun tilesFillThePage() {
        val upright = slots(4, isWide = true, 350.dp, 680.dp)
        assertTrue(upright.all { it.width == 350.dp && it.left == 0.dp })
        assertEquals(680f, upright.last().bottom.value, 0.01f)
        assertEquals(8f, (upright[1].top - upright[0].bottom).value, 0.01f)
        val onItsSide = slots(4, isWide = true, 700.dp, 300.dp)
        assertEquals(listOf(0f, 354f, 0f, 354f), onItsSide.map { it.left.value })
    }

    @Test fun aShortLastRowSharesTheWidth() {
        val slots = slots(5, isWide = true, 700.dp, 300.dp)   // three, then two
        assertEquals(700f, slots[2].right.value, 0.01f)
        assertEquals(346f, slots[4].width.value, 0.01f)
        assertEquals(700f, slots[4].right.value, 0.01f)
    }

    @Test fun tooManyTilesRunPastThePage() {
        val slots = slots(14, isWide = true, 350.dp, 600.dp)
        assertEquals(112f, slots[0].height.value, 0.01f)
        assertTrue(slots.last().bottom > 600.dp)
    }

    @Test fun aMovedTilePushesTheOthersAlong() {
        val order = listOf("a", "b", "c", "d")
        assertEquals(listOf("b", "c", "a", "d"), order.moved("a", 2))
        assertEquals(listOf("d", "a", "b", "c"), order.moved("d", 0))
        assertEquals(order, order.moved("b", 1))
    }
}
