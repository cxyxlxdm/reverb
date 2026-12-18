// 鸿蒙 NAPI 胶水:把共享翻译核心(shared/native/translate/translate_engine.cpp)暴露成
// `libreverb_translate.so` 的 open / translate / close / lastError。
// 只做字符串与句柄转换,不包含业务逻辑;推理线程与模型路径由 ArkTS 侧(TranslateWorker)管。
#include <algorithm>
#include <cstdint>
#include <string>

#include <napi/native_api.h>

#include "translate_engine.h"

namespace {

std::string fromNapiString(napi_env env, napi_value v) {
    // 鸿蒙 NAPI 上 `buffer=nullptr` 取长度的写法会让进程 SIGSEGV(真机实测),
    // 这里直接用一块足够大的栈缓冲一次拿到。模型路径最长不过几百字节。
    char buf[4096] = {0};
    size_t len = 0;
    if (napi_get_value_string_utf8(env, v, buf, sizeof(buf), &len) != napi_ok) return {};
    return std::string(buf, std::min(len, sizeof(buf) - 1));
}

napi_value toNapiString(napi_env env, const std::string& s) {
    napi_value out = nullptr;
    napi_create_string_utf8(env, s.c_str(), s.size(), &out);
    return out;
}

/// `open(encoder, decoder, tokenizer, prefix, threads): number` —— 0 表示失败
napi_value Open(napi_env env, napi_callback_info info) {
    size_t argc = 5;
    napi_value argv[5] = {nullptr};
    napi_get_cb_info(env, info, &argc, argv, nullptr, nullptr);
    if (argc < 5) {
        napi_value zero = nullptr;
        napi_create_int64(env, 0, &zero);
        return zero;
    }
    std::string encoder = fromNapiString(env, argv[0]);
    std::string decoder = fromNapiString(env, argv[1]);
    std::string tokenizer = fromNapiString(env, argv[2]);
    std::string prefix = fromNapiString(env, argv[3]);
    int32_t threads = 4;
    napi_get_value_int32(env, argv[4], &threads);
    ReverbTranslator* h = reverb_translator_open(
        encoder.c_str(), decoder.c_str(), tokenizer.c_str(), prefix.c_str(), threads);
    napi_value out = nullptr;
    napi_create_int64(env, reinterpret_cast<int64_t>(h), &out);
    return out;
}

/// `translate(handle, text, maxTokens): string | null`
napi_value Translate(napi_env env, napi_callback_info info) {
    size_t argc = 3;
    napi_value argv[3] = {nullptr};
    napi_get_cb_info(env, info, &argc, argv, nullptr, nullptr);
    int64_t handle = 0;
    int32_t maxTokens = 128;
    if (argc < 2) {
        napi_value nul = nullptr;
        napi_get_null(env, &nul);
        return nul;
    }
    napi_get_value_int64(env, argv[0], &handle);
    std::string text = fromNapiString(env, argv[1]);
    if (argc >= 3) napi_get_value_int32(env, argv[2], &maxTokens);
    char* out = reverb_translator_translate(
        reinterpret_cast<ReverbTranslator*>(handle), text.c_str(), maxTokens);
    if (out == nullptr) {
        napi_value nul = nullptr;
        napi_get_null(env, &nul);
        return nul;
    }
    std::string result(out);
    reverb_translator_free(out);
    return toNapiString(env, result);
}

/// `close(handle): void`
napi_value Close(napi_env env, napi_callback_info info) {
    size_t argc = 1;
    napi_value argv[1] = {nullptr};
    napi_get_cb_info(env, info, &argc, argv, nullptr, nullptr);
    int64_t handle = 0;
    if (argc >= 1) napi_get_value_int64(env, argv[0], &handle);
    reverb_translator_close(reinterpret_cast<ReverbTranslator*>(handle));
    napi_value undefined;
    napi_get_undefined(env, &undefined);
    return undefined;
}

/// `lastError(): string`
napi_value LastError(napi_env env, napi_callback_info info) {
    return toNapiString(env, reverb_translator_last_error());
}

napi_value Init(napi_env env, napi_value exports) {
    napi_property_descriptor desc[] = {
        {"open", nullptr, Open, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"translate", nullptr, Translate, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"close", nullptr, Close, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"lastError", nullptr, LastError, nullptr, nullptr, nullptr, napi_default, nullptr},
    };
    napi_define_properties(env, exports, sizeof(desc) / sizeof(desc[0]), desc);
    return exports;
}

napi_module g_module = {
    .nm_version = 1,
    .nm_flags = 0,
    .nm_filename = nullptr,
    .nm_register_func = Init,
    .nm_modname = "reverb_translate",
    .nm_priv = nullptr,
    .reserved = {nullptr},
};

}  // namespace

extern "C" __attribute__((constructor)) void RegisterReverbTranslateModule() {
    napi_module_register(&g_module);
}
