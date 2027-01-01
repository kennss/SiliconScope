//
//  File:      FleetClient.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Asks one machine for its readings: GET /metrics over TLS, with its certificate pinned and its
//             token as a Bearer header. Counterpart of HTTPFleetSource in FleetSource.swift.
//  Notes:     Agents use self-signed certificates, so the usual chain and host name checks can't apply. The pin
//             (SHA-256 of the leaf's DER) replaces both: it is checked during the handshake, before the request
//             and so the token is sent. Without a pin the first certificate seen is trusted and reported, and
//             from then on it is enforced (TOFU).
//             HttpsURLConnection keeps a connection open between polls only when the socket factory is the same
//             object, hence one per pin. Idle connections are closed by the agent after its own idle timeout
//             once polling stops. Redirects are refused: they would carry the token elsewhere.
//
package ai.calidalab.siliconscope.fleet

import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.serialization.SerializationException
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.io.InputStream
import java.net.URL
import java.security.MessageDigest
import java.security.cert.CertificateException
import java.security.cert.X509Certificate
import java.util.concurrent.ConcurrentHashMap
import javax.net.ssl.HostnameVerifier
import javax.net.ssl.HttpsURLConnection
import javax.net.ssl.SSLContext
import javax.net.ssl.SSLSocketFactory
import javax.net.ssl.X509TrustManager
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/** Asks a machine for its readings, or throws a FleetFetchException. Main-safe and cancellable. */
fun interface FleetFetcher {
    /** [onNewPin] is called, on any thread, as soon as an unpinned machine shows its certificate. */
    suspend fun fetch(target: FleetTarget, onNewPin: (String) -> Unit): MachineMetrics
}

class FleetClient(private val scope: CoroutineScope, private val io: CoroutineDispatcher) : FleetFetcher {
    private val factories = ConcurrentHashMap<String, SSLSocketFactory>()   // pin -> the factory enforcing it

    override suspend fun fetch(target: FleetTarget, onNewPin: (String) -> Unit): MachineMetrics =
        suspendCancellableCoroutine { waiting ->
            val connection = open(target, onNewPin)
            // The request blocks its thread, so it can only be ended from outside, by closing the connection.
            scope.launch(io) {
                try {
                    val answer = ask(connection)
                    if (waiting.isActive) waiting.resume(answer)
                } catch (e: Exception) {
                    if (waiting.isActive) waiting.resumeWithException(explain(e))
                }
            }
            waiting.invokeOnCancellation { scope.launch(io) { connection.disconnect() } }
        }

    private fun open(target: FleetTarget, onNewPin: (String) -> Unit): HttpsURLConnection {
        val (_, host, port) = target.address
        val literal = if (host.contains(':')) "[${host.trim('[', ']')}]" else host
        val connection = URL("https://$literal:$port/metrics").openConnection() as HttpsURLConnection
        connection.sslSocketFactory = target.pin?.lowercase()?.let { pin ->
            factories.getOrPut(pin) { socketFactory(PinnedTrust(pin) {}) }
        } ?: socketFactory(PinnedTrust(null, onNewPin))
        connection.hostnameVerifier = ANY_HOST
        connection.connectTimeout = TIMEOUT_MS
        connection.readTimeout = TIMEOUT_MS
        connection.useCaches = false
        connection.instanceFollowRedirects = false
        target.token?.let { connection.setRequestProperty("Authorization", "Bearer $it") }
        return connection
    }

    private fun ask(connection: HttpsURLConnection): MachineMetrics {
        val code = connection.responseCode
        // The body is read to its end whatever it says: a connection with unread bytes isn't reused.
        val body = (if (code >= 400) connection.errorStream else connection.inputStream)?.use(::readLimited)
        if (code == 401) throw FleetFetchException.Unauthorized()
        if (code != 200 || body == null) throw FleetFetchException.Failed("HTTP $code")
        return WireJson.decodeFromString(MachineMetrics.serializer(), body.decodeToString())
    }

    private fun readLimited(stream: InputStream): ByteArray {
        val out = ByteArrayOutputStream()
        val buffer = ByteArray(16 * 1024)
        while (true) {
            val n = stream.read(buffer)
            if (n < 0) return out.toByteArray()
            out.write(buffer, 0, n)
            if (out.size() > MAX_BODY_BYTES) throw FleetFetchException.Unreadable("the answer is too large")
        }
    }

    private fun explain(e: Exception): FleetFetchException = when {
        e is FleetFetchException -> e
        generateSequence<Throwable>(e) { it.cause }.any { it is PinMismatch } -> FleetFetchException.CertificateMismatch()
        e is SerializationException || e is IllegalArgumentException ->
            FleetFetchException.Unreadable("The machine's answer can't be read: ${e.message?.lineSequence()?.first()}")
        e is IOException -> FleetFetchException.Failed(e.message ?: e.javaClass.simpleName)
        else -> FleetFetchException.Failed(e.toString())
    }

    private fun socketFactory(trust: X509TrustManager): SSLSocketFactory =
        SSLContext.getInstance("TLS").apply { init(null, arrayOf(trust), null) }.socketFactory

    private companion object {
        const val TIMEOUT_MS = 6_000
        const val MAX_BODY_BYTES = 4 * 1024 * 1024
        /** The pin identifies the machine; its certificate names no host a viewer could check. */
        val ANY_HOST = HostnameVerifier { _, _ -> true }
    }
}

private class PinMismatch : CertificateException("the certificate is not the pinned one")

/** Trusts exactly the certificate with this SHA-256, or with no [pin] the first one seen, reporting it. */
@Suppress("CustomX509TrustManager")
internal class PinnedTrust(private val pin: String?, private val onSeen: (String) -> Unit) : X509TrustManager {
    override fun checkServerTrusted(chain: Array<out X509Certificate>?, authType: String?) {
        val leaf = chain?.firstOrNull() ?: throw CertificateException("no certificate")
        val seen = sha256(leaf.encoded)
        if (pin == null) onSeen(seen) else if (seen != pin) throw PinMismatch()
    }

    override fun checkClientTrusted(chain: Array<out X509Certificate>?, authType: String?) =
        throw CertificateException("this app is never a server")

    override fun getAcceptedIssuers(): Array<X509Certificate> = emptyArray()

    private fun sha256(bytes: ByteArray): String =
        MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it) }
}
