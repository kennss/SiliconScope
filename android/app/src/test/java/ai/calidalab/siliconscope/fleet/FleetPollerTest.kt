//
//  File:      FleetPollerTest.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The poller, driven in virtual time with machines that answer, hang or refuse on command: a silent one
//             must not slow the others, and one that goes quiet must lose its readings, leave a gap in its charts
//             and remember when it was last seen. Also pairing, adding and removing, and trying a machine's other
//             addresses.
//  Notes:     The cases of FleetPollerTests.swift, and the ones about addresses that only Android has.
//
package ai.calidalab.siliconscope.fleet

import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

private class FakeValues : KeyValues {
    val all = mutableMapOf<String, String>()
    override fun get(key: String) = all[key]
    override fun set(key: String, value: String?) { if (value == null) all.remove(key) else all[key] = value }
}

private class FakeVault : TokenVault {
    val tokens = mutableMapOf<String, String>()
    override fun load() = tokens.toMap()
    override fun put(name: String, token: String) { tokens[name] = token }
    override fun remove(name: String) { tokens.remove(name) }
}

private class FakeFinder : MachineFinder {
    var onChange: ((Surroundings) -> Unit)? = null
    val lookedAgain = mutableListOf<String>()
    override fun start(onChange: (Surroundings) -> Unit) { this.onChange = onChange }
    override fun stop() { onChange = null }
    override fun permissionChanged() = Unit
    override fun lookAgain(name: String) { lookedAgain += name }
}

@OptIn(ExperimentalCoroutinesApi::class)
private class Bench(private val test: TestScope, val values: FakeValues = FakeValues(), val vault: FakeVault = FakeVault()) {
    val finder = FakeFinder()
    val asked = mutableListOf<FleetTarget>()
    /** What each address does when asked. One that isn't here refuses the connection. */
    val answers = mutableMapOf<String, suspend (FleetTarget) -> MachineMetrics>()
    val store = FleetStore(values, vault, test.backgroundScope, StandardTestDispatcher(test.testScheduler))
    val poller = FleetPoller(
        test.backgroundScope, store, finder,
        { target, onNewPin ->
            asked += target
            val answer = answers[target.address.host] ?: throw FleetFetchException.Failed("refused")
            if (target.pin == null) onNewPin("pin-${target.name}")
            answer(target)
        },
        now = { NOW + test.testScheduler.currentTime },
    )

    fun here(vararg machines: Pair<String, List<String>>, tailscale: Boolean = false) {
        val found = machines.associate { (name, hosts) -> name to hosts.map { FleetAddress(name, it, 7799) } }
        finder.onChange!!(Surroundings(found.keys, found, tailscale))
        test.runCurrent()
    }

    fun start() { poller.start(); test.runCurrent() }
    fun run(ms: Long) { test.advanceTimeBy(ms); test.runCurrent() }
    fun entry(name: String) = poller.state.value.entries.first { it.pairingKey == name }
    fun names() = poller.state.value.entries.map { it.pairingKey }
    fun timesAsked(host: String) = asked.count { it.address.host == host }
}

class FleetPollerTest {
    private fun box(hostname: String = "box-1", tailnet: String? = null): suspend (FleetTarget) -> MachineMetrics = { machine(hostname = hostname, tailnetAddress = tailnet) }

    @Test fun aSilentMachineDoesNotHoldUpTheOthers() = runTest {
        val b = Bench(this)
        b.answers["1"] = box()
        b.answers["2"] = { awaitCancellation() }
        b.start()
        b.here("quick" to listOf("1"), "silent" to listOf("2"))
        b.run(12_000)
        assertEquals(5, b.timesAsked("1"))
        assertEquals("a poll still waiting for its answer is not repeated", 1, b.timesAsked("2"))
        assertEquals(FleetStatus.LIVE, b.entry("quick").status)
        assertEquals(FleetStatus.CONNECTING, b.entry("silent").status)
    }

