package com.yuyin.reverb.data.remote

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Spotify OAuth PKCE 的纯判据(1.1.9)。与鸿蒙 `SpotifySource.test.ets` 同一组向量:
 * RFC 7636 附录 B 的 verifier → S256 challenge、授权 URL 字段、回调解析。
 */
class SpotifySourceTest {

    @Test
    fun challengeMatchesRfc7636Vector() {
        assertEquals(
            "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM",
            SpotifySource.challenge("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk")
        )
    }

    @Test
    fun buildAuthUrlCarriesPkceAndState() {
        val req = SpotifySource.buildAuthUrl("my-client-id")
        assertTrue(req.url.startsWith("https://accounts.spotify.com/authorize?"))
        assertTrue(req.url.contains("client_id=my-client-id"))
        assertTrue(req.url.contains("code_challenge_method=S256"))
        assertTrue(req.url.contains("code_challenge="))
        assertTrue(req.url.contains("state="))
        assertTrue(req.url.contains("redirect_uri=reverb-spotify%3A%2F%2Fcallback"))
        assertEquals(64, req.verifier.length)
        assertEquals(32, req.state.length)
    }

    @Test
    fun sanitizeClientIdStripsWhitespace() {
        assertEquals("0123456789abcdef0123456789abcdef", SpotifySource.sanitizeClientId("  0123456789abcdef\n0123456789abcdef \t"))
    }

    @Test
    fun sanitizeClientIdStripsInvisibleCharacters() {
        // 零宽空格、BOM、不换行空格混进 client_id 会被 Spotify 判成 invalid client id
        assertEquals(
            "0123456789abcdef0123456789abcdef",
            SpotifySource.sanitizeClientId("\uFEFF0123456789\u200Babcd\u00A0ef0123456789abcdef")
        )
    }

    @Test
    fun looksLikeClientIdChecksThirtyTwoHex() {
        assertTrue(SpotifySource.looksLikeClientId("0123456789abcdef0123456789ABCDEF"))
        assertTrue(!SpotifySource.looksLikeClientId("0123456789abcdef"))
        assertTrue(!SpotifySource.looksLikeClientId("0123456789abcdef0123456789abcdeg"))
    }

    @Test
    fun parseCallbackReadsCodeStateError() {
        val (code, state, error) = SpotifySource.parseCallback(
            "reverb-spotify://callback?code=abc123&state=xyz"
        )
        assertEquals("abc123", code)
        assertEquals("xyz", state)
        assertEquals("", error)
        val (badCode, _, badError) = SpotifySource.parseCallback(
            "reverb-spotify://callback?error=access_denied"
        )
        assertEquals("", badCode)
        assertEquals("access_denied", badError)
    }
}
