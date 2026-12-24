package com.yuyin.reverb.data.remote

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/**
 * Spotify 网页登录(非官方接口)的纯判据:Base32、TOTP、Cookie 取 sp_dc、nuance 解析。
 * TOTP 用 RFC 6238 附录 B 的标准向量(密钥是 ASCII "12345678901234567890" 的 Base32),
 * 只校验末 6 位。
 */
class SpotifyWebAuthTest {

    private val rfcSecret = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ"

    @Test
    fun base32DecodeMatchesRfc4648() {
        assertEquals("foo", String(SpotifyWebAuth.base32Decode("MZXW6===")))
        assertEquals(
            "12345678901234567890",
            String(SpotifyWebAuth.base32Decode(rfcSecret))
        )
    }

    @Test
    fun totpMatchesRfc6238Vectors() {
        // RFC 6238 附录 B 的 8 位结果,取后 6 位
        assertEquals("287082", SpotifyWebAuth.totp(rfcSecret, 59))
        assertEquals("081804", SpotifyWebAuth.totp(rfcSecret, 1111111109))
        assertEquals("005924", SpotifyWebAuth.totp(rfcSecret, 1234567890))
        assertEquals("279037", SpotifyWebAuth.totp(rfcSecret, 2000000000))
        assertEquals("353130", SpotifyWebAuth.totp(rfcSecret, 20000000000))
    }

    @Test
    fun totpStaysSameWithinThirtySecondStep() {
        // 1_700_000_010 正好是 30 秒步长的起点
        val base = 1_700_000_010L
        assertEquals(
            SpotifyWebAuth.totp(rfcSecret, base),
            SpotifyWebAuth.totp(rfcSecret, base + 29)
        )
        // 跨到下一步应该变
        assertEquals(false, SpotifyWebAuth.totp(rfcSecret, base) == SpotifyWebAuth.totp(rfcSecret, base + 30))
    }

    @Test
    fun parseSpDcFindsValueAmongOtherCookies() {
        assertEquals(
            "AQBxyz_-123",
            SpotifyWebAuth.parseSpDc("a=1; sp_dc=AQBxyz_-123; sp_key=abc")
        )
        assertEquals("only", SpotifyWebAuth.parseSpDc("sp_dc=only"))
        assertNull(SpotifyWebAuth.parseSpDc("a=1; sp_key=abc"))
        assertNull(SpotifyWebAuth.parseSpDc("sp_dc="))
        assertNull(SpotifyWebAuth.parseSpDc(""))
    }

    @Test
    fun parseNuancePicksHighestVersion() {
        val json = """[{"s":"OLD","v":50},{"s":"NEW","v":61},{"s":"MID","v":55}]"""
        assertEquals("NEW" to 61, SpotifyWebAuth.parseNuance(json))
        assertNull(SpotifyWebAuth.parseNuance("not json"))
        assertNull(SpotifyWebAuth.parseNuance("[]"))
        assertNull(SpotifyWebAuth.parseNuance("""[{"s":"","v":1}]"""))
    }
}