    @Test fun aNewIntervalAppliesAtOnce() = runTest {
        val b = Bench(this)
        b.answers["1"] = box()
        b.poller.intervalMs = 60_000
        b.start()
        b.here("box" to listOf("1"))
        b.run(2_000)
        assertEquals(1, b.asked.size)
        b.poller.intervalMs = 1_000
        b.run(3_000)
        assertEquals(5, b.asked.size)
    }

    @Test fun nothingIsAskedWhileStopped() = runTest {
        val b = Bench(this)
        b.answers["1"] = { awaitCancellation() }
        b.start()
        b.here("box" to listOf("1"))
        b.poller.stop()
        b.run(60_000)
        assertEquals(1, b.asked.size)
        assertEquals("a poll cancelled by pausing is not an answer", FleetStatus.CONNECTING, b.entry("box").status)
        assertNull(b.entry("box").error)
        b.poller.intervalMs = 1_000
        b.run(5_000)
        assertEquals(1, b.asked.size)
    }

    @Test fun goingQuietDropsReadingsLeavesAGapAndRemembersWhen() = runTest {
        val b = Bench(this)
        b.answers["1"] = box("box-1")
        b.store.added.set(FleetAddress("box", "1", 7799))
        b.start()
        b.run(6_000)
        val seen = b.entry("box").lastSeen
        b.answers.clear()
        b.run(12_000)
        assertEquals("still within the grace", FleetStatus.LIVE, b.entry("box").status)
        b.run(12_000)
        assertEquals(FleetStatus.NO_RESPONSE, b.entry("box").status)
        assertNull(b.entry("box").metrics)
        val history = b.poller.state.value.history.getValue("box")
        assertTrue(history.last().isGap)
        assertEquals(1, history.count { it.isGap })
        b.poller.stop()

        // A later launch: the machine is down from the start, and its last answer is still known.
        val later = Bench(this, b.values, b.vault)
        later.start()
        assertEquals(seen, later.entry("box").lastSeen)
        assertEquals("named as it was, not by its pairing key", "box-1", later.entry("box").displayName)
    }

    @Test fun aPauseLeavesAGap() = runTest {
        val b = Bench(this)
        b.answers["1"] = box()
        b.store.added.set(FleetAddress("box", "1", 7799))
        b.start()
        b.poller.stop()
        b.start()
        assertEquals(listOf(false, true, false), b.poller.state.value.history.getValue("box").map { it.isGap })
    }

    @Test fun aMachinesOtherAddressesAreTriedAndThenTheNextBest() = runTest {
        val b = Bench(this)
        b.answers["3"] = box()
        b.store.added.set(FleetAddress("box", "3", 7799))
        b.start()
        b.here("box" to listOf("1", "2"))
        assertEquals(listOf("3", "1", "2", "3"), b.asked.map { it.address.host })
        assertEquals(FleetStatus.LIVE, b.entry("box").status)
        assertEquals(listOf("box"), b.finder.lookedAgain)
        b.answers["1"] = box()
        b.run(FleetPoller.DOUBT_MS + 3_000)
        assertEquals("the address here gets another chance", "1", b.entry("box").target.address.host)
    }

    @Test fun theFirstCertificateIsKept() = runTest {
        val b = Bench(this)
        b.answers["1"] = box()
        b.start()
        b.here("box" to listOf("1"))
        b.run(3_000)
        assertEquals(listOf(null, "pin-box"), b.asked.map { it.pin })
    }

    @Test fun pairingAndForgetting() = runTest {
        val b = Bench(this)
        b.answers["1"] = { if (it.token == "t") machine() else throw FleetFetchException.Unauthorized() }
        b.start()
        b.here("box" to listOf("1"))
        assertEquals(FleetStatus.PAIRING_REQUIRED, b.entry("box").status)
        b.poller.pair("box", "t")
        runCurrent()
        assertEquals("asked again at once", FleetStatus.LIVE, b.entry("box").status)
        assertEquals("t", b.vault.tokens["box"])
        b.poller.unpair("box")
        assertEquals(FleetStatus.PAIRING_REQUIRED, b.entry("box").status)
        assertNull(b.entry("box").metrics)
        runCurrent()
        assertTrue(b.vault.tokens.isEmpty())
    }

