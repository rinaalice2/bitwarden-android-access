package com.x8bit.bitwarden.data.platform.datasource.disk

import android.content.SharedPreferences
import com.bitwarden.data.datasource.disk.di.KeystoreEncryptedPreferences
import com.bitwarden.network.interceptor.AccessHeaders
import org.json.JSONArray
import org.json.JSONObject
import java.io.IOException
import javax.inject.Inject
import javax.inject.Singleton

/**
 * Gateway tokens belong to an exact server, not an account. They must work before sign-in.
 * Bind the origin inside the encrypted value too, so moving a ciphertext cannot re-scope it.
 */
@Singleton
class AccessHeaderStore @Inject constructor(
    @KeystoreEncryptedPreferences private val preferences: SharedPreferences,
) {
    private fun key(origin: String): String = "access_gateway_v1:$origin"

    fun contains(origin: String): Boolean = preferences.contains(key(origin))

    fun read(origin: String): AccessHeaders? {
        if (!contains(origin)) return null
        return try {
            val record = JSONObject(checkNotNull(preferences.getString(key(origin), null)))
            check(record.getString("origin") == origin)
            val values = record.getJSONArray("headers")
            checkNotNull(
                AccessHeaders.create(
                    values.getString(0), values.getString(1),
                    values.getString(2), values.getString(3),
                ),
            )
        } catch (_: Exception) {
            // Do not expose parser errors or the encrypted payload to network logs.
            throw IOException("Cannot unlock gateway settings. Re-enter the service token.")
        }
    }

    fun write(origin: String, headers: AccessHeaders?): Boolean {
        require(AccessHeaders.origin(origin) == origin)
        val value = headers?.let {
            JSONObject().put("origin", origin).put("headers", JSONArray(it.values())).toString()
        }
        return preferences.edit().putString(key(origin), value).commit()
    }
}
