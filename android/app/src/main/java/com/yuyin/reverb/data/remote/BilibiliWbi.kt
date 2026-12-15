package com.yuyin.reverb.data.remote

import java.security.MessageDigest

/**
 * B 站 WBI 签名(纯逻辑,可单测)。
 *
 * 为什么需要它:2026-10-28 把 `x/space/<mid>/arc/search`(UP 主投稿列表)记成
 * 「被风控挡住(-352/-412/-799),所以订阅 UP 主不做」—— 2026-12-14 复测发现,
 * 挡住的不是接口本身,而是**没带签名**:同一台机器、同一出口,带正确 `w_rid` 的
 * `x/space/wbi/arc/search` 匿名就回 `code=0` + 30 条 vlist,翻页也通;不带签名
 * 则回 `-352 风控校验失败` 或 HTTP 412。
 *
 * 算法与公开的 WBI 口径一致,不涉及任何账号凭证:
 *  1. `x/web-interface/nav` 返回 `data.wbi_img.img_url` / `sub_url`(未登录也下发);
 *  2. 取两个 URL 的文件名(去扩展名)拼成 64 位 rawKey;
 *  3. 按 [MIXIN_TAB] 重排后取前 32 位得到 mixinKey;
 *  4. 参数加 `wts`(秒级时间戳)、value 过滤 `!'()*`、按 key 排序、percent 编码,
 *     拼上 mixinKey 做 MD5 即 `w_rid`。
 *
 * 注意:签名只解决「`arc/search` 被挡」这一条。搜索接口(`search/type`)本来就
 * 不校验签名,且带上 Cookie 反而会被软拦(v_voucher 零条)—— 不要把签名顺手
 * 加到搜索上去,那是另一套端点口径(见 `BilibiliSource` 类注释)。
 */
object BilibiliWbi {

    /** 公开的 mixin key 重排表(64 个索引,取重排后的前 32 位)。 */
    private val MIXIN_TAB = intArrayOf(
        46, 47, 18, 2, 53, 8, 23, 32, 15, 50, 10, 31, 58, 3, 45, 35,
        27, 43, 5, 49, 33, 9, 42, 19, 29, 28, 14, 39, 12, 38, 41, 13,
        37, 48, 7, 16, 24, 55, 40, 61, 26, 17, 0, 1, 60, 51, 30, 4,
        22, 25, 54, 21, 56, 59, 6, 63, 57, 62, 11, 36, 20, 34, 44, 52
    )

    /** 从 `wbi_img.img_url` / `sub_url` 取文件名(去扩展名)。 */
    fun keyOf(url: String): String {
        val name = url.substringAfterLast('/')
        return if (name.contains('.')) name.substringBefore('.') else name
    }

    fun mixinKey(imgKey: String, subKey: String): String {
        val raw = imgKey + subKey
        val sb = StringBuilder(32)
        for (i in MIXIN_TAB) {
            if (i < raw.length && sb.length < 32) sb.append(raw[i])
        }
        return sb.toString()
    }

    /**
     * 生成带 `wts` 与 `w_rid` 的完整 query(不含前导 `?`)。
     * 调用方传的参数里不应包含 `wts` / `w_rid`(会被这里覆盖)。
     */
    fun sign(params: Map<String, String>, mixinKey: String, wts: Long = System.currentTimeMillis() / 1000): String {
        val all = LinkedHashMap<String, String>()
        for ((k, v) in params) all[k] = sanitize(v)
        all["wts"] = wts.toString()
        val query = all.keys.sorted().joinToString("&") { k ->
            "${percentEncode(k)}=${percentEncode(all[k] ?: "")}"
        }
        val wRid = md5Hex(query + mixinKey)
        return "$query&w_rid=$wRid"
    }

    /** 过滤 `!'()*` 五个字符(与 B 站 Web 端 `encodeURIComponent` 前的清洗一致)。 */
    fun sanitize(value: String): String {
        var s = value
        for (ch in "!'()*") s = s.replace(ch.toString(), "")
        return s
    }

    /**
     * percent 编码,对齐 JS 的 `encodeURIComponent`:
     * 不编码 `A-Za-z0-9-_.~`,空格编成 `%20`(不是 `+`)。
     * 不用 `java.net.URLEncoder`:它把空格编成 `+`、又保留 `*`,两处都与签名口径不符。
     */
    fun percentEncode(s: String): String {
        val bytes = s.toByteArray(Charsets.UTF_8)
        val sb = StringBuilder(bytes.size * 3)
        for (b in bytes) {
            val c = b.toInt() and 0xFF
            val ch = c.toChar()
            if (ch in 'A'..'Z' || ch in 'a'..'z' || ch in '0'..'9' || ch == '-' || ch == '_' || ch == '.' || ch == '~') {
                sb.append(ch)
            } else {
                sb.append('%')
                sb.append("0123456789ABCDEF"[c shr 4])
                sb.append("0123456789ABCDEF"[c and 0x0F])
            }
        }
        return sb.toString()
    }

    fun md5Hex(s: String): String {
        val digest = MessageDigest.getInstance("MD5").digest(s.toByteArray(Charsets.UTF_8))
        val sb = StringBuilder(digest.size * 2)
        for (b in digest) {
            val v = b.toInt() and 0xFF
            sb.append("0123456789abcdef"[v shr 4])
            sb.append("0123456789abcdef"[v and 0x0F])
        }
        return sb.toString()
    }
}
