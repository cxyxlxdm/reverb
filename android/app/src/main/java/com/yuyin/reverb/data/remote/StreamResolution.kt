package com.yuyin.reverb.data.remote

/**
 * 伪地址（`bilibili://…` / `netease://…`）解析出来的可直接播放直链。
 *
 * 播放层原先只认识视频源这一种「起播前现取直链」的形态，所以结果类型挂在
 * BilibiliSource 下面。音乐也需要同一套「先解析、后提交」流程，不能把签名直链
 * 写进 Episode（会进播放态快照与历史，隔天必失效），于是把结果提成共用类型。
 *
 * headers/mime 由音源自己决定：B 站 CDN 缺 UA/Referer 会 403，网易云不需要额外头。
 */
data class StreamResolution(
    val url: String,
    val durationSec: Long = 0,
    val headers: Map<String, String> = emptyMap(),
    val mime: String? = null
)
