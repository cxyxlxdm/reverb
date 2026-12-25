package com.yuyin.reverb.data.local

import android.content.Context
import com.yuyin.reverb.util.Logger
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import org.json.JSONObject
import java.io.File

/**
 * Spotify 账号登录态账本:`spotify_auth.json`。
 *
 * 与 [BilibiliAuthStore] 同一套口径:
 *  1. **只存本机、不进任何备份**(系统备份白名单不含它,手动备份只导出订阅)。
 *  2. **只发给 Spotify 自己的接口域**(`api.spotify.com` / `accounts.spotify.com`),
 *     由 [com.yuyin.reverb.data.remote.SpotifySource] 取用。
 *  3. **日志只记用户 id 与昵称**,access / refresh token 一个字符都不写。
 *
 * 另外存一份 Spotify Client ID(公开的 OAuth 应用标识,不是机密):仓库里没有内置一个
 * 开发者应用,所以既允许构建时写死默认值,也允许用户在面板里填自己的 Client ID;
 * 它放在 SharedPreferences 里,退出登录不会丢。
 *
 * 两种登录方式(用户在面板里自己选,选择记在 `spotify_auth_mode`):
 *  - [MODE_OFFICIAL]:Spotify 官方 OAuth 2.0 授权码 + PKCE,需要用户自备 Client ID;
 *    Spotify 自 2026 年 2 月起要求开发者主账号为 Premium,所以不是所有人都能用。
 *  - [MODE_COOKIE]:网页登录,从应用内 WebView 的 Spotify 登录会话里取 `sp_dc` Cookie,
 *    换网页版访问令牌。不需要 Premium,但走的是网页版内部接口(非官方)。
 *    `sp_dc` 是登录凭证,和令牌一样只存本机私有文件 `spotify_cookie.json`,不进备份/日志。
 */
class SpotifyAuthStore(context: Context) {

    data class Auth(
        val accessToken: String,
        val refreshToken: String,
        val expiresAt: Long,
        val userId: String,
        val displayName: String,
        val imageUrl: String,
        val savedAt: Long
    )

    private val prefs = context.getSharedPreferences("reverb_settings", Context.MODE_PRIVATE)
    private val file = File(context.filesDir, "spotify_auth.json")
    private val cookieFile = File(context.filesDir, "spotify_cookie.json")
    private val lock = Any()

    private val _auth = MutableStateFlow<Auth?>(load())
    val auth: StateFlow<Auth?> = _auth

    private val _clientId = MutableStateFlow(prefs.getString(KEY_CLIENT_ID, "") ?: "")
    val clientId: StateFlow<String> = _clientId

    private val _mode = MutableStateFlow(loadMode())
    val mode: StateFlow<String> = _mode

    /**
     * 最近一次授权回调地址(`reverb-spotify://callback?code=…`)。用 StateFlow 而不是
     * SharedFlow:回调可能发生在界面还没订阅时(进程被系统回收后冷启动),留在状态里
     * 等面板来取;取走后由 [consumeCallback] 清空。
     */
    private val _callback = MutableStateFlow<String?>(null)
    val callback: StateFlow<String?> = _callback

    val isLoggedIn: Boolean get() = _auth.value != null

    /** MainActivity 收到深链时调用。 */
    fun onCallbackUrl(url: String) {
        _callback.value = url
    }

    fun consumeCallback() {
        _callback.value = null
    }

    /** 授权请求的 PKCE verifier 与 state 先落盘:浏览器授权期间本进程可能被回收。 */
    fun savePending(verifier: String, state: String) {
        prefs.edit().putString(KEY_PENDING_VERIFIER, verifier).putString(KEY_PENDING_STATE, state).apply()
    }

    fun pendingVerifier(): String = prefs.getString(KEY_PENDING_VERIFIER, "") ?: ""

    fun pendingState(): String = prefs.getString(KEY_PENDING_STATE, "") ?: ""

    fun clearPending() {
        prefs.edit().remove(KEY_PENDING_VERIFIER).remove(KEY_PENDING_STATE).apply()
    }

    /** 构建时没有内置 Client ID 时,面板会引导用户填一个;填过就用填的。 */
    fun currentClientId(): String = _clientId.value.trim().ifBlank { DEFAULT_CLIENT_ID }

    fun saveClientId(id: String) {
        val v = id.trim()
        prefs.edit().putString(KEY_CLIENT_ID, v).apply()
        _clientId.value = v
    }

    /**
     * 没存过选择时:填过 Client ID 的老用户默认官方方式(沿用原配置),
     * 其他人默认网页登录(不需要 Premium,不会一上来就撞到灰掉的 Create app)。
     */
    private fun loadMode(): String {
        val saved = prefs.getString(KEY_AUTH_MODE, null)
        if (saved == MODE_OFFICIAL || saved == MODE_COOKIE) return saved
        return if (_clientId.value.isNotBlank()) MODE_OFFICIAL else MODE_COOKIE
    }

    fun currentMode(): String = _mode.value

    fun saveMode(mode: String) {
        val m = if (mode == MODE_OFFICIAL) MODE_OFFICIAL else MODE_COOKIE
        prefs.edit().putString(KEY_AUTH_MODE, m).apply()
        _mode.value = m
    }

    /** 网页登录拿到的会话 Cookie(登录凭证);只存本机私有文件,不进备份。 */
    fun spDc(): String? {
        if (!cookieFile.exists()) return null
        return runCatching {
            JSONObject(cookieFile.readText()).optString("spDc").takeIf { it.isNotBlank() }
        }.getOrNull()
    }

