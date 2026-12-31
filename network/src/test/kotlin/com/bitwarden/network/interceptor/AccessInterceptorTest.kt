package com.bitwarden.network.interceptor

import io.mockk.every
import io.mockk.mockk
import okhttp3.Interceptor
import okhttp3.Protocol
import okhttp3.Request
import okhttp3.Response
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class AccessInterceptorTest {
    private val credentials = checkNotNull(
        AccessHeaders.create("device.access", "test-only", "X-Vault", "custom"),
    )
    private val interceptor = AccessInterceptor { origin ->
        credentials.takeIf { origin == "https://vault.example.org/" }
    }

    private fun send(input: Request): Pair<Request, Response> {
        val chain = mockk<Interceptor.Chain>()
        lateinit var wire: Request
        every { chain.request() } returns input
        every { chain.proceed(any()) } answers {
            wire = firstArg<Request>()
            Response.Builder().request(wire).code(307).message("Redirect")
                .protocol(Protocol.HTTP_1_1).build()
        }
        val result = interceptor.intercept(chain)
        return wire to result
    }

    @Test
    fun headersDoNotFollowCrossOriginRedirects() {
        val request = Request.Builder().url("https://VAULT.example.org:443/api/sync?q=1")
            .header("Authorization", "Bearer example").build()
        val (wire, response) = send(request)
        assertEquals("device.access", wire.header(AccessHeaders.CLIENT_ID))
        assertEquals("test-only", wire.header(AccessHeaders.CLIENT_SECRET))
        assertEquals("custom", wire.header("X-Vault"))
        assertEquals("Bearer example", wire.header("Authorization"))
        assertEquals(request.headers, response.request.headers)
        listOf(
            "https://other.example.org", "https://vault.example.org:444",
            "http://vault.example.org", "https://vault.example.org.evil.example",
            "https://x.vault.example.org", "https://vault.example.org@other.example.org",
        ).forEach { url ->
            val next = response.request.newBuilder().url(url).build()
            assertEquals(request.headers, send(next).first.headers)
        }
    }

    @Test
    fun onlyDedicatedHttpsOriginsAreValid() {
        assertEquals("https://vault.test/", AccessHeaders.origin("https://VAULT.test:443"))
        assertEquals("https://[::1]:8080/", AccessHeaders.origin("https://[::1]:8080/"))
        listOf(
            "", "http://vault.test", "https://user@vault.test", "https://vault.test/?q=1",
            "https://vault.test/x", "https://vault.test/..", "https://vault.test#secret",
        ).forEach { assertNull(AccessHeaders.origin(it)) }
    }

    @Test
    fun rejectInjectionPartialPairsInvalidNamesAndEmptyDrafts() {
        assertNull(AccessHeaders.create("id", "", "", ""))
        assertNull(AccessHeaders.create("", "", "", ""))
        assertNull(AccessHeaders.create("id", "foo\r\nBad:1", "", ""))
        assertNull(AccessHeaders.create("", "", "Authorization", "test"))
        assertNull(AccessHeaders.create("", "", "X-Forwarded-For", "localhost"))
        assertNull(AccessHeaders.create("", "", "X-Invalid:", "test"))
        assertNull(AccessHeaders.create("", "", "X-Vault", ""))
        assertTrue(AccessHeaders.create("", "", "X-Vault", "test") != null)
        assertTrue(AccessHeaders.create("id", "secret", "", "") != null)
        assertEquals("AccessHeaders(REDACTED)", credentials.toString())
    }
}
