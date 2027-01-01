//
//  File:      FleetPoller.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The fleet aggregator: joins what MachineFinder sees with what FleetStore remembers into one entry
//             per machine, and asks each for its readings on an interval. Counterpart of FleetPoller.swift and
//             the merging half of FleetDiscovery.swift.
//  Notes:     Main thread only; fetches run elsewhere. Views observe the state flow.
//             One clock asks every machine at once, but no machine waits for another: a silent one is still being
//             asked when the next tick comes, and that tick skips only it. Nothing is asked and nothing is looked
//             for between stop() and start(), so an app that isn't on screen costs the machines nothing (#71).
//             Unlike Apple's Bonjour, Android reports an address without having connected to it, so here it is a
//             missing answer that decides: a machine's other addresses on this network are tried in turn, and
//             when none answers they rank below any other address it has for DOUBT_MS.
//             Each machine has a rolling history for its charts. Wherever its readings stopped, the history gets
//             a gap, so a chart never joins two readings an hour apart as if they were adjacent.
//
package ai.calidalab.siliconscope.fleet

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import java.text.Collator

data class FleetState(
    val entries: List<FleetEntry> = emptyList(),
    /** Pairing key -> that machine's readings of the last minutes, oldest first. */
    val history: Map<String, FleetHistory> = emptyMap(),
    /** Machines the user took off the list, so the screen can offer them back. */
    val hidden: List<String> = emptyList(),
    val localNetworkBlocked: Boolean = false,
    /** Pairing keys of the machines that aren't answering and that only Tailscale, which is off, would reach. */
    val waitingForTailscale: Set<String> = emptySet(),
)

