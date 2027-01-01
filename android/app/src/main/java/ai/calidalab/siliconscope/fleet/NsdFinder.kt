//
//  File:      NsdFinder.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Finds the machines on the local network: browses _sscope-agent._tcp with the system's NsdManager
//             and looks up each one's addresses. Counterpart of the browsing half of FleetDiscovery.swift.
//  Notes:     Each machine is looked up on its own. One that is off can stay advertised for hours, and looked up
//             in turn it would keep all the others out of the list.
//             Android 14+: a callback per machine, which also reports when its address changes.
//             Before that: resolveService, which NsdManager runs one at a time per client and may never end, so
//             every machine gets a client of its own (a fresh Context hands out a fresh NsdManager).
//             Android 17+: the app needs ACCESS_LOCAL_NETWORK, which the user grants; without it nothing is
//             started and the surroundings say so. MainActivity asks for it.
//
package ai.calidalab.siliconscope.fleet

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.annotation.RequiresApi
import java.net.Inet4Address
import java.net.InetAddress

class NsdFinder(private val context: Context) : MachineFinder {
    private val main = Handler(Looper.getMainLooper())
    private val network = PhoneNetwork(context, ::networkChanged)
    private var onChange: ((Surroundings) -> Unit)? = null
    private var browsing: Browsing? = null
    private var knownNetworks: Set<Long>? = null      // null until the system has named the first ones
    private var last: Surroundings? = null

    override fun start(onChange: (Surroundings) -> Unit) {
        if (this.onChange != null) return
        this.onChange = onChange
        network.start()
        browse()
        publish()
    }

    override fun stop() {
        onChange = null
        browsing?.end()
        browsing = null
        network.stop()
        knownNetworks = null
        last = null
    }

    override fun lookAgain(name: String) { browsing?.lookAgain(name) }

    override fun permissionChanged() {
        if (onChange == null) return
        browse()
        publish()
    }

    private fun browse() {
        browsing?.end()
        browsing = if (mayUseLocalNetwork(context)) Browsing().also { it.begin() } else null
    }

    /** On another Wi-Fi the addresses found so far lead nowhere, or to someone else's machine. */
    private fun networkChanged(state: NetworkState) {
        val moved = knownNetworks != null && knownNetworks != state.localNetworks
        knownNetworks = state.localNetworks
        if (moved) browse()
        publish()
    }

    private fun publish() {
        val now = Surroundings(
            advertised = browsing?.machines?.keys?.toSet().orEmpty(),
            found = browsing?.machines?.mapNotNull { (name, machine) ->
                val hosts = order(machine.hosts, network.state.subnets)
                if (hosts.isEmpty()) null else name to hosts.map { FleetAddress(name, it, machine.port) }
            }?.toMap().orEmpty(),
            tailnetIsUp = network.state.tailnetIsUp,
            localNetworkBlocked = !mayUseLocalNetwork(context),
        )
        if (now == last) return
        last = now
        onChange?.invoke(now)
    }

    /** One browse of one network. Callbacks that arrive after its end are ignored. */
    private inner class Browsing : NsdManager.DiscoveryListener {
        val machines = mutableMapOf<String, Machine>()
        private val manager = context.getSystemService(NsdManager::class.java)
        private var ended = false

        fun begin() = manager.discoverServices(SERVICE_TYPE, NsdManager.PROTOCOL_DNS_SD, this)

        fun end() {
            ended = true
            machines.values.forEach { it.end() }
            machines.clear()
            quietly { manager.stopServiceDiscovery(this) }
        }

        fun lookAgain(name: String) { machines[name]?.lookAgain() }

        override fun onServiceFound(info: NsdServiceInfo) = onMain {
            val name = info.serviceName
            if (name !in machines) {
                machines[name] =
                    if (Build.VERSION.SDK_INT >= 34) WatchedMachine(manager, info) else ResolvedMachine(info)
                publish()
            }
        }

        override fun onServiceLost(info: NsdServiceInfo) = onMain {
            machines.remove(info.serviceName)?.end()
            publish()
        }

        override fun onStartDiscoveryFailed(serviceType: String, errorCode: Int) {
            Log.w(TAG, "browsing could not start: $errorCode")
            main.postDelayed({ if (!ended) { browse(); publish() } }, RETRY_MS)
        }

        override fun onStopDiscoveryFailed(serviceType: String, errorCode: Int) {}
        override fun onDiscoveryStarted(serviceType: String) {}
        override fun onDiscoveryStopped(serviceType: String) {}

        private fun onMain(work: () -> Unit) { main.post { if (!ended) work() } }
    }

