//
//  File:      FleetAddress.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Where each machine is asked. One machine can be known by several addresses at once; this picks
//             one per machine, so the list has one row for it at home and away. Counterpart of
//             FleetAddress.swift, rule for rule.
//  Notes:     The name is the identity: it keys the token and the pinned certificate, so two addresses with
//             the same name are the same machine. Pure, so the rules are testable without a network.
//
package ai.calidalab.siliconscope.fleet

import kotlinx.serialization.Serializable

@Serializable
data class FleetAddress(val name: String, val host: String, val port: Int) {
    companion object {
        /**
         * One address per machine, by name. Best is the one seen on this network now. Then the one the user added.
         * Then, while this phone is on a tailnet, the one the machine [reported] for itself there. Last the
         * [remembered] one, which is only where it was last time.
         *
         * An added address that means something only on its own network (192.168…) gives way to the reported one:
         * away from that network it leads nowhere, and there the machine is seen anyway.
         *
         * [hidden] are machines the user took off the list. They are left out, unless the user has since added an
         * address for one, which says they want it.
         */
        fun list(
            discovered: List<FleetAddress>,
            added: List<FleetAddress>,
            reported: List<FleetAddress> = emptyList(),
            remembered: List<FleetAddress>,
            hidden: Set<String>,
            tailnetIsUp: Boolean = false,
        ): List<FleetAddress> {
            val byName = mutableMapOf<String, FleetAddress>()
            for (a in remembered) if (a.name !in hidden) byName[a.name] = a
            for (a in reported) if (a.name !in hidden && (tailnetIsUp || a.name !in byName)) byName[a.name] = a
            for (a in added) {
                val onTailnet = if (tailnetIsUp && isLocal(a.host)) reported.firstOrNull { it.name == a.name } else null
                byName[a.name] = onTailnet ?: a
            }
            for (a in discovered) if (a.name !in hidden || a.name in byName) byName[a.name] = a
            return byName.values.sortedBy { it.name }
        }

        /** Whether [host] leads to the machine only on its own network: a private or link-local IPv4, or an mDNS name. */
        fun isLocal(host: String): Boolean {
            if (host.lowercase().endsWith(".local")) return true
            val ip = Tailnet.ipv4(host) ?: return false
            return ip shr 24 == 10L || ip shr 20 == 0xAC1L || ip shr 16 == 0xC0A8L || isLinkLocal(host)
        }

        /** An address on an unconfigured network: good while it lasts, never worth remembering. */
        fun isLinkLocal(host: String): Boolean = host.startsWith("169.254.")
    }
}
