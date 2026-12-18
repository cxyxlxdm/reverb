// 余音 · 端侧离线翻译的共享 C 接口（Android JNI 与鸿蒙 NAPI 都编译这一份核心）。
//
// 为什么是 C 接口而不是 C++：两端各自要接 JNI / NAPI，跨语言边界只该出现
// 「不透明句柄 + const char*」。C++ 的对象生命周期留在 translate_engine.cpp 里。
//
// 模型来源：Helsinki-NLP/opus-mt-en-zh、opus-mt-zh-en 的 ONNX int8 导出
// （onnx-community 仓库，cc-by-4.0），模型按需下载，见 docs/ON-DEVICE-TRANSLATION.md。
#ifndef REVERB_TRANSLATE_ENGINE_H
#define REVERB_TRANSLATE_ENGINE_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct ReverbTranslator ReverbTranslator;

/**
 * 打开一份翻译模型目录。目录里应有：
 *   encoder.onnx     编码器（input_ids / attention_mask → last_hidden_state）
 *   decoder.onnx     合并解码器（含 past_key_values，greedy 解码）
 *   tokenizer.json   HuggingFace Unigram 分词器（vocab 65001）
 *
 * @param target_prefix 源句开头的语言标记（en→zh 需要 `>>cmn_Hans<<`，zh→en 传空串）。
 * @return 句柄；失败返回 nullptr，错误原因见 reverb_translator_last_error()。
 */
ReverbTranslator* reverb_translator_open(const char* encoder_path,
                                         const char* decoder_path,
                                         const char* tokenizer_path,
                                         const char* target_prefix,
                                         int threads);

void reverb_translator_close(ReverbTranslator* handle);

/**
 * 翻译一句。**阻塞调用**，调用方负责放到后台线程（Android 协程 Dispatchers.Default，
 * 鸿蒙 Worker）。
 *
 * @param max_tokens 目标句最多生成的 token 数（上限内部再夹到 256）。
 * @return 新分配的 UTF-8 字符串，调用方用 reverb_translator_free 释放；
 *         失败返回 nullptr（原因见 last_error）。
 */
char* reverb_translator_translate(ReverbTranslator* handle, const char* text, int max_tokens);

void reverb_translator_free(char* text);

/** 最近一次失败的原因（线程局部，UTF-8）。 */
const char* reverb_translator_last_error(void);

#ifdef __cplusplus
}
#endif

#endif  // REVERB_TRANSLATE_ENGINE_H
