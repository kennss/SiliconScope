//
//  File:      QRCodeFinderTest.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Reads a pairing link out of camera pictures of the code the Mac app draws.
//  Notes:     pairing-qr.txt was made by Core Image with the settings of QRCode.swift, one character per module, so
//             the encoder isn't the library under test.
//
package ai.calidalab.siliconscope.ui

import ai.calidalab.siliconscope.fleet.PairingLink
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class QRCodeFinderTest {
    private val modules = javaClass.getResource("/pairing-qr.txt")!!.readText().trim().lines()
    private val width = 2560
    private val height = 1440
    private val rowStride = 2624   // cameras pad their rows

    /** The code on a screen in a dim room, [turned] by quarters: dark grey on light grey, getting darker to one side. */
    private fun picture(turned: Int, scale: Int = 12): ByteArray {
        val n = modules.size
        val left = (width - n * scale) / 2
        val top = (height - n * scale) / 2
        return ByteArray(rowStride * height) { i ->
            val x = i % rowStride
            val y = i / rowStride
            val column = Math.floorDiv(x - left, scale)
            val row = Math.floorDiv(y - top, scale)
            val isDark = if (column in 0 until n && row in 0 until n) when (turned) {
                0 -> modules[row][column]
                1 -> modules[n - 1 - column][row]
                2 -> modules[n - 1 - row][n - 1 - column]
                else -> modules[column][n - 1 - row]
            } == '#' else true
            if (x >= width) 0 else ((if (isDark) 50 else 200) - x / 64).toByte()
        }
    }

    @Test fun readsTheLinkWhicheverWayUp() {
        for (turned in 0..3) {
            val text = QRCodeFinder.find(picture(turned), width, height, rowStride)
            val link = PairingLink.parse(text.orEmpty())
            assertEquals("turned $turned", "studio", link?.name)
            assertEquals("192.0.2.20", link?.host)
            assertEquals(7799, link?.port)
            assertEquals("0123456789abcdef".repeat(4), link?.token)
            assertEquals("100.64.0.20:7799", link?.tailnetAddress)
        }
    }

    /** From across the desk, where a module is 4 pixels, to a code that fills the picture. */
    @Test fun readsTheCodeFromFarAndNear() {
        for (scale in listOf(4, 5, 6, 9, 14, 20, 24)) {
            assertEquals("${scale} px", "studio", PairingLink.parse(QRCodeFinder.find(picture(0, scale), width, height, rowStride).orEmpty())?.name)
        }
    }

    @Test fun findsNothingInAPictureWithoutACode() {
        assertNull(QRCodeFinder.find(ByteArray(rowStride * height) { (it * 31 % 251).toByte() }, width, height, rowStride))
        assertNull(QRCodeFinder.find(ByteArray(rowStride * height), width, height, rowStride))
    }
}
