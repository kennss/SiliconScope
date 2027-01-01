//
//  File:      QRCodeFinder.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Finds the QR code in a camera picture and reads its text.
//  Notes:     ZXing does the reading. Only the brightness of the picture is needed, which is the first plane of the
//             camera's YUV. A code is found whichever way up it is.
//             A picture is read at half its size, then whole. A code far away needs every pixel; one close by is missed
//             in a large picture, because ZXing compares each pixel with its surroundings only 40 pixels wide.
//
package ai.calidalab.siliconscope.ui

import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import com.google.zxing.BinaryBitmap
import com.google.zxing.DecodeHintType
import com.google.zxing.PlanarYUVLuminanceSource
import com.google.zxing.ReaderException
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.qrcode.QRCodeReader

object QRCodeFinder {
    /** Without it a large picture is searched only every dozen rows or so, which steps over a small code. */
    private val everywhere = mapOf(DecodeHintType.TRY_HARDER to true)

    /** [rowStride]: bytes from one row to the next, at least [width]. null when there is no readable code in the picture. */
    fun find(brightness: ByteArray, width: Int, height: Int, rowStride: Int): String? =
        read(halved(brightness, width, height, rowStride), width / 2, height / 2, width / 2)
            ?: read(brightness, width, height, rowStride)

    private fun read(brightness: ByteArray, width: Int, height: Int, rowStride: Int): String? {
        val picture = PlanarYUVLuminanceSource(brightness, rowStride, height, 0, 0, width, height, false)
        return try {
            QRCodeReader().decode(BinaryBitmap(HybridBinarizer(picture)), everywhere).text
        } catch (_: ReaderException) {
            null   // no code, or one that is blurred or cut off: the next picture may have it
        }
    }

    /** Each pixel the average of four. */
    private fun halved(from: ByteArray, width: Int, height: Int, rowStride: Int): ByteArray {
        val half = ByteArray(width / 2 * (height / 2))
        var to = 0
        for (y in 0 until height / 2) {
            var i = y * 2 * rowStride
            repeat(width / 2) {
                val sum = (from[i].toInt() and 0xFF) + (from[i + 1].toInt() and 0xFF) +
                    (from[i + rowStride].toInt() and 0xFF) + (from[i + rowStride + 1].toInt() and 0xFF)
                half[to++] = (sum / 4).toByte()
                i += 2
            }
        }
        return half
    }
}

/** Reports each code once while it stays in view: the camera delivers many pictures a second. Called on a thread of its own. */
class CodeAnalyzer(private val onCode: (String) -> Unit) : ImageAnalysis.Analyzer {
    private var lastCode: String? = null
    private var brightness = ByteArray(0)

    override fun analyze(image: ImageProxy) = image.use {
        val plane = it.planes[0]
        // The last row may come without its padding, so the buffer can be shorter than the rows times the stride.
        val size = plane.rowStride * it.height
        if (brightness.size != size) brightness = ByteArray(size)
        plane.buffer.get(brightness, 0, minOf(size, plane.buffer.remaining()))
        val code = QRCodeFinder.find(brightness, it.width, it.height, plane.rowStride)
        if (code != null && code != lastCode) {
            lastCode = code
            onCode(code)
        }
    }
}
