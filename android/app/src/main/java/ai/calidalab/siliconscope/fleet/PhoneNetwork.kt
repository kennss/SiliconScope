//
//  File:      PhoneNetwork.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Watches the phone's own networks: whether one is a Tailscale VPN, and which local networks it is
//             on with which subnets.
//  Notes:     Only a VPN network counts for Tailscale: 100.64.0.0/10 is also the carriers' shared range, so a
//             phone on mobile data can have such an address of its own. Callbacks arrive on a system thread and
//             are handed to the main one.
//
package ai.calidalab.siliconscope.fleet

import android.content.Context
import android.net.ConnectivityManager
import android.net.LinkProperties
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.os.Handler
import android.os.Looper

data class NetworkState(
    val tailnetIsUp: Boolean = false,
    /** Wi-Fi and Ethernet networks, by handle. */
    val localNetworks: Set<Long> = emptySet(),
    /** Their IPv4 subnets. */
    val subnets: Set<Subnet> = emptySet(),
)

data class Subnet(val address: Long, val prefix: Int) {
    operator fun contains(ip: Long): Boolean = prefix in 1..32 && (ip xor address) shr (32 - prefix) == 0L
}

class PhoneNetwork(context: Context, private val onChange: (NetworkState) -> Unit) {
    private val manager = context.getSystemService(ConnectivityManager::class.java)
    private val main = Handler(Looper.getMainLooper())
    private val capabilities = mutableMapOf<Network, NetworkCapabilities>()
    private val links = mutableMapOf<Network, LinkProperties>()
    private var callback: ConnectivityManager.NetworkCallback? = null

    var state = NetworkState()
        private set

    fun start() {
        if (callback != null) return
        val watching = object : ConnectivityManager.NetworkCallback() {
            override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) =
                update { capabilities[network] = caps }

            override fun onLinkPropertiesChanged(network: Network, link: LinkProperties) =
                update { links[network] = link }

            override fun onLost(network: Network) =
                update { capabilities.remove(network); links.remove(network) }

            private fun update(change: () -> Unit) {
                main.post { if (callback === this) { change(); publish() } }
            }
        }
        callback = watching
        // A request asks for ordinary networks only unless told otherwise, and would never report a VPN.
        val anyNetwork = NetworkRequest.Builder().removeCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN).build()
        manager.registerNetworkCallback(anyNetwork, watching)
    }

    fun stop() {
        callback?.let(manager::unregisterNetworkCallback)
        callback = null
        capabilities.clear()
        links.clear()
        state = NetworkState()
    }

    private fun publish() {
        val (vpns, others) = capabilities.entries.partition { it.value.hasTransport(NetworkCapabilities.TRANSPORT_VPN) }
        val local = others.filter {
            it.value.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) || it.value.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET)
        }.map { it.key }
        val now = NetworkState(
            tailnetIsUp = vpns.any { vpn -> addresses(vpn.key).any { Tailnet.contains(it.first) } },
            localNetworks = local.map { it.networkHandle }.toSet(),
            subnets = local.flatMap(::addresses).mapNotNull { (ip, prefix) -> Tailnet.ipv4(ip)?.let { Subnet(it, prefix) } }.toSet(),
        )
        if (now == state) return
        state = now
        onChange(now)
    }

    private fun addresses(network: Network): List<Pair<String, Int>> =
        links[network]?.linkAddresses.orEmpty().mapNotNull { a -> a.address.hostAddress?.let { it to a.prefixLength } }
}
