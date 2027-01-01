//
//  File:      FleetEntry.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  One machine as the viewer holds it: where it is asked, its latest readings, and its status, the
//             one place that decides whether a machine is live, silent, unpaired or refusing. Counterpart of
//             FleetEntry.swift, rule for rule.
//  Notes:     `metrics` is non-null only while the readings may be shown. A machine that stops answering keeps
//             them for a grace period (one dropped poll is not an outage) and then loses them: an instrument may not
//             keep showing a value it can no longer read. Times are unix ms and are passed in, so the rules are
//             testable without waiting.
//
package ai.calidalab.siliconscope.fleet

import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/** What the viewer may say about a machine right now. */
enum class FleetStatus {
    /** Waiting for an answer: never asked yet, or asked again after polling was paused. */
    CONNECTING,
    /** Answering. The readings are at most [FleetEntry.graceMs] old. */
    LIVE,
    NO_RESPONSE,
    /** It answered 401: it needs this viewer to have its token. */
    PAIRING_REQUIRED,
    /** Its TLS certificate is not the pinned one. Never accepted automatically. */
    CERTIFICATE_CHANGED,
}

/** Everything one request to a machine needs. Its name is its identity, whatever the address. */
data class FleetTarget(val address: FleetAddress, val token: String?, val pin: String?) {
    val name: String get() = address.name
    override fun toString() = "FleetTarget($address, paired=${token != null})"
}

sealed class FleetFetchException(message: String) : Exception(message) {
    /** HTTP 401: the token is missing or wrong. */
    class Unauthorized : FleetFetchException("unauthorized: pairing required")
    /** The served certificate isn't the pinned one. */
    class CertificateMismatch : FleetFetchException("certificate mismatch: refusing to connect")
    /** No usable answer came back. */
    class Failed(message: String) : FleetFetchException(message)
    /** It answered with something this app can't read. */
    class Unreadable(message: String) : FleetFetchException(message)
}

data class FleetEntry(
    val target: FleetTarget,
    val status: FleetStatus = FleetStatus.CONNECTING,
    val metrics: MachineMetrics? = null,
    /** When it last answered, unix ms. Survives a launch through FleetStore. */
    val lastSeen: Long? = null,
    /** The transport's own words for the last failure. */
    val error: String? = null,
    /** Kept apart from [metrics], so a machine keeps its name and its place when its readings are dropped. */
    val hostname: String? = null,
    /** A name the user gave it in this app. Only presentation: it never replaces the pairing key. */
    val nickname: String? = null,
) {
    /** The key of its token and pinned certificate: its mDNS instance name, or an added entry's name. */
    val pairingKey: String get() = target.name

    /** The one name to show and to sort by (#55). */
    val displayName: String get() = nickname ?: hostname ?: pairingKey

    fun received(m: MachineMetrics, at: Long) =
        copy(metrics = m, hostname = m.hostname, status = FleetStatus.LIVE, lastSeen = at, error = null)

    /** [intervalMs]: how often it is asked. */
    fun failed(failure: FleetFetchException, at: Long, intervalMs: Long): FleetEntry = when (failure) {
        is FleetFetchException.Unauthorized -> forgotten()
        is FleetFetchException.CertificateMismatch ->
            copy(metrics = null, status = FleetStatus.CERTIFICATE_CHANGED, error = failure.message)
        else ->
            if (metrics != null && lastSeen != null && at - lastSeen <= graceMs(intervalMs)) copy(error = failure.message)
            else copy(metrics = null, status = FleetStatus.NO_RESPONSE, error = failure.message)
    }

    /** This viewer no longer has the right to read the machine, so the readings go at once. */
    fun forgotten() = copy(metrics = null, status = FleetStatus.PAIRING_REQUIRED, error = null)

    /** Polling starts again after a pause: older readings stay on screen but no longer count as live. */
    fun resumed(at: Long, intervalMs: Long): FleetEntry =
        if (status == FleetStatus.LIVE && lastSeen != null && at - lastSeen > graceMs(intervalMs)) {
            copy(status = FleetStatus.CONNECTING)
        } else this

    /** Why there are no readings, or null when there is nothing to report. [is24Hour]: how this phone tells the time. */
    fun problemText(now: Long, is24Hour: Boolean): String? = when (status) {
        FleetStatus.LIVE, FleetStatus.CONNECTING -> null
        FleetStatus.PAIRING_REQUIRED -> "Pairing required"
        FleetStatus.CERTIFICATE_CHANGED ->
            "Certificate changed. If you reinstalled this machine's agent, remove the machine and add it again."
        // A machine that never answered is usually set up wrong, and the error says how.
        FleetStatus.NO_RESPONSE ->
            lastSeenText(now, is24Hour)?.let { "No response · last seen $it" } ?: error ?: "No response"
    }

    /** The time it last answered, with the date when that was not today. */
    fun lastSeenText(now: Long, is24Hour: Boolean): String? {
        val seen = lastSeen ?: return null
        val time = if (is24Hour) "HH:mm" else "h:mm a"
        // In English like the sentence around it, whatever the phone's language.
        return SimpleDateFormat(if (isSameDay(seen, now)) time else "MMM d 'at' $time", Locale.ENGLISH).format(Date(seen))
    }

    private fun isSameDay(a: Long, b: Long): Boolean {
        val x = Calendar.getInstance().apply { timeInMillis = a }
        val y = Calendar.getInstance().apply { timeInMillis = b }
        return x.get(Calendar.YEAR) == y.get(Calendar.YEAR) && x.get(Calendar.DAY_OF_YEAR) == y.get(Calendar.DAY_OF_YEAR)
    }

    companion object {
        /**
         * How long a machine's readings still count as current when it is asked every [intervalMs]: until the next
         * poll has had time to time out (6 s) and then some, so one lost request does not blank a working machine.
         */
        fun graceMs(intervalMs: Long): Long = intervalMs + 12_000
    }
}
