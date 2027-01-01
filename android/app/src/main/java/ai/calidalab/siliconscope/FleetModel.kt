//
//  File:      FleetModel.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What the app's screens observe beside FleetPoller's state: the page and the sheet that are open, and
//             the settings of this phone. Counterpart of FleetModel.swift.
//  Notes:     One per process, in SiliconScopeApp: the poller's charts outlive the activity. Main thread only.
//
package ai.calidalab.siliconscope

import android.content.Context
import android.text.format.DateFormat
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.edit
import ai.calidalab.siliconscope.fleet.FleetClient
import ai.calidalab.siliconscope.fleet.FleetEntry
import ai.calidalab.siliconscope.fleet.FleetPoller
import ai.calidalab.siliconscope.fleet.FleetState
import ai.calidalab.siliconscope.fleet.FleetStore
import ai.calidalab.siliconscope.fleet.KeystoreVault
import ai.calidalab.siliconscope.fleet.MachineTile
import ai.calidalab.siliconscope.fleet.NsdFinder
import ai.calidalab.siliconscope.fleet.PairingLink
import ai.calidalab.siliconscope.fleet.PreferenceValues
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob

sealed interface Sheet {
    /** A new machine, from a link that was opened or from scratch. */
    data class Add(val link: PairingLink?) : Sheet
    /** A listed machine that needs its token. */
    data class Pair(val entry: FleetEntry) : Sheet
    data class Rename(val entry: FleetEntry) : Sheet
    /** What is behind a tile. [machine] is a pairing key. */
    data class Detail(val machine: String, val kind: MachineTile.Kind) : Sheet
}

class FleetModel(private val context: Context) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val settings = context.getSharedPreferences("settings", Context.MODE_PRIVATE)

    val poller = FleetPoller(
        scope,
        FleetStore(PreferenceValues(context), KeystoreVault(context), scope, Dispatchers.IO.limitedParallelism(1)),
        NsdFinder(context),
        FleetClient(scope, Dispatchers.IO),
    )

    var sheet by mutableStateOf<Sheet?>(null)

    /** While the system's own question about the local network is on screen, the app doesn't complain about it. */
    var isAskingForLocalNetwork by mutableStateOf(false)

    private var pageState by mutableStateOf(settings.getString("page", null) ?: FLEET_PAGE)
    /** The page on screen: a pairing key, or the Fleet screen. Kept, so a phone on a stand comes back to what it showed. */
    var page: String
        get() = pageState
        set(value) { pageState = value; settings.edit { putString("page", value) } }

    private var refreshState by mutableIntStateOf(settings.getInt("refreshSeconds", 3).takeIf { it in REFRESH_CHOICES } ?: 3)
    /** Between two readings, for every machine: often beside the Mac one is working on, seldom on a screen that is on all day. */
    var refreshSeconds: Int
        get() = refreshState
        set(value) {
            refreshState = value
            settings.edit { putInt("refreshSeconds", value) }
            poller.intervalMs = value * 1000L
        }

    private var keepsScreenOnState by mutableStateOf(settings.getBoolean("keepsScreenOn", false))
    /** For a phone left on a stand. */
    var keepsScreenOn: Boolean
        get() = keepsScreenOnState
        set(value) { keepsScreenOnState = value; settings.edit { putBoolean("keepsScreenOn", value) } }

    init { poller.intervalMs = refreshSeconds * 1000L }

    /** Why a machine shows no readings. That only Tailscale would reach it is said about the phone, not as its error. */
    fun explanation(entry: FleetEntry, state: FleetState): String {
        val now = System.currentTimeMillis()
        val is24Hour = DateFormat.is24HourFormat(context)
        if (entry.pairingKey in state.waitingForTailscale) {
            return entry.lastSeenText(now, is24Hour)?.let { "Last seen $it" } ?: "Not reached yet"
        }
        return entry.problemText(now, is24Hour) ?: "Connecting…"
    }

    companion object {
        const val FLEET_PAGE = ""
        val REFRESH_CHOICES = listOf(1, 3, 10)
    }
}
