package com.yuyin.reverb.data.local

import android.content.Context
import com.yuyin.reverb.util.Logger
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import org.json.JSONObject
import java.io.File
import java.security.SecureRandom

/**
 * 网易云账号登录态：`netease_auth.json`。
 *
 * 三条边界与 B 站账号账本相同：
 *  1. 只存这台设备，不进系统备份、不进手动备份、不进局域网同步；
 *  2. 只发给 `music.163.com` / `interface*.music.163.com`，不碰其他主机；
 *  3. 日志只记昵称与用户编号，Cookie 一个字都不写。
 *
 * 没有登录也能搜索和播放免费曲目。登录只用于取得账号本来就有权播放的曲目地址；
 * 会员到期、曲目下架或地区限制仍由网易云决定，余音不绕过这些判定。
 */
class NeteaseAuthStore(context: Context) {

    data class Auth(
        val cookie: String,
        val userId: String,
        val nickname: String,
        val savedAt: Long
    )

    private val file = File(context.filesDir, "netease_auth.json")
    private val lock = Any()
    private val random = SecureRandom()
    private val _auth = MutableStateFlow(load())
    val auth: StateFlow<Auth?> = _auth

    /**
     * EAPI 客户端身份里的设备号。已保存的账号 Cookie 若自带 deviceId，以它为准；
     * 否则用这份本机持久值。每次随机会在服务端看来像换设备，不利于账号风控，所以落盘。
     */
    val deviceId: String = run {
        val fromCookie = _auth.value?.cookie?.split(';')?.map { it.trim() }?.firstOrNull {
            it.startsWith("deviceId=", ignoreCase = true)
        }?.substringAfter('=')?.takeIf { it.isNotBlank() }
        fromCookie ?: persistentDeviceId()
    }

    val isLoggedIn: Boolean get() = _auth.value != null

    fun cookieHeader(): String {
        val base = _auth.value?.cookie.orEmpty()
        return withIdentity(base, deviceId)
    }

    /** 只带客户端身份、不带登录态的 Cookie；生成登录二维码时用。 */
    fun identityCookie(): String = withIdentity("", deviceId)

    /** 最近一次登录成功时保存的服务端 Cookie。没有登录时返回空串。 */
    fun rawCookie(): String = _auth.value?.cookie.orEmpty()

    fun save(cookie: String, userId: String, nickname: String) {
        val clean = cookie.split(';').map { it.trim() }.filter { it.contains('=') }.distinctBy {
            it.substringBefore('=').trim().lowercase()
        }.joinToString("; ")
        if (clean.isBlank()) return
        synchronized(lock) {
            val auth = Auth(clean, userId.trim(), nickname.trim(), System.currentTimeMillis())
            _auth.value = auth
            runCatching {
                val tmp = File(file.parentFile, file.name + ".tmp")
                tmp.writeText(JSONObject()
                    .put("cookie", auth.cookie)
                    .put("userId", auth.userId)
                    .put("nickname", auth.nickname)
                    .put("savedAt", auth.savedAt)
                    .toString())
                if (file.exists()) file.delete()
                tmp.renameTo(file)
            }.onFailure { Logger.w(TAG, "persist failed") }
        }
        Logger.i(TAG, "save user=${_auth.value?.userId.orEmpty()} nickname=${_auth.value?.nickname.orEmpty()}")
    }

    fun clear() {
        synchronized(lock) {
            if (_auth.value == null) return
            _auth.value = null
            if (file.exists()) file.delete()
        }
        Logger.i(TAG, "clear")
    }

    private fun load(): Auth? {
        if (!file.exists()) return null
        return runCatching {
            val root = JSONObject(file.readText())
            val cookie = root.optString("cookie")
            if (cookie.isBlank()) return null
            Auth(cookie, root.optString("userId"), root.optString("nickname"), root.optLong("savedAt"))
        }.getOrNull()
    }

    private fun persistentDeviceId(): String {
        val deviceFile = File(file.parentFile, "netease_device.json")
        runCatching {
            if (deviceFile.exists()) {
                val id = JSONObject(deviceFile.readText()).optString("deviceId")
                if (id.matches(Regex("[0-9A-Fa-f]{52}"))) return id.uppercase()
            }
        }
        val id = (1..52).map { "0123456789ABCDEF"[random.nextInt(16)] }.joinToString("")
        runCatching { deviceFile.writeText(JSONObject().put("deviceId", id).toString()) }
        return id
    }

    private companion object {
        const val TAG = "NeteaseAuth"

        /** 与官方 PC 客户端同形；服务端按这组字段判定客户端类型与可返回的音质。 */
        fun withIdentity(cookie: String, deviceId: String): String {
            val fields = linkedMapOf(
                "os" to "pc",
                "appver" to "3.0.6",
                "osver" to "10.0.19045",
                "channel" to "netease",
                "deviceId" to deviceId,
                "buildver" to (System.currentTimeMillis() / 1000).toString()
            )
            val out = LinkedHashMap<String, String>()
            for (part in cookie.split(';')) {
                val key = part.substringBefore('=', "").trim()
                val value = part.substringAfter('=', "").trim()
                if (key.isEmpty() || value.isEmpty()) continue
                val lower = key.lowercase()
                // 身份字段由本机统一填，用户 Cookie 里旧值可能属于另一台设备。
                if (fields.containsKey(lower) && lower != "deviceid") {
                    out[key] = fields.getValue(lower)
                } else {
                    out[key] = value
                }
            }
            for ((key, value) in fields) {
                if (out.keys.none { it.equals(key, ignoreCase = true) }) {
                    if (key == "deviceId" && out.keys.any { it.equals("deviceId", ignoreCase = true) }) continue
                    out[key] = value
                }
            }
            return out.entries.joinToString("; ") { "${it.key}=${it.value}" }
        }
    }
}
