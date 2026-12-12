package at.dailymaily.app.data

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.first
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** Was die App zwischen zwei Starts behält (Gegenstück zu localStorage in der Web-App / Keychain in iOS). */
interface SessionStore {
    suspend fun token(): String?
    suspend fun setToken(value: String?)
    suspend fun guestId(): String?
    suspend fun setGuestId(value: String?)
    suspend fun guestName(): String
    suspend fun guestCity(): String
    suspend fun setGuest(name: String, city: String)
    suspend fun serverUrl(): String
    suspend fun setServerUrl(value: String)
}

/** Für Tests und Vorschauen. */
class InMemorySessionStore(
    private var token: String? = null,
    private var guestId: String? = null,
    private var name: String = "",
    private var city: String = "",
    private var url: String = "https://example.test",
) : SessionStore {
    override suspend fun token() = token
    override suspend fun setToken(value: String?) { token = value }
    override suspend fun guestId() = guestId
    override suspend fun setGuestId(value: String?) { guestId = value }
    override suspend fun guestName() = name
    override suspend fun guestCity() = city
    override suspend fun setGuest(name: String, city: String) { this.name = name; this.city = city }
    override suspend fun serverUrl() = url
    override suspend fun setServerUrl(value: String) { url = value }
}

private val Context.dataStore by preferencesDataStore(name = "dailymaily")

/**
 * Speichert Login-Token, Gast-Kennung und Gast-Name/Stadt verschlüsselt (AES-256-GCM, Schlüssel im
 * Android Keystore, verlässt das Gerät nie) in DataStore. Die Server-Adresse ist nicht geheim und liegt im Klartext.
 */
class SecureSessionStore(context: Context, private val defaultUrl: String) : SessionStore {
    private val store = context.applicationContext.dataStore

    private object Keys {
        val token = stringPreferencesKey("token")
        val guestId = stringPreferencesKey("guest_id")
        val guestName = stringPreferencesKey("guest_name")
        val guestCity = stringPreferencesKey("guest_city")
        val serverUrl = stringPreferencesKey("server_url")
    }

    private suspend fun read(key: Preferences.Key<String>): String? =
        store.data.first()[key]?.let { runCatching { Crypto.decrypt(it) }.getOrNull() }

    private suspend fun write(key: Preferences.Key<String>, value: String?) {
        store.edit { if (value == null) it.remove(key) else it[key] = Crypto.encrypt(value) }
    }

    override suspend fun token() = read(Keys.token)
    override suspend fun setToken(value: String?) = write(Keys.token, value)
    override suspend fun guestId() = read(Keys.guestId)
    override suspend fun setGuestId(value: String?) = write(Keys.guestId, value)
    override suspend fun guestName() = read(Keys.guestName) ?: ""
    override suspend fun guestCity() = read(Keys.guestCity) ?: ""
    override suspend fun setGuest(name: String, city: String) {
        write(Keys.guestName, name); write(Keys.guestCity, city)
    }
    override suspend fun serverUrl() = store.data.first()[Keys.serverUrl] ?: defaultUrl
    override suspend fun setServerUrl(value: String) { store.edit { it[Keys.serverUrl] = value.trim() } }

    private object Crypto {
        private const val ALIAS = "dailymaily_session"
        private const val TRANSFORMATION = "AES/GCM/NoPadding"

        private fun key(): SecretKey {
            val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
            (ks.getEntry(ALIAS, null) as? KeyStore.SecretKeyEntry)?.let { return it.secretKey }
            val gen = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
            gen.init(
                KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .setKeySize(256)
                    .build(),
            )
            return gen.generateKey()
        }

        fun encrypt(plain: String): String {
            val c = Cipher.getInstance(TRANSFORMATION).apply { init(Cipher.ENCRYPT_MODE, key()) }
            val out = c.iv + c.doFinal(plain.toByteArray(Charsets.UTF_8))
            return Base64.encodeToString(out, Base64.NO_WRAP)
        }

        fun decrypt(stored: String): String {
            val raw = Base64.decode(stored, Base64.NO_WRAP)
            val c = Cipher.getInstance(TRANSFORMATION)
            c.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, raw, 0, 12))
            return String(c.doFinal(raw, 12, raw.size - 12), Charsets.UTF_8)
        }
    }
}