    fun saveSpDc(value: String) {
        val v = value.trim()
        if (v.isBlank()) return
        synchronized(lock) {
            runCatching {
                val tmp = File(cookieFile.parentFile, cookieFile.name + ".tmp")
                tmp.writeText(JSONObject().put("spDc", v).put("savedAt", System.currentTimeMillis()).toString())
                if (cookieFile.exists()) cookieFile.delete()
                tmp.renameTo(cookieFile)
            }.onFailure { Logger.w(TAG, "save sp_dc failed") }
        }
    }

    fun clearSpDc() {
        synchronized(lock) { if (cookieFile.exists()) cookieFile.delete() }
    }

    fun accessToken(): String? = _auth.value?.accessToken?.takeIf { it.isNotBlank() }

    fun refreshToken(): String? = _auth.value?.refreshToken?.takeIf { it.isNotBlank() }

    fun saveTokens(access: String, refresh: String, expiresInSec: Long,
                   userId: String, displayName: String, imageUrl: String) {
        // 网页登录没有 refresh token(过期用 sp_dc 重新换),所以只要求 access 非空。
        if (access.isBlank()) return
        synchronized(lock) {
            val auth = Auth(
                accessToken = access.trim(),
                refreshToken = refresh.trim(),
                expiresAt = System.currentTimeMillis() + expiresInSec.coerceAtLeast(0L) * 1000L,
                userId = userId,
                displayName = displayName,
                imageUrl = imageUrl,
                savedAt = System.currentTimeMillis()
            )
            _auth.value = auth
            persistLocked(auth)
        }
        Logger.i(TAG, "save userId=$userId name=$displayName")
    }

    /** 刷新令牌后只换 token 与过期时刻,保留用户资料。 */
    fun updateTokens(access: String, refresh: String?, expiresInSec: Long) {
        val cur = _auth.value ?: return
        if (access.isBlank()) return
        synchronized(lock) {
            val auth = cur.copy(
                accessToken = access.trim(),
                refreshToken = refresh?.takeIf { it.isNotBlank() } ?: cur.refreshToken,
                expiresAt = System.currentTimeMillis() + expiresInSec.coerceAtLeast(0L) * 1000L,
                savedAt = System.currentTimeMillis()
            )
            _auth.value = auth
            persistLocked(auth)
        }
    }

    /** 补全/刷新账号资料(昵称、头像);不改令牌。老登录态缺资料时用它回填。 */
    fun updateProfile(userId: String, displayName: String, imageUrl: String) {
        val cur = _auth.value ?: return
        if (userId.isBlank() && displayName.isBlank() && imageUrl.isBlank()) return
        val next = cur.copy(
            userId = userId.ifBlank { cur.userId },
            displayName = displayName.ifBlank { cur.displayName },
            imageUrl = imageUrl.ifBlank { cur.imageUrl }
        )
        if (next == cur) return
        synchronized(lock) {
            _auth.value = next
            persistLocked(next)
        }
    }

    fun clear() {
        synchronized(lock) {
            val had = _auth.value != null || cookieFile.exists()
            if (!had) return
            _auth.value = null
            if (file.exists()) file.delete()
            if (cookieFile.exists()) cookieFile.delete()
        }
        Logger.i(TAG, "clear")
    }

    private fun persistLocked(auth: Auth) {
        val root = JSONObject()
            .put("accessToken", auth.accessToken)
            .put("refreshToken", auth.refreshToken)
            .put("expiresAt", auth.expiresAt)
            .put("userId", auth.userId)
            .put("displayName", auth.displayName)
            .put("imageUrl", auth.imageUrl)
            .put("savedAt", auth.savedAt)
        runCatching {
            val tmp = File(file.parentFile, file.name + ".tmp")
            tmp.writeText(root.toString())
            if (file.exists()) file.delete()
            tmp.renameTo(file)
        }.onFailure { Logger.w(TAG, "persist failed") }
    }

    private fun load(): Auth? {
        if (!file.exists()) return null
        return runCatching {
            val root = JSONObject(file.readText())
            val access = root.optString("accessToken")
            val refresh = root.optString("refreshToken")
            if (access.isBlank()) return null
            Auth(
                accessToken = access,
                refreshToken = refresh,
                expiresAt = root.optLong("expiresAt"),
                userId = root.optString("userId"),
                displayName = root.optString("displayName"),
                imageUrl = root.optString("imageUrl"),
                savedAt = root.optLong("savedAt")
            )
        }.getOrNull()
    }

    companion object {
        private const val TAG = "SpotifyAuth"
        private const val KEY_CLIENT_ID = "spotify_client_id"
        private const val KEY_AUTH_MODE = "spotify_auth_mode"
        private const val KEY_PENDING_VERIFIER = "spotify_pending_verifier"
        private const val KEY_PENDING_STATE = "spotify_pending_state"

        /** 官方 OAuth 2.0 + PKCE(需要用户自己的 Client ID;Spotify 要求主账号 Premium)。 */
        const val MODE_OFFICIAL = "official"

        /** 网页登录(WebView 取 sp_dc Cookie 换网页版令牌;非官方接口,不需要 Premium)。 */
        const val MODE_COOKIE = "cookie"

        /**
         * 可选的构建期内置 Client ID(公开标识,不是 secret)。
         * 留空时由用户在 Spotify 面板里填写并保存在本机。
         */
        const val DEFAULT_CLIENT_ID = ""
    }
}
