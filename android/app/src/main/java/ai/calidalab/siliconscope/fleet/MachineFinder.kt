//
//  File:      MachineFinder.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What the phone can see around it: which machines advertise themselves on this network and where,
//             whether Tailscale is up, and whether the system lets the app look at all.
//  Notes:     An interface, so FleetPoller's rules are tested without a network. The real one is NsdFinder.
//
package ai.calidalab.siliconscope.fleet

data class Surroundings(
    /** Names of the machines advertised on this network, whether or not their address is known yet. */
    val advertised: Set<String> = emptySet(),
    /** Where each of them may be reached, best first. A machine with several interfaces has several. */
    val found: Map<String, List<FleetAddress>> = emptyMap(),
    /** Whether this phone is on a tailnet right now. */
    val tailnetIsUp: Boolean = false,
    /** Whether the system refuses this app the local network, so no machine on it can be found or asked. */
    val localNetworkBlocked: Boolean = false,
)

/** Main thread only. */
interface MachineFinder {
    fun start(onChange: (Surroundings) -> Unit)
    /** Stops looking. What was found is forgotten: by the next start the phone may be on another network. */
    fun stop()
    /** The user has just answered whether this app may use the local network. */
    fun permissionChanged()
    /** This machine didn't answer at any of its addresses here: look it up again. */
    fun lookAgain(name: String)
}
