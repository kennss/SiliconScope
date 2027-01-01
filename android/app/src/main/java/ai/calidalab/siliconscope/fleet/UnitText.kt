//
//  File:      UnitText.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Numbers, bytes and transfer rates as text, worded as in the Swift apps. Counterpart of
//             UnitText.swift.
//  Notes:     fixed() rounds as C's printf does (the exact binary value, ties to even). Java's String.format rounds
//             ties up, and the two phones would then disagree about the same reading.
//             Disks and transfers count in powers of 1000, as disk makers do; memory in powers of 1024.
//
package ai.calidalab.siliconscope.fleet

import java.math.BigDecimal
import java.math.RoundingMode

const val GIB = 1_073_741_824.0

/** C's "%.[decimals]f". */
fun fixed(v: Double, decimals: Int = 0): String =
    if (v.isNaN() || v.isInfinite()) "—" else BigDecimal(v).setScale(decimals, RoundingMode.HALF_EVEN).toPlainString()

/** "3.1 MB/s" */
fun formatRate(bytesPerSec: Double): String {
    val v = maxOf(0.0, bytesPerSec)
    return when {
        v >= 1e9 -> fixed(v / 1e9, 1) + " GB/s"
        v >= 1e6 -> fixed(v / 1e6, 1) + " MB/s"
        v >= 1e3 -> fixed(v / 1e3) + " KB/s"
        else -> fixed(v) + " B/s"
    }
}

/** MB under a gigabyte, GB with one decimal above, so the table's column stays narrow. */
fun formatProcessMemory(bytes: Long): String {
    val mb = maxOf(0, bytes) / (1024.0 * 1024.0)
    return if (mb >= 1024) fixed(mb / 1024, 1) + " GB" else fixed(mb) + " MB"
}

/** "2.39 / 4.00 TB": a part and its whole in one unit, the whole's, so the two compare directly. */
fun formatBytesOfTotal(part: Long, total: Long): String {
    val (scale, unit, decimals) = when {
        total >= 1_000_000_000_000 -> Triple(1e12, "TB", 2)
        total >= 1_000_000_000 -> Triple(1e9, "GB", 0)
        total >= 1_000_000 -> Triple(1e6, "MB", 0)
        else -> Triple(1.0, "B", 0)
    }
    return "${fixed(maxOf(0, part) / scale, decimals)} / ${fixed(maxOf(0, total) / scale, decimals)} $unit"
}
