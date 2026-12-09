package com.yuyin.reverb.data.assets

/**
 * **按需下载资源**的清单。1.1.2 起语音识别模型不再随包,改为用到才下
 * (设计口径见 `docs/ON-DEMAND-ASSETS.md`)。
 *
 * 为什么清单写在代码里、不引入远端 manifest:manifest 能让"不更新 App 就换模型",
 * 但也让**远端可以替换模型内容**。这个文件是要喂给 native 的二进制,`sha256` 必须钉在
 * 客户端。钉住之后 manifest 只剩"换 URL"这点收益,不值得多一层解析与失败态。
 * 代价是换模型要发版 —— 与今天"模型随包"完全一样,没有变差。
 *
 * 与 `tools/build-asr.sh` 里的 `MODEL_SHA` / `TOKENS_SHA` 是**同一组值**,改一处必须同改。
 * `tools/pack-models.sh` 会打印实际 sha256 供核对。
 */
object ModelCatalog {

    /** 单个文件。`bytes` 与 `sha256` 都是**上传到镜像的那一份**的实测值。 */
    data class AssetFile(val name: String, val bytes: Long, val sha256: String)

    /**
     * 一个模型 = 若干文件 + 一串候选源。
     *
     * @param dirName 落点目录名,在 `<filesDir>/` 下。**必须与 1.1.1 从 assets 拷贝的目标
     *   路径一致**(`sensevoice`),否则老用户升级后会重下 228 MB —— 见文档第五节。
     * @param sources URL 模板,`{file}` 会被替换成文件名;按序尝试。
     */
    data class Model(
        val id: String,
        val version: Int,
        val dirName: String,
        val modelFile: AssetFile,
        val tokensFile: AssetFile,
        val sources: List<String>
    ) {
        val files: List<AssetFile> get() = listOf(modelFile, tokensFile)
        val totalBytes: Long get() = modelFile.bytes + tokensFile.bytes
        fun url(source: String, file: AssetFile): String = source.replace("{file}", file.name)
    }

    private const val MIRROR = "https://cxyxl.cn/reverb/models"
    private const val GITHUB = "https://github.com/cxyxlxdm/reverb/releases/download"

    /**
     * SenseVoiceSmall int8。与 1.0.8~1.1.1 随包分发的是**同一份文件**,许可证不变
     * (FunASR Model Open Source License 1.1)。
     *
     * ⚠️ **上线前必须**把这两个文件传到下面两个地址,否则新装用户点「生成转录」会下不到。
     * 上传用 `android/tools/pack-models.sh` 生成目录并核对 sha256。
     */
    val asr = Model(
        id = "asr-sensevoice-int8",
        version = 1,
        dirName = "sensevoice",
        modelFile = AssetFile(
            name = "model.int8.onnx",
            bytes = 239_233_841L,
            sha256 = "c71f0ce00bec95b07744e116345e33d8cbbe08cef896382cf907bf4b51a2cd51"
        ),
        tokensFile = AssetFile(
            name = "tokens.txt",
            bytes = 315_894L,
            sha256 = "f449eb28dc567533d7fa59be34e2abca8784f771850c78a47fb731a31429a1dc"
        ),
        sources = listOf(
            // 主路:与更新同一台静态镜像
            "$MIRROR/asr-sensevoice-int8/v1/{file}",
            // 兜底:GitHub Releases(models-v1 是**模型专用**的 tag,不放 App 包)
            "$GITHUB/models-v1/{file}"
        )
    )
}
