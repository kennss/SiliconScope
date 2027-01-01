//
//  File:      Tailnet.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Whether an address belongs to a Tailscale network, and reading the one a machine reports for
//             itself. Counterpart of Tailnet.swift.
//  Notes:     Tailscale uses 100.64.0.0/10 and fd7a:115c:a1e0::/48. The first is also the carriers' shared
//             range, so whether THIS phone is on a tailnet is decided from its VPN network only (PhoneNetwork).
//             Nothing here resolves a name: java.net.InetAddress would ask DNS for anything it can't parse.
//
package ai.calidalab.siliconscope.fleet

object Tailnet {
    /** Whether [host] can only be reached over Tailscale: a tailnet IP, or a full MagicDNS name. */
    fun contains(host: String): Boolean {
        val text = host.lowercase()
        if (text.endsWith(".ts.net")) return true
        ipv4(text)?.let { return it and 0xFFC0_0000L == 0x6440_0000L }
        return text.startsWith("fd7a:115c:a1e0:") && isIPv6(text)
    }

    /**
     * Reads what an agent said in `tailnetAddress`. Only a tailnet address is taken: a machine may say where it
     * is on the tailnet, not send its viewers anywhere else.
     */
    fun endpoint(text: String): Pair<String, Int>? {
        val colon = text.lastIndexOf(':')
        if (colon < 0) return null
        val port = text.substring(colon + 1).toIntOrNull()?.takeIf { it in 1..65535 } ?: return null
        val host = text.substring(0, colon).trim('[', ']')
        return if (contains(host)) host to port else null
    }

    /** The address as an unsigned 32-bit number, or null when [text] isn't a dotted IPv4 address. */
    fun ipv4(text: String): Long? {
        val parts = text.split('.')
        if (parts.size != 4) return null
        return parts.fold(0L) { sum, part ->
            if (part.isEmpty() || part.length > 3 || !part.all { it in '0'..'9' }) return null
            val byte = part.toInt()
            if (byte > 255) return null
            (sum shl 8) or byte.toLong()
        }
    }

    private fun isIPv6(text: String): Boolean {
        val halves = text.split("::")
        if (halves.size > 2) return false
        val groups = halves.flatMap { if (it.isEmpty()) emptyList() else it.split(':') }
        if (!groups.all { g -> g.length in 1..4 && g.all { it in '0'..'9' || it in 'a'..'f' } }) return false
        return if (halves.size == 2) groups.size <= 7 else groups.size == 8
    }
}