    @Test fun aLinkTeachesBothAddresses() = runTest {
        val b = Bench(this)
        b.start()
        b.poller.apply(PairingLink("box", "192.168.0.10", 7799, "t", "100.101.102.103:7799"))
        assertEquals("192.168.0.10", b.entry("box").target.address.host)
        b.here(tailscale = true)
        assertEquals("100.101.102.103", b.entry("box").target.address.host)
    }

    @Test fun aReportedTailnetAddressIsLearnedAndKept() = runTest {
        val b = Bench(this)
        b.store.setToken("box", "t")
        b.answers["192.168.0.10"] = box(tailnet = "100.101.102.103:7799")
        b.start()
        b.here("box" to listOf("192.168.0.10"))
        assertTrue("box" in b.store.tailnet)
        b.answers["192.168.0.10"] = box()
        b.run(6_000)
        assertTrue("one that no longer says keeps the last", "box" in b.store.tailnet)
        b.here(tailscale = true)
        assertEquals("100.101.102.103", b.entry("box").target.address.host)
        b.answers.clear()
        b.here()
        b.run(20_000)
        assertEquals(setOf("box"), b.poller.state.value.waitingForTailscale)
    }

    @Test fun aRemovedMachineStaysAwayUntilItIsWantedAgain() = runTest {
        val b = Bench(this)
        b.answers["1"] = box()
        b.start()
        b.here("box" to listOf("1"))
        b.poller.rename("box", " Attic ")
        assertEquals("Attic", b.entry("box").displayName)
        b.poller.remove("box")
        assertTrue(b.names().isEmpty())
        assertEquals(listOf("box"), b.poller.state.value.hidden)
        assertFalse("box" in b.poller.state.value.history)
        b.poller.restore("box")
        runCurrent()
        assertEquals("Attic", b.entry("box").displayName)
        assertNotNull(b.entry("box").metrics)
    }

    @Test fun machinesKeepTheOrderTheUserGaveThem() = runTest {
        val b = Bench(this)
        b.start()
        b.here("a" to listOf("1"), "b" to listOf("2"), "c" to listOf("3"))
        assertEquals(listOf("a", "b", "c"), b.names())
        b.poller.arrange(listOf("c", "a", "b"))
        assertEquals(listOf("c", "a", "b"), b.names())
        b.poller.rename("c", "zzz")
        assertEquals("a new name doesn't move it", listOf("c", "a", "b"), b.names())
        b.here("a" to listOf("1"), "aa" to listOf("4"), "b" to listOf("2"), "c" to listOf("3"))
        assertEquals("a new machine comes last", listOf("c", "a", "b", "aa"), b.names())

        val again = Bench(this, b.values, b.vault)
        again.start()
        again.here("a" to listOf("1"), "b" to listOf("2"), "c" to listOf("3"))
        assertEquals("remembered between launches", listOf("c", "a", "b"), again.names())
    }

    @Test fun aMachineThatIsAwayKeepsItsPlace() = runTest {
        val b = Bench(this)
        b.start()
        b.here("a" to listOf("1"), "b" to listOf("2"), "c" to listOf("3"), "d" to listOf("4"))
        b.poller.arrange(listOf("d", "c", "b", "a"))
        b.here("a" to listOf("1"), "b" to listOf("2"))
        assertEquals(listOf("b", "a"), b.names())
        b.poller.arrange(listOf("a", "b"))
        b.here("a" to listOf("1"), "b" to listOf("2"), "c" to listOf("3"), "d" to listOf("4"))
        assertEquals(listOf("d", "c", "a", "b"), b.names())
        b.poller.remove("d")
        b.poller.restore("d")
        assertEquals("taken off the list, its place is gone too", listOf("c", "a", "b", "d"), b.names())
    }
}