    /** One advertised machine and the addresses known for it. */
    private abstract inner class Machine {
        var hosts: List<String> = emptyList()
            private set
        var port = 0
            private set
        protected var ended = false
            private set

        open fun end() { ended = true }
        open fun lookAgain() {}

        protected fun update(addresses: List<InetAddress>, port: Int) {
            if (ended) return
            hosts = usable(addresses)
            this.port = port
            publish()
        }
    }

    @RequiresApi(34)
    private inner class WatchedMachine(private val manager: NsdManager, info: NsdServiceInfo) :
        Machine(), NsdManager.ServiceInfoCallback {
        init { manager.registerServiceInfoCallback(info, { main.post(it) }, this) }

        override fun end() {
            super.end()
            quietly { manager.unregisterServiceInfoCallback(this) }
        }

        override fun onServiceUpdated(info: NsdServiceInfo) = update(info.hostAddresses, info.port)
        override fun onServiceLost() = update(emptyList(), 0)
        override fun onServiceInfoCallbackUnregistered() {}
        override fun onServiceInfoCallbackRegistrationFailed(errorCode: Int) {
            Log.w(TAG, "a machine could not be looked up: $errorCode")
        }
    }

    @Suppress("DEPRECATION")   // the only way to look a service up before Android 14
    private inner class ResolvedMachine(private val info: NsdServiceInfo) : Machine() {
        private val manager = context.createConfigurationContext(Configuration(context.resources.configuration))
            .getSystemService(NsdManager::class.java)
        private var attempt = 0
        private var waiting = false
        private var delay = RETRY_MS

        init { resolve() }

        override fun lookAgain() { if (!waiting) resolve() }

        override fun end() {
            super.end()
            attempt++
        }

        private fun resolve() {
            val mine = ++attempt
            waiting = true
            manager.resolveService(info, object : NsdManager.ResolveListener {
                override fun onServiceResolved(found: NsdServiceInfo) {
                    main.post {
                        if (mine != attempt) return@post
                        waiting = false
                        delay = RETRY_MS
                        update(listOfNotNull(found.host), found.port)
                    }
                }

                override fun onResolveFailed(info: NsdServiceInfo, errorCode: Int) { main.post { retry(mine) } }
            })
            main.postDelayed({ if (waiting) retry(mine) }, RESOLVE_LIMIT_MS)
        }

        /** Soon at first, as what failed is usually one lost packet, then ever more rarely. */
        private fun retry(failed: Int) {
            if (ended || failed != attempt) return
            attempt++
            main.postDelayed({ if (!ended) resolve() }, delay)
            delay = minOf(delay * 2, MAX_RETRY_MS)
        }
    }

    companion object {
        private const val TAG = "Fleet"
        private const val SERVICE_TYPE = "_sscope-agent._tcp"
        private const val RETRY_MS = 2_000L
        private const val MAX_RETRY_MS = 300_000L
        private const val RESOLVE_LIMIT_MS = 5_000L

        /** Whether the system lets this app reach machines on the local network. Asked for from Android 17 on. */
        fun mayUseLocalNetwork(context: Context): Boolean =
            Build.VERSION.SDK_INT < 37 ||
                context.checkSelfPermission(Manifest.permission.ACCESS_LOCAL_NETWORK) == PackageManager.PERMISSION_GRANTED

        /** IPv4 when there is one: an IPv6 link-local address needs the interface it belongs to. */
        internal fun usable(addresses: List<InetAddress>): List<String> {
            val real = addresses.filter { !it.isLoopbackAddress && !it.isAnyLocalAddress }
            val v4 = real.filterIsInstance<Inet4Address>()
            return (v4.ifEmpty { real.filter { !it.isLinkLocalAddress } }).mapNotNull { it.hostAddress }.distinct()
        }

        /**
         * Best first: one on a subnet this phone is on, then any other, then a self-assigned one. A machine also
         * advertises addresses only it can use, such as a container bridge's.
         */
        internal fun order(hosts: List<String>, subnets: Set<Subnet>): List<String> = hosts.sortedBy { host ->
            val ip = Tailnet.ipv4(host)
            when {
                ip != null && subnets.any { ip in it } -> 0
                FleetAddress.isLinkLocal(host) -> 2
                else -> 1
            }
        }

        /** NsdManager throws when it has already let go of a listener by itself, which is what was wanted. */
        private fun quietly(work: () -> Unit) {
            try { work() } catch (_: IllegalArgumentException) {}
        }
    }
}