/** [scope] runs on the main thread. [now] is unix ms. */
class FleetPoller(
    private val scope: CoroutineScope,
    private val store: FleetStore,
    private val finder: MachineFinder,
    private val fetcher: FleetFetcher,
    private val now: () -> Long = System::currentTimeMillis,
) {
    /** Between ticks. A change takes effect at once, not after a wait of the old length. */
    var intervalMs = 3_000L
        set(value) {
            if (field == value) return
            field = value
            if (ticker != null) startTicking()
        }

    private val _state = MutableStateFlow(FleetState())
    val state: StateFlow<FleetState> = _state.asStateFlow()

    private var entries: List<FleetEntry> = emptyList()
    private val history = mutableMapOf<String, FleetHistory>()
    private var around = Surroundings()
    private var running: Job? = null
    private var ticker: Job? = null
    private val inFlight = mutableMapOf<String, Job>()        // pairing key -> the poll it hasn't answered
    private val trying = mutableMapOf<String, Int>()          // pairing key -> which of its found addresses is used
    private val doubtedUntil = mutableMapOf<String, Long>()   // pairing key -> none of them answered; retry then
    private val lastSeenSaved = mutableMapOf<String, Long>()

    // region Running

    fun start() {
        if (running != null) return
        running = scope.launch {
            store.load()   // before anything is asked: without its token every machine answers 401
            val at = now()
            entries = entries.map { it.resumed(at, intervalMs) }
            history.keys.toList().forEach(::markGap)
            rebuild()
            finder.start(::surroundingsChanged)
            startTicking()
        }
    }

    private fun startTicking() {
        ticker?.cancel()
        ticker = scope.launch {
            while (isActive) {
                tick()
                delay(intervalMs)
            }
        }
    }

    fun stop() {
        running?.cancel() ?: return
        running = null
        ticker?.cancel()
        ticker = null
        inFlight.values.forEach { it.cancel() }
        inFlight.clear()
        entries.filter { it.status == FleetStatus.LIVE }.forEach(::saveLastSeen)
        finder.stop()
        around = Surroundings(tailnetIsUp = around.tailnetIsUp, localNetworkBlocked = around.localNetworkBlocked)
        trying.clear()
        doubtedUntil.clear()
    }

    /** The user has just answered whether the app may use the local network. */
    fun localNetworkPermissionChanged() = finder.permissionChanged()

    private fun surroundingsChanged(s: Surroundings) {
        // A new set of addresses is a new chance, whatever became of the old one.
        for (name in around.found.keys + s.found.keys) {
            if (around.found[name] != s.found[name]) { trying.remove(name); doubtedUntil.remove(name) }
        }
        around = s
        rebuild()
    }

    private fun tick() {
        val at = now()
        val due = doubtedUntil.filterValues { it <= at }.keys
        if (due.isNotEmpty()) {
            doubtedUntil.keys.removeAll(due)
            rebuild()
        }
        for (entry in entries) if (entry.pairingKey !in inFlight) poll(entry)
    }

    /** Ask one machine now, dropping whatever it was still being asked. */
    private fun poll(entry: FleetEntry) {
        val target = entry.target
        val name = target.name
        inFlight.remove(name)?.cancel()
        val job = scope.launch(start = CoroutineStart.LAZY) {
            val result = try {
                Result.success(fetcher.fetch(target) { pin -> scope.launch { learnPin(name, pin) } })
            } catch (e: FleetFetchException) {
                Result.failure(e)
            }
            if (!isActive) return@launch   // superseded: inFlight already belongs to someone else
            inFlight.remove(name)
            result.fold({ answered(name, target, it) }, { failed(name, target, it as FleetFetchException) })
        }
        inFlight[name] = job
        job.start()
    }

    private fun answered(name: String, target: FleetTarget, m: MachineMetrics) {
        val at = now()
        if (entries.none { it.pairingKey == name }) return
        history[name] = (history[name].orEmpty() + FleetSample.of(m)).takeLast(FleetSample.LIMIT)
        val entry = update(name) { it.received(m, at) } ?: return
        if (at - (lastSeenSaved[name] ?: 0) >= LAST_SEEN_SAVE_MS) saveLastSeen(entry)
        val foundHere = target.address in around.found[name].orEmpty()
        if (foundHere && target.token != null && !FleetAddress.isLinkLocal(target.address.host)) store.lan.set(target.address)
        if (learnTailnetAddress(name, m.tailnetAddress)) rebuild()
    }

    /**
     * Keep where a machine says it is on Tailscale, for when the phone is away, and say whether that is new. One that
     * no longer says keeps the last: nothing better is known, and a wrong one costs nothing, as the certificate is
     * checked before the token is sent.
     */
    private fun learnTailnetAddress(name: String, address: String?): Boolean {
        val (host, port) = address?.let(Tailnet::endpoint) ?: return false
        return store.tailnet.set(FleetAddress(name, host, port))
    }

    private fun failed(name: String, target: FleetTarget, e: FleetFetchException) {
        val at = now()
        val had = entries.firstOrNull { it.pairingKey == name } ?: return
        val next = had.failed(e, at, intervalMs)
        if (had.metrics != null && next.metrics == null) {
            markGap(name)
            saveLastSeen(next)
        }
        update(name) { next }
        // Nothing, or a stranger, answered there. An unpaired or unreadable machine did answer.
        if (e is FleetFetchException.Failed || e is FleetFetchException.CertificateMismatch) tryElsewhere(name, target.address)
    }

    /** Break a machine's history where its readings stopped, unless it already ends in a break. */
    private fun markGap(name: String) {
        val samples = history[name] ?: return
        if (!samples.last().isGap) history[name] = (samples + FleetSample.GAP).takeLast(FleetSample.LIMIT)
    }

    private fun tryElsewhere(name: String, address: FleetAddress) {
        val here = around.found[name].orEmpty()
        val index = here.indexOf(address)
        if (index < 0) return
        if (index + 1 < here.size) {
            trying[name] = index + 1
        } else {
            trying.remove(name)
            doubtedUntil[name] = now() + DOUBT_MS
            finder.lookAgain(name)
        }
        rebuild()
    }

    /** The first certificate a machine showed is its certificate from now on. */
    private fun learnPin(name: String, pin: String) {
        if (store.pin(name) != null || entries.none { it.pairingKey == name }) return
        store.setPin(name, pin)
        rebuild()
    }

    // endregion
    // region Machines

    /** One entry per machine from what is known now, keeping what is known about those that stay. */
    private fun rebuild() {
        val here = around.found.values.map { it[minOf(trying[it[0].name] ?: 0, it.lastIndex)] }
        val (doubted, found) = here.partition { it.name in doubtedUntil }
        val hidden = store.hidden
        val addresses = FleetAddress.list(
            discovered = found, added = store.added.all(), reported = store.tailnet.all(),
            // The later wins: where a machine is advertised now is newer than where it last was.
            remembered = store.lan.all() + doubted, hidden = hidden, tailnetIsUp = around.tailnetIsUp,
        )
        val known = entries.associateBy { it.pairingKey }
        val askNow = mutableSetOf<String>()
        entries = addresses.map { address ->
            val name = address.name
            val target = FleetTarget(address, store.token(name), store.pin(name))
            val entry = known[name]
            if (entry == null) markGap(name)   // back after an absence
            if (entry == null || asksDifferently(entry.target, target)) askNow += name
            entry?.copy(target = target) ?: FleetEntry(
                target, lastSeen = store.lastSeen(name), hostname = store.hostname(name), nickname = store.nickname(name),
            )
        }
        inFlight.keys.filter { name -> entries.none { it.pairingKey == name } }.forEach { inFlight.remove(it)?.cancel() }
        publish()
        // Before the first tick there is nothing to hurry: it asks every machine.
        if (ticker != null) entries.filter { it.pairingKey in askNow }.forEach(::poll)
    }

    /** Whether a poll in flight is out of date. A newly learned pin doesn't count: the poll that learned it is about to answer. */
    private fun asksDifferently(old: FleetTarget, new: FleetTarget) = old.token != new.token || old.address != new.address

    private fun update(name: String, change: (FleetEntry) -> FleetEntry): FleetEntry? {
        entries = entries.map { if (it.pairingKey == name) change(it) else it }
        publish()
        return entries.firstOrNull { it.pairingKey == name }
    }

    private fun publish() {
        val places = store.order.withIndex().associate { (i, name) -> name to i }
        entries = entries.sortedWith(compareBy<FleetEntry> { places[it.pairingKey] ?: Int.MAX_VALUE }.then(byName))
        val waiting = if (around.tailnetIsUp) emptySet()
        else entries.filter(::waitsForTailnet).map { it.pairingKey }.toSet()
        _state.value = FleetState(entries, history.toMap(), store.hidden.sorted(), around.localNetworkBlocked, waiting)
    }

    /** It is asked at a tailnet address, or it has one and no machine at all is found on this network. */
    private fun waitsForTailnet(entry: FleetEntry): Boolean {
        if (entry.status == FleetStatus.LIVE) return false
        if (Tailnet.contains(entry.target.address.host)) return true
        return entry.status == FleetStatus.NO_RESPONSE && around.advertised.isEmpty() && entry.pairingKey in store.tailnet
    }

    private fun saveLastSeen(entry: FleetEntry) {
        val seen = entry.lastSeen ?: return
        store.setLastSeen(entry.pairingKey, seen, entry.hostname)
        lastSeenSaved[entry.pairingKey] = seen
    }

    // endregion
    // region What the user does

    /** Blank goes back to the name the machine reports. Its token and certificate are untouched. */
    fun rename(name: String, nickname: String) {
        store.setNickname(name, nickname)
        update(name) { it.copy(nickname = store.nickname(name)) }
    }

    /**
     * Put the machines in this order, on this phone only. [names] are those on the list now. One that isn't (found on the
     * network before, but not at the moment) stays behind the machine it was behind.
     */
    fun arrange(names: List<String>) {
        val arranged = names.toMutableList()
        var place = 0   // behind the machine just passed
        for (name in store.order) {
            if (name !in arranged) arranged.add(place, name)
            place = arranged.indexOf(name) + 1
        }
        store.order = arranged
        publish()
    }

    fun pair(name: String, token: String) {
        store.setToken(name, token)
        rebuild()
    }

    /** Forget a machine's token. Its readings go at once, as this app may no longer fetch them. */
    fun unpair(name: String) {
        store.removeToken(name)
        store.forgetLearnedAddresses(name)   // only paired machines are remembered
        markGap(name)
        update(name) { it.forgotten() }
        rebuild()
    }

    /** Add an address mDNS can't find (Tailscale, VPN, cloud), without a token yet. */
    fun add(address: FleetAddress) {
        store.hidden -= address.name
        store.added.set(address)
        rebuild()
    }

    /**
     * Pair a machine from its link. The address is kept too, unless it is just the one the machine has here. Adding
     * a machine also undoes an earlier removal.
     */
    fun apply(link: PairingLink) {
        store.setToken(link.name, link.token)
        store.hidden -= link.name
        if (around.found[link.name].orEmpty().none { it.host == link.host }) {
            store.added.set(FleetAddress(link.name, link.host, link.port))
        }
        learnTailnetAddress(link.name, link.tailnetAddress)
        rebuild()
    }

    /** Take a machine off the list. One the network keeps offering is also hidden, which [restore] undoes. */
    fun remove(name: String) {
        if (name in around.advertised || name in store.lan) store.hidden += name
        store.forget(name)
        lastSeenSaved.remove(name)
        history.remove(name)
        rebuild()
    }

    fun restore(name: String) {
        store.hidden -= name
        rebuild()
    }

    fun restoreAll() {
        store.hidden = emptySet()
        rebuild()
    }

    // endregion

    companion object {
        private const val LAST_SEEN_SAVE_MS = 60_000L
        /** How long a machine's addresses here stay out of favour after none of them answered. */
        const val DOUBT_MS = 60_000L

        /** For machines the user gave no place: by the name on screen, then the key, so two of the same name can't trade places. */
        private val byName: Comparator<FleetEntry> = run {
            val collator = Collator.getInstance().apply { strength = Collator.SECONDARY }
            Comparator<FleetEntry> { a, b -> collator.compare(a.displayName, b.displayName) }.thenBy { it.pairingKey }
        }
    }
}
