package com.yuyin.reverb.playback.asr

import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.model.TranscribedSegment

/**
 * 本机离线语音识别。实现是 `SenseVoiceEngine`,工厂是 `AsrFactory`。
 *
 * 这两样原先分开放(接口在 `main`、实现按 flavor 各一份),理由是要保证商店那个渠道的包里
 * **连实现类、`.so` 与模型都不存在** —— R8 能折叠常量删掉 Kotlin 代码,但删不掉 `.so` 与 assets,
 * native 库和模型是构建系统按 source set 打进包的,所以「包里真的没有」只能靠 source set 隔离,
 * 而不是运行时开关(那条教训见 H46 / H54,验收方式一直是解包 grep)。
 * 2026-10-18 两个 flavor 合并成一份包之后这层隔离没有了,接口与实现在同一棵编译树里;
 * 「降级时包里真的没有」的手段退回 `BuildConfig` 常量 + 把产物移出 `src/main`(见 H205)。
 */
interface AsrEngine {

    /// 识别过程的阶段。界面文案由 `TranscriptStore` 映射,引擎不关心 UI。
    ///
    /// 1.1.2 从 `enum` 改成 `sealed interface`:模型不再随包,首次使用要**下载 228 MB**,
    /// 而"正在下 37%"与"正在加载模型"是两件不同的事 —— 前者用户能判断还要等多久,
    /// 后者只是一个不动的圈。枚举带不了 `(done, total)`。
    sealed interface Stage {
        /** 流式单集:识别前要先把音频下载到临时文件 */
        data object DownloadingAudio : Stage
        /**
         * 首次使用:正在下载语音模型(1.1.2 起模型按需下载,见 `docs/ON-DEMAND-ASSETS.md`)。
         *
         * 单独一阶段而不是折进 [LoadingModel]:这一步是**几百 MB、几分钟**,
         * 用户需要看到进度与总量才知道"是不是卡住了"。`total` 来自客户端清单
         * (`ModelCatalog`),不是服务端 `Content-Length` —— 后者在续传时给的是剩余量。
         */
        data class DownloadingModel(val done: Long, val total: Long) : Stage
        /** 把模型读进内存(以及老用户升级后补一次 sha256 校验) */
        data object LoadingModel : Stage
        data object Running : Stage
        /**
         * 识别前那一步「把整集音频下到临时文件」被**蜂窝/计费网络闸门**拦下了(没下,也不会下)。
         *
         * 为什么要单独一个阶段而不是笼统的失败(REVIEW-2026-10-25 中-3):
         *  - 这一路的流量是**几十 MB**,和"下载/缓存"同一量级,却不接同一道闸门,
         *    用户关了「仅在 Wi-Fi 下载」后只有这里还在偷跑,这既是流量问题也是**说好的规则没守住**;
         *  - 报成"转写失败"的话,用户唯一能做的是再点一次重试 —— 而它还会被同样拦下,
         *    看起来就像这个功能坏了。
         * 引擎这里只报"因为网络被拦"这个事实,具体那句话怎么说归 UI(见 `TranscriptStore.State.NeedUnmetered`)。
         *
         * 1.1.2 起它同时覆盖**模型下载**被拦的情形:两者是同一道闸门、同一句文案。
         */
        data object NeedUnmetered : Stage
    }

    /**
     * 这个引擎能不能识别某种语言(按 `localeId` 判断,如 `zh-CN` / `fr-FR`)。
     *
     * 为什么要显式问一句,而不是"跑了失败再说":SenseVoice **只认 zh/en/ja/ko/yue**。
     * 法语、西语界面下如果照旧摆一个「生成逐字稿」按钮,点下去只会得到"转写失败";
     * 界面需要的是**在点之前**就说清"本机识别不支持这种语言,只能看发布方的官方稿"。
     */
    fun supports(localeId: String): Boolean

    /**
     * 转写一集。**挂起直到做完或被取消**;取消由协程取消传播,实现方要检查 `isActive`。
     *
     * @param localPath 已下载单集的本地路径;为空则实现方自己下载到临时文件
     * @param localeId  `zh-CN` / `en-US` …;空串表示让引擎自动判断语言
     * @param wordTimestamps 是否把**词级时间**存进结果(逐字高亮要用)。关掉只影响存不存,
     *   不影响切行 —— 引擎本来就能拿到 token 时刻
     * @param onSegment 逐句吐出,**按时间顺序**
     * @return true = 正常做完
     */
    suspend fun transcribe(
        episode: Episode,
        localPath: String?,
        localeId: String,
        wordTimestamps: Boolean,
        onStage: (Stage) -> Unit,
        onVolatile: (String) -> Unit,
        onSegment: (TranscribedSegment) -> Unit
    ): Boolean

    /**
     * 识别一小段 16 kHz 单声道 PCM(浮点 `[-1, 1]`),给**语音搜索**用。
     *
     * 与 [transcribe] 共用同一份模型与语言判定,但不走文件、不切块:输入本来就是
     * 几秒钟的一句话。返回整段文本,空串或失败返回 null。
     */
    suspend fun transcribeSamples(samples: FloatArray, localeId: String): String?

    fun close()
}
