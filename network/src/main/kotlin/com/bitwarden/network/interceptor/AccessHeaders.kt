package com.bitwarden.network.interceptor

import okhttp3.HttpUrl
import okhttp3.HttpUrl.Companion.toHttpUrlOrNull
import okhttp3.Interceptor
import okhttp3.Response

/** A closed set of gateway credentials, never general-purpose HTTP overrides. */
class AccessHeaders private constructor(
    private val id: String,
    private val secret: String,
    private val extraName: String,
    private val extraValue: String,
) {
    fun values(): List<String> = listOf(id, secret, extraName, extraValue)

    override fun toString(): String = "AccessHeaders(REDACTED)"

    companion object {
        const val CLIENT_ID = "CF-Access-Client-Id"
        const val CLIENT_SECRET = "CF-Access-Client-Secret"
        private val custom = Regex("X-[a-zA-Z0-9_-]{1,60}", RegexOption.IGNORE_CASE)

        /** Accept a complete Cloudflare pair and/or one custom gateway header. */
        fun create(id: String, secret: String, name: String, value: String): AccessHeaders? {
            if (id.isEmpty() != secret.isEmpty() || name.isEmpty() != value.isEmpty()) return null
            if (id.isEmpty() && name.isEmpty()) return null
            if (name.isNotEmpty() && (!custom.matches(name) ||
                name.startsWith("X-Forwarded", ignoreCase = true) ||
                name.equals("X-Real-IP", ignoreCase = true))) return null
            if (listOf(id, secret, value).any { s ->
                    s.length > 4096 || s.any { it.code !in 33..126 }
                }
            ) return null
            return AccessHeaders(id, secret, name, value)
        }

        /** Require an explicit dedicated HTTPS origin, with no path or credentials. */
        fun origin(server: String): String? {
            if (!server.startsWith("https://", ignoreCase = true)) return null
            if (server.any { it.isWhitespace() || it in "@\\?#%" }) return null
            if ('/' in server.substring(8).removeSuffix("/")) return null
            val url = server.toHttpUrlOrNull() ?: return null
            return url.origin()
        }
    }

    internal fun applyTo(request: okhttp3.Request): okhttp3.Request = request.newBuilder().apply {
        if (id.isNotEmpty()) {
            header(CLIENT_ID, id)
            header(CLIENT_SECRET, secret)
        }
        if (extraName.isNotEmpty()) header(extraName, extraValue)
    }.build()
}

private fun HttpUrl.origin(): String? =
    if (!isHttps || username.isNotEmpty() || password.isNotEmpty()) null
    else newBuilder().encodedPath("/").query(null).fragment(null).build().toString()

/**
 * Installed last, after base URL replacement and logging. OkHttp re-enters this network
 * interceptor for each redirect. Only the request on the wire gets the secret. Returning
 * the input request prevents OkHttp follow-ups and callers from retaining our headers.
 */
class AccessInterceptor(
    private val lookup: (String) -> AccessHeaders?,
) : Interceptor {
    override fun intercept(chain: Interceptor.Chain): Response {
        val request = chain.request()
        val headers = request.url.origin()?.let(lookup) ?: return chain.proceed(request)
        return chain.proceed(headers.applyTo(request)).newBuilder().request(request).build()
    }
}
