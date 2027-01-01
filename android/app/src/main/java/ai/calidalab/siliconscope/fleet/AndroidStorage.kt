//
//  File:      AndroidStorage.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  FleetStore's two backends on Android: SharedPreferences for what is not secret, and an AES key in
//             the Android Keystore for the tokens.
//  Notes:     The key never leaves the Keystore and can't be backed up or moved to another phone, so the app
//             turns backups off (AndroidManifest): restored ciphertext could not be read. A token that can't be
//             decrypted is dropped and its machine asks to be paired again.
//             Stored per machine: Base64 of a 12-byte IV followed by the AES-GCM ciphertext. The machine's name
//             is bound in as associated data, so one machine's token can't be moved under another name.
//
package ai.calidalab.siliconscope.fleet

import android.content.Context
import android.content.SharedPreferences
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import android.util.Log
import androidx.core.content.edit
import java.security.GeneralSecurityException
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class PreferenceValues(context: Context) : KeyValues {
    private val prefs: SharedPreferences = context.getSharedPreferences("fleet", Context.MODE_PRIVATE)

    override fun get(key: String): String? = prefs.getString(key, null)
    override fun set(key: String, value: String?) = prefs.edit { putString(key, value) }   // null removes
}

class KeystoreVault(context: Context) : TokenVault {
    private val prefs: SharedPreferences = context.getSharedPreferences("fleet-tokens", Context.MODE_PRIVATE)

    override fun load(): Map<String, String> {
        val stored = prefs.all
        if (stored.isEmpty()) return emptyMap()
        val key = try {
            key()
        } catch (e: GeneralSecurityException) {
            Log.w(TAG, "the Keystore is not available", e)
            return emptyMap()
        }
        return stored.mapNotNull { (name, text) ->
            try {
                name to decrypt(key, name, Base64.decode(text as String, Base64.NO_WRAP))
            } catch (e: GeneralSecurityException) {
                unreadable(name, e)
            } catch (e: IllegalArgumentException) {
                unreadable(name, e)
            }
        }.toMap()
    }

    override fun put(name: String, token: String) {
        try {
            val cipher = Cipher.getInstance(TRANSFORMATION)
            cipher.init(Cipher.ENCRYPT_MODE, key())
            cipher.updateAAD(name.toByteArray())
            val sealed = cipher.iv + cipher.doFinal(token.toByteArray())
            prefs.edit(commit = true) { putString(name, Base64.encodeToString(sealed, Base64.NO_WRAP)) }
        } catch (e: GeneralSecurityException) {
            // It works until the app is closed and then asks to be paired again. Never stored in the clear.
            Log.w(TAG, "a token could not be stored", e)
        }
    }

    override fun remove(name: String) = prefs.edit(commit = true) { remove(name) }

    private fun decrypt(key: SecretKey, name: String, sealed: ByteArray): String {
        require(sealed.size > IV_BYTES) { "too short" }
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, sealed, 0, IV_BYTES))
        cipher.updateAAD(name.toByteArray())
        return String(cipher.doFinal(sealed, IV_BYTES, sealed.size - IV_BYTES))
    }

    private fun unreadable(name: String, e: Exception): Pair<String, String>? {
        Log.w(TAG, "a stored token can't be read, so its machine has to be paired again", e)
        prefs.edit { remove(name) }
        return null
    }

    private fun key(): SecretKey {
        val store = KeyStore.getInstance(PROVIDER).apply { load(null) }
        (store.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        val spec = KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, PROVIDER).apply { init(spec) }.generateKey()
    }

    private companion object {
        const val TAG = "Fleet"
        const val PROVIDER = "AndroidKeyStore"
        const val ALIAS = "fleet-tokens"
        const val TRANSFORMATION = "AES/GCM/NoPadding"
        const val IV_BYTES = 12
    }
}
