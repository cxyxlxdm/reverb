package com.yuyin.reverb.data.remote

import java.security.MessageDigest
import javax.crypto.Cipher
import javax.crypto.spec.SecretKeySpec

/**
 * 网易云 EAPI 请求签名。
 *
 * 非公开接口要求把「路径 + 业务参数 JSON + 二者的 MD5」拼成一个包，再用固定密钥做
 * AES-128-ECB。密钥是客户端内置值，不是账号凭证；账号态仍然只靠 Cookie 里的
 * `MUSIC_U`。这里只做请求侧，不处理写接口的加密响应。
 *
 * 格式与参考实现一致：`{path}-36cd479b6b5-{json}-36cd479b6b5-{md5}`，
 * 其中 path 是 `/eapi/...` 换成 `/api/...` 之后的路径。搜索等只读接口走明文 `/api/`，
 * 取播放地址必须走 EAPI —— 匿名明文请求会被静默降级成标准音质或试听。
 */
object NeteaseCrypto {
    private val AES_KEY = "e82ckenh8dichen8".toByteArray(Charsets.UTF_8)
    private const val SEPARATOR = "-36cd479b6b5-"

    fun encryptParams(apiPath: String, payloadJson: String): String {
        require(apiPath.startsWith("/api/") && "\n" !in apiPath) { "invalid api path" }
        val sign = md5("nobody${apiPath}use${payloadJson}md5forencrypt")
        val plain = "$apiPath$SEPARATOR$payloadJson$SEPARATOR$sign"
        val cipher = Cipher.getInstance("AES/ECB/PKCS5Padding")
        cipher.init(Cipher.ENCRYPT_MODE, SecretKeySpec(AES_KEY, "AES"))
        return cipher.doFinal(plain.toByteArray(Charsets.UTF_8)).joinToString("") { "%02x".format(it) }
    }

    private fun md5(text: String): String = MessageDigest.getInstance("MD5")
        .digest(text.toByteArray(Charsets.UTF_8)).joinToString("") { "%02x".format(it) }
}
