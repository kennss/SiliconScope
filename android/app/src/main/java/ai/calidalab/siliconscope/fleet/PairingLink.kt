//
//  File:      PairingLink.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Reads the one-line handoff an agent installer prints:
//             `sscope://pair?name=…&host=…&port=7799&token=…&tailnet=…`. Counterpart of PairingLink.swift.
//  Notes:     `name` is the agent's mDNS instance name and the key its token is stored under, so it must come
//             through byte for byte, spaces and Hangul included. A "+" is a plus, not a space: the link is
//             percent-encoded, not form-encoded. The token is a secret, so toString() leaves it out.
//
package ai.calidalab.siliconscope.fleet

import java.net.URLDecoder

/**
 * [tailnetAddress]: where the machine is on Tailscale, "host:port" like MachineMetrics.tailnetAddress. [host] is its
 * address at home, which a phone on mobile data can't reach.
 */
data class PairingLink(
    val name: String, val host: String, val port: Int, val token: String, val tailnetAddress: String? = null,
) {
    override fun toString() = "PairingLink(name=$name, host=$host, port=$port)"

    companion object {
        const val DEFAULT_PORT = 7799
        private val shape = Regex("^sscope://pair/?\\?([^#]*)(#.*)?$", RegexOption.IGNORE_CASE)

        /** null when the text isn't a pairing link, so a plain host name still works. */
        fun parse(raw: String): PairingLink? {
            val query = shape.find(raw.trim())?.groupValues?.get(1) ?: return null
            val values = mutableMapOf<String, String>()
            for (pair in query.split('&')) {
                val key = decode(pair.substringBefore('=')) ?: return null
                val value = decode(pair.substringAfter('=', "")) ?: return null
                if (value.isNotEmpty()) values[key] = value
            }
            val host = values["host"] ?: return null
            val token = values["token"] ?: return null
            return PairingLink(
                values["name"] ?: host, host, values["port"]?.toIntOrNull() ?: DEFAULT_PORT, token, values["tailnet"],
            )
        }

        private fun decode(text: String): String? =
            try {
                URLDecoder.decode(text.replace("+", "%2B"), "UTF-8")
            } catch (_: IllegalArgumentException) {
                null
            }
    }
}
