package com.yuyin.reverb.data.local

import android.content.Context
import com.yuyin.reverb.util.Logger
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import org.json.JSONObject
import java.io.File

/**
 * B 站账号登录态账本:`bilibili_auth.json`。
 *
 * 三条口径(与 `FeedAuthStore` 的私有源凭据同一套):
 *  1. **只存本机、不进任何备份。** 系统级备份是白名单制(`backup_rules.xml` 没列这个文件),
 *     手动备份(`BackupManager`)只导出订阅列表。换机后要重新扫码 —— 登录凭证不该跟着
 *     JSON 到处走,这和项目「零后端、无账号」的底线并不冲突:这是用户主动关联的**外部**
 *     平台账号,不是余音自己的账号体系。
 *  2. **只发给 B 站自己的接口域。** [cookieHeader] 只由 `BilibiliSource` 拼进
 *     `api.bilibili.com` / `passport.bilibili.com` 的请求,不碰任何其它主机。
 *  3. **日志只记 mid 与昵称,不记 Cookie。** `SESSDATA` 等同于登录口令。
 *
 * 不加密:与应用里其余 JSON 账本一样落在 filesDir(系统给每个应用独立的私有目录),
 * 没有 Keystore 支持时"加密"只是把钥匙放在同一台设备上,不值得多一层自欺。
 */
class BilibiliAuthStore(context: Context) {

    /** 登录态快照。`cookie` 为拼好的请求头值(如 `SESSDATA=…; bili_jct=…`)。 */
    data class Auth(
        val cookie: String,
        val mid: String,
        val uname: String,
        val face: String,
        val savedAt: Long
    )

    private val file = File(context.filesDir, "bilibili_auth.json")
    private val lock = Any()

    private val _auth = MutableStateFlow<Auth?>(load())
    val auth: StateFlow<Auth?> = _auth

    val isLoggedIn: Boolean get() = _auth.value != null

    /** 当前 Cookie 请求头;未登录回 null。 */
    fun cookieHeader(): String? = _auth.value?.cookie

    fun currentMid(): String? = _auth.value?.mid

    fun save(cookie: String, mid: String, uname: String, face: String) {
        if (cookie.isBlank() || mid.isBlank()) return
        synchronized(lock) {
            val auth = Auth(cookie.trim(), mid.trim(), uname, face, System.currentTimeMillis())
            _auth.value = auth
            persistLocked(auth)
        }
        Logger.i(TAG, "save mid=$mid uname=$uname")
    }

    fun clear() {
        synchronized(lock) {
            if (_auth.value == null) return
            _auth.value = null
            if (file.exists()) file.delete()
        }
        Logger.i(TAG, "clear")
    }

    private fun persistLocked(auth: Auth) {
        val root = JSONObject()
            .put("cookie", auth.cookie)
            .put("mid", auth.mid)
            .put("uname", auth.uname)
            .put("face", auth.face)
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
            val cookie = root.optString("cookie")
            val mid = root.optString("mid")
            if (cookie.isBlank() || mid.isBlank()) return null
            Auth(
                cookie = cookie,
                mid = mid,
                uname = root.optString("uname"),
                face = root.optString("face"),
                savedAt = root.optLong("savedAt")
            )
        }.getOrNull()
    }

    private companion object {
        const val TAG = "BiliAuth"
    }
}
