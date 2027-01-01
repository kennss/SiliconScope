//
//  File:      FleetAddressTest.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Which address a machine is asked at, and that it is listed once: seen on this network, added by the
//             user, reported by the machine, remembered from last time, or taken off the list. Also which addresses
//             count as Tailscale ones, and reading a pairing link.
//  Notes:     The cases of FleetAddressTests.swift and PairingLinkTests.swift.
//
package ai.calidalab.siliconscope.fleet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class FleetAddressTest {
    private fun at(name: String, host: String) = FleetAddress(name, host, 7799)

    @Test fun aMachineWithSeveralAddressesIsListedOnceAtTheBestOne() {
        val added = listOf(at("gpu", "100.101.102.103"))
        val remembered = listOf(at("gpu", "192.168.0.4"))
        assertEquals(listOf(at("gpu", "192.168.0.9")), FleetAddress.list(listOf(at("gpu", "192.168.0.9")), added, emptyList(), remembered, emptySet()))
        assertEquals(added, FleetAddress.list(emptyList(), added, emptyList(), remembered, emptySet()))
    }

    @Test fun aRememberedMachineStaysListedWhileItIsNotHere() {
        val list = FleetAddress.list(listOf(at("mac", "192.168.0.2")), emptyList(), emptyList(), listOf(at("nas", "192.168.0.3")), emptySet())
        assertEquals(listOf("mac", "nas"), list.map { it.name })
    }

    /** Paired at home, so the only address anyone entered is the one it has there. */
    @Test fun awayFromHomeAMachineIsAskedAtTheTailnetAddressItReported() {
        fun host(added: String? = null, here: Boolean = false, tailscale: Boolean) = FleetAddress.list(
            discovered = if (here) listOf(at("gpu", "192.168.0.9")) else emptyList(),
            added = listOfNotNull(added?.let { at("gpu", it) }), reported = listOf(at("gpu", "100.101.102.103")),
            remembered = listOf(at("gpu", "192.168.0.4")), hidden = emptySet(), tailnetIsUp = tailscale,
        ).single().host
        assertEquals("100.101.102.103", host(tailscale = true))
        assertEquals("192.168.0.4", host(tailscale = false))
        assertEquals("at home it is asked directly", "192.168.0.9", host(here = true, tailscale = true))
        // The installer's first link carries the LAN address, which leads nowhere from outside.
        assertEquals("100.101.102.103", host("192.168.0.5", tailscale = true))
        assertEquals("192.168.0.5", host("192.168.0.5", tailscale = false))
        assertEquals("one that works from anywhere stays the user's choice", "gpu.example.com", host("gpu.example.com", tailscale = true))
    }

    @Test fun aRemovedMachineStaysOffTheListUntilItIsAdded() {
        val nas = at("nas", "192.168.0.3")
        fun list(added: List<FleetAddress>) = FleetAddress.list(listOf(nas), added, listOf(at("nas", "100.101.102.104")), listOf(nas), setOf("nas"), true)
        assertEquals(emptyList<FleetAddress>(), list(emptyList()))
        assertEquals(listOf(nas), list(listOf(at("nas", "100.101.102.104"))))
    }

    @Test fun localAddresses() {
        for (host in listOf("10.0.0.1", "172.16.0.1", "172.31.255.1", "192.168.1.2", "169.254.3.4", "Mac.local")) assertTrue(host, FleetAddress.isLocal(host))
        for (host in listOf("100.101.102.103", "172.32.0.1", "172.15.0.1", "192.169.0.1", "8.8.8.8", "gpu-box", "gpu.example.com")) assertFalse(host, FleetAddress.isLocal(host))
    }

    @Test fun readingAReportedTailnetAddress() {
        assertEquals("100.101.102.103" to 7799, Tailnet.endpoint("100.101.102.103:7799"))
        assertEquals("fd7a:115c:a1e0::1" to 7799, Tailnet.endpoint("[fd7a:115c:a1e0::1]:7799"))
        for (text in listOf("", "100.101.102.103", "100.101.102.103:", "100.101.102.103:0", "100.101.102.103:70000", "192.168.0.9:7799", "example.com:7799", "fd7a:115c:a1e0::")) {
            assertNull(text, Tailnet.endpoint(text))
        }
    }

    @Test fun tailnetAddresses() {
        for (host in listOf("100.64.0.0", "100.101.102.103", "100.127.255.255", "fd7a:115c:a1e0::1", "gpu-box.tail1234.ts.net", "GPU.Tail1234.TS.NET")) assertTrue(host, Tailnet.contains(host))
        for (host in listOf("100.63.255.255", "100.128.0.0", "192.168.0.9", "10.0.0.1", "fd7a:115c:a1e1::1", "fe80::1", "gpu-box", "gpu-box.local", "")) assertFalse(host, Tailnet.contains(host))
    }

    // Pairing links. The name is the key the token is stored under, so it must survive byte for byte.

    @Test fun aLinkKeepsAUnicodeName() {
        val link = PairingLink.parse("sscope://pair?name=Zo%C3%AB's%20MacBook%20Air&host=192.168.0.10&port=7799&token=a-b_c")
        assertEquals(PairingLink("Zoë's MacBook Air", "192.168.0.10", 7799, "a-b_c"), link)
    }

    @Test fun aLinkMayComeWithSpacesAroundItAndWithoutAPort() {
        assertEquals(PairingLink("box", "192.168.0.10", 7799, "t"), PairingLink.parse("\n  sscope://pair?name=box&host=192.168.0.10&port=7799&token=t  \n"))
        assertEquals(PairingLink("10.0.0.5", "10.0.0.5", 7799, "t"), PairingLink.parse("sscope://pair?host=10.0.0.5&token=t"))
    }

    @Test fun aLinkCarriesTheTailscaleAddressWhenThereIsOne() {
        assertEquals("100.101.102.103:7799", PairingLink.parse("sscope://pair?name=box&host=192.168.0.10&token=t&tailnet=100.101.102.103:7799")!!.tailnetAddress)
        assertNull(PairingLink.parse("sscope://pair?name=box&host=192.168.0.10&token=t")!!.tailnetAddress)
    }

    @Test fun otherTextIsNotALink() {
        for (text in listOf("192.168.0.10", "mybox.tailnet.ts.net", "https://example.com/pair?host=h&token=t", "sscope://other?host=h&token=t", "sscope://pair?host=h", "sscope://pair?token=t", "")) {
            assertNull(text, PairingLink.parse(text))
        }
    }

    @Test fun aLinksTokenIsNotPrinted() {
        assertFalse(PairingLink.parse("sscope://pair?host=h&token=secret").toString().contains("secret"))
    }
}
