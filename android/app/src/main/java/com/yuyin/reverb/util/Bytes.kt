package com.yuyin.reverb.util

/**
 * 字节数的人类可读写法(`228.1 MB`)。设置页的占用统计与模型下载进度共用一份 ——
 * 两处各写一遍的话,同一个数字在设置页和播放页会显示成两种样子(小数点、单位取舍都容易分叉)。
 *
 * 注意 `%.1f` 走**设备默认 locale**:法语/西语环境里小数点是逗号,这是对的(那边的写法就是
 * `228,1 Mo`),不要为了"统一成点"去改 —— 与 `speedLabel` 那个坑不是一回事,那边是拿它
 * 做字符串拼接才必须清掉。
 */
object Bytes {
    fun human(bytes: Long): String {
        if (bytes < 1024) return "$bytes B"
        val kb = bytes / 1024.0
        if (kb < 1024) return "%.0f KB".format(kb)
        val mb = kb / 1024.0
        if (mb < 1024) return "%.1f MB".format(mb)
        return "%.2f GB".format(mb / 1024.0)
    }
}
