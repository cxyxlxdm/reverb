package com.yuyin.reverb.data.assets

/**
 * **按需下载资源**的清单。1.1.2 起语音识别模型不再随包,改为用到才下
 * (设计口径见 `docs/ON-DEMAND-ASSETS.md`)；1.1.7 起 Android / 鸿蒙的
 * 端侧翻译模型也挂同一份清单（`docs/ON-DEVICE-TRANSLATION.md`）。
 *
 * 为什么清单写在代码里、不引入远端 manifest:manifest 能让"不更新 App 就换模型",
 * 但也让**远端可以替换模型内容**。这个文件是要喂给 native 的二进制,`sha256` 必须钉在
 * 客户端。钉住之后 manifest 只剩"换 URL"这点收益,不值得多一层解析与失败态。
 * 代价是换模型要发版 —— 与今天"模型随包"完全一样,没有变差。
 *
 * 与 `tools/build-asr.sh` / `tools/build-translate.sh` 里的 `*_SHA` 是**同一组值**,
 * 改一处必须同改。`tools/pack-models.sh` 会打印实际 sha256 供核对。
 */
object ModelCatalog {

    /** 单个文件。`bytes` 与 `sha256` 都是**上传到镜像的那一份**的实测值。 */
    data class AssetFile(val name: String, val bytes: Long, val sha256: String)

    /**
     * 一个模型 = 若干文件 + 一串候选源。
     *
     * @param dirName 落点目录名,在 `<filesDir>/` 下。ASR 必须叫 `sensevoice`
     *   (与 1.1.1 从 assets 拷贝的目标路径一致,否则老用户升级后会重下 228 MB);
     *   翻译模型按方向分目录(`translate-en-zh` / `translate-zh-en`),互不干扰。
     * @param sources URL 模板,`{file}` 会被替换成文件名;按序尝试。
     */
    data class Model(
        val id: String,
        val version: Int,
        val dirName: String,
        val files: List<AssetFile>,
        val sources: List<String>
    ) {
        val totalBytes: Long get() = files.sumOf { it.bytes }
        // 原地重命名 .part，预留 32 MiB 给文件系统及临时数据。仅作建议，不拦截下载。
        val recommendedSpaceBytes: Long get() = totalBytes + 32L * 1024 * 1024
        fun url(source: String, file: AssetFile): String = source.replace("{file}", file.name)
        fun file(name: String): AssetFile = files.first { it.name == name }
    }

    private const val MIRROR = "https://cxyxl.cn/reverb/models"
    private const val GITHUB = "https://github.com/cxyxlxdm/reverb/releases/download"

    /**
     * SenseVoiceSmall int8。与 1.0.8~1.1.1 随包分发的是**同一份文件**,许可证不变
     * (FunASR Model Open Source License 1.1)。
     *
     * ⚠️ **上线前必须**把这两个文件传到下面两个地址,否则新装用户点「生成转录」会下不到。
     * 上传用 `tools/pack-models.sh` 生成目录并核对 sha256。
     */
    val asr = Model(
        id = "asr-sensevoice-int8",
        version = 1,
        dirName = "sensevoice",
        files = listOf(
            AssetFile(
                name = "model.int8.onnx",
                bytes = 239_233_841L,
                sha256 = "c71f0ce00bec95b07744e116345e33d8cbbe08cef896382cf907bf4b51a2cd51"
            ),
            AssetFile(
                name = "tokens.txt",
                bytes = 315_894L,
                sha256 = "f449eb28dc567533d7fa59be34e2abca8784f771850c78a47fb731a31429a1dc"
            )
        ),
        sources = listOf(
            // 主路:与更新同一台静态镜像
            "$MIRROR/asr-sensevoice-int8/v1/{file}",
            // 兜底:GitHub Releases(models-v1 是**模型专用**的 tag,不放 App 包)
            "$GITHUB/models-v1/{file}"
        )
    )

    /**
     * 端侧翻译（Opus-MT，Marian encoder-decoder，ONNX int8）。
     *
     * 来源：`onnx-community/opus-mt-en-zh` 与 `onnx-community/opus-mt-zh-en`
     * （`onnx/encoder_model_int8.onnx`、`onnx/decoder_model_merged_int8.onnx`、
     * `tokenizer.json`；模型卡声明 **cc-by-4.0**，上游为 Helsinki-NLP/opus-mt-*）。
     * 文件名带方向前缀，是因为 GitHub Release 的资产名是扁平的（不能带目录），
     * 两个方向都有 `encoder.onnx` 会互相覆盖。
     *
     * 体积：每方向约 246 MB（encoder 52.9 MB + decoder 193.3 MB + tokenizer 6.4 MB），
     * 与 ASR 模型同量级；两个方向独立触发，只想翻译不需要下语音模型，反之亦然。
     */
    val translateEnZh = Model(
        id = "translate-opus-mt-en-zh",
        version = 1,
        dirName = "translate-en-zh",
        files = listOf(
            AssetFile(
                name = "en-zh-encoder.int8.onnx",
                bytes = 52_875_078L,
                sha256 = "cb02c542d2ab3010766031f3ce04e9041ffb6bd2df15caa7c41f3aead7cfe6dc"
            ),
            AssetFile(
                name = "en-zh-decoder.int8.onnx",
                bytes = 193_290_224L,
                sha256 = "c6fe901b5bae6235237f07ac0dfb421bf2a14aaaa02d4024bd1965be5b1d215e"
            ),
            AssetFile(
                name = "en-zh-tokenizer.json",
                bytes = 6_380_952L,
                sha256 = "d0c7da27056e8f42adce9e76d8e792e5daa64e15f5acd2e7aabf0121877dd4c1"
            )
        ),
        sources = listOf(
            "$MIRROR/translate-opus-mt-en-zh/v1/{file}",
            "$GITHUB/models-v1/{file}"
        )
    )

    val translateZhEn = Model(
        id = "translate-opus-mt-zh-en",
        version = 1,
        dirName = "translate-zh-en",
        files = listOf(
            AssetFile(
                name = "zh-en-encoder.int8.onnx",
                bytes = 52_875_078L,
                sha256 = "86b0dc5a1d5d8062583800654864aae1311fce2172bba80910d02020d3693577"
            ),
            AssetFile(
                name = "zh-en-decoder.int8.onnx",
                bytes = 193_290_224L,
                sha256 = "714881fafd326c8cb56bc6e3e542d1d106a5acf90e6abb71e20423ebf1b47875"
            ),
            AssetFile(
                name = "zh-en-tokenizer.json",
                bytes = 6_381_339L,
                sha256 = "b306d0301cf280bfd647d7067b5ade2a97b987e6d678df110703c002433643ff"
            )
        ),
        sources = listOf(
            "$MIRROR/translate-opus-mt-zh-en/v1/{file}",
            "$GITHUB/models-v1/{file}"
        )
    )

    val translationModels: List<Model> get() = listOf(translateEnZh, translateZhEn)
}
