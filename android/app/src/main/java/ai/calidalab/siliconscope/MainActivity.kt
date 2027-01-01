//
//  File:      MainActivity.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The app's only activity: the Fleet screen and the machines' pages, polled only while they are on
//             screen.
//  Notes:     Opening a pairing link only fills in the Add form. Any web page can open an sscope:// link, so a
//             machine is never added without the user saying so.
//             The manifest lets this activity handle rotation itself, so turning the phone doesn't stop and restart
//             polling.
//
package ai.calidalab.siliconscope

import android.Manifest
import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts.RequestPermission
import ai.calidalab.siliconscope.fleet.NsdFinder
import ai.calidalab.siliconscope.fleet.PairingLink
import ai.calidalab.siliconscope.ui.RootScreen

class MainActivity : ComponentActivity() {
    private val fleet get() = (application as SiliconScopeApp).fleet

    private val localNetwork = registerForActivityResult(RequestPermission()) {
        fleet.isAskingForLocalNetwork = false
        fleet.poller.localNetworkPermissionChanged()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val clear = SystemBarStyle.dark(Color.TRANSPARENT)
        enableEdgeToEdge(clear, clear)
        setContent { RootScreen(fleet) }
        if (savedInstanceState != null) return
        open(intent)
        if (!NsdFinder.mayUseLocalNetwork(this)) {
            fleet.isAskingForLocalNetwork = true
            localNetwork.launch(Manifest.permission.ACCESS_LOCAL_NETWORK)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        open(intent)
    }

    private fun open(intent: Intent) {
        intent.dataString?.let(PairingLink::parse)?.let { fleet.sheet = Sheet.Add(it) }
    }

    override fun onStart() {
        super.onStart()
        fleet.poller.start()
    }

    override fun onStop() {
        fleet.poller.stop()
        super.onStop()
    }
}
