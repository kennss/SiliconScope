//
//  File:      FleetStore.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What the app remembers between launches: each machine's token, pinned certificate, addresses,
//             nickname and when it last answered, which machines were taken off the list, and the order of the rest. One class for
//             what the Swift side keeps in FleetPairingStore, FleetManualStore, FleetNicknameStore,
//             FleetHiddenStore, FleetLastSeenStore and FleetRememberedStore.
//  Notes:     Everything is keyed by the pairing key (the machine's name). Tokens are secrets and go to the
//             TokenVault; the rest is not and goes to KeyValues. The vault may block (the Android Keystore is
//             another process), so tokens are read once in load(), off the main thread, and served from memory;
//             writes change the memory at once and reach the vault in order behind it. Main thread only,
//             except load().
//
package ai.calidalab.siliconscope.fleet

import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerializationException
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.builtins.serializer
import kotlinx.serialization.json.Json

/** Plain persistent strings. Setting null removes the key. */
interface KeyValues {
    operator fun get(key: String): String?
    operator fun set(key: String, value: String?)
}

/** Where tokens are kept, encrypted. Calls may block. */
interface TokenVault {
    fun load(): Map<String, String>
    fun put(name: String, token: String)
    fun remove(name: String)
}

/** [scope] and [io] carry the vault's writes; [io] must run one task at a time, so they land in order. */
class FleetStore(
    private val values: KeyValues,
    private val vault: TokenVault,
    private val scope: CoroutineScope,
    private val io: CoroutineDispatcher,
) {
    private var tokens: Map<String, String>? = null

    /** Addresses the user added. */
    val added = Addresses("added")
    /** Where each paired machine last answered on a local network. */
    val lan = Addresses("lan")
    /** Where each paired machine says it is on Tailscale. */
    val tailnet = Addresses("tailnet")

    /** Reads the tokens. Until it has returned, every machine looks unpaired, so wait for it before polling. */
    suspend fun load() {
        if (tokens != null) return
        val read = withContext(io) { vault.load() }
        if (tokens == null) tokens = read
    }

    fun token(name: String): String? = tokens?.get(name)

    fun setToken(name: String, token: String) {
        tokens = tokens.orEmpty() + (name to token)
        scope.launch(io) { vault.put(name, token) }
    }

    fun removeToken(name: String) {
        tokens = tokens.orEmpty() - name
        scope.launch(io) { vault.remove(name) }
    }

    fun pin(name: String): String? = values["pin.$name"]
    fun setPin(name: String, sha256: String?) { values["pin.$name"] = sha256 }

    fun nickname(name: String): String? = values["nickname.$name"]
    /** Blank clears it, so emptying the field gives the machine its own name back. */
    fun setNickname(name: String, nickname: String?) {
        values["nickname.$name"] = nickname?.trim()?.ifEmpty { null }
    }

    fun lastSeen(name: String): Long? = values["lastSeen.$name"]?.toLongOrNull()
    fun hostname(name: String): String? = values["hostname.$name"]
    fun setLastSeen(name: String, at: Long, hostname: String?) {
        values["lastSeen.$name"] = at.toString()
        values["hostname.$name"] = hostname
    }

    /** Machines the user took off the list although the network keeps offering them. */
    var hidden: Set<String>
        get() = read("hidden", ListSerializer(String.serializer())).orEmpty().toSet()
        set(value) { values["hidden"] = Json.encodeToString(ListSerializer(String.serializer()), value.sorted()) }

    /** The machines in the order the user gave them; empty until they do. One that isn't in it comes after those that are. */
    var order: List<String>
        get() = read("order", ListSerializer(String.serializer())).orEmpty()
        set(value) { values["order"] = Json.encodeToString(ListSerializer(String.serializer()), value) }

    /** Forget the addresses learned for a machine, not the one the user added. */
    fun forgetLearnedAddresses(name: String) {
        lan.remove(name)
        tailnet.remove(name)
    }

    /** Forget everything about a machine except its nickname, so adding it again starts clean. */
    fun forget(name: String) {
        added.remove(name)
        forgetLearnedAddresses(name)
        if (name in order) order -= name
        removeToken(name)
        setPin(name, null)
        values["lastSeen.$name"] = null
        values["hostname.$name"] = null
    }

    /** One address per machine. */
    inner class Addresses(private val key: String) {
        private val serializer = ListSerializer(FleetAddress.serializer())

        fun all(): List<FleetAddress> = read(key, serializer).orEmpty()
        operator fun contains(name: String) = all().any { it.name == name }

        /** Replaces any entry with the same name or the same address. Says whether anything changed. */
        fun set(a: FleetAddress): Boolean {
            val list = all()
            if (a in list) return false
            save(list.filter { it.name != a.name && (it.host != a.host || it.port != a.port) } + a)
            return true
        }

        fun remove(name: String) {
            val list = all()
            if (list.any { it.name == name }) save(list.filter { it.name != name })
        }

        private fun save(list: List<FleetAddress>) { values[key] = Json.encodeToString(serializer, list) }
    }

    private fun <T> read(key: String, serializer: kotlinx.serialization.KSerializer<T>): T? =
        values[key]?.let {
            try { Json.decodeFromString(serializer, it) } catch (_: SerializationException) { null }
        }
}
