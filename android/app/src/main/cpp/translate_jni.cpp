// Android JNI 胶水：把共享翻译核心暴露成 `TranslateNative` 的四个静态方法。
// 只做字符串/句柄转换，不包含任何业务逻辑（推理在 shared/native/translate/translate_engine.cpp）。
#include <jni.h>
#include <string>
#include <vector>

#include "translate_engine.h"

namespace {

std::string fromJString(JNIEnv* env, jstring s) {
    if (s == nullptr) return {};
    jsize n = env->GetStringLength(s);
    const jchar* chars = env->GetStringChars(s, nullptr);
    if (chars == nullptr) return {};
    std::string out;
    out.reserve(static_cast<size_t>(n) * 3);
    for (jsize i = 0; i < n; ++i) {
        uint32_t cp = chars[i];
        if (cp >= 0xD800 && cp <= 0xDBFF && i + 1 < n) {
            uint32_t lo = chars[i + 1];
            if (lo >= 0xDC00 && lo <= 0xDFFF) {
                cp = 0x10000 + ((cp - 0xD800) << 10) + (lo - 0xDC00);
                ++i;
            }
        }
        if (cp < 0x80) {
            out.push_back(static_cast<char>(cp));
        } else if (cp < 0x800) {
            out.push_back(static_cast<char>(0xC0 | (cp >> 6)));
            out.push_back(static_cast<char>(0x80 | (cp & 0x3F)));
        } else if (cp < 0x10000) {
            out.push_back(static_cast<char>(0xE0 | (cp >> 12)));
            out.push_back(static_cast<char>(0x80 | ((cp >> 6) & 0x3F)));
            out.push_back(static_cast<char>(0x80 | (cp & 0x3F)));
        } else {
            out.push_back(static_cast<char>(0xF0 | (cp >> 18)));
            out.push_back(static_cast<char>(0x80 | ((cp >> 12) & 0x3F)));
            out.push_back(static_cast<char>(0x80 | ((cp >> 6) & 0x3F)));
            out.push_back(static_cast<char>(0x80 | (cp & 0x3F)));
        }
    }
    env->ReleaseStringChars(s, chars);
    return out;
}

jstring toJString(JNIEnv* env, const std::string& s) {
    std::vector<jchar> utf16;
    utf16.reserve(s.size());
    for (size_t i = 0; i < s.size();) {
        unsigned char c = static_cast<unsigned char>(s[i]);
        uint32_t cp = 0;
        size_t n = 1;
        if (c < 0x80) { cp = c; n = 1; }
        else if ((c & 0xE0) == 0xC0 && i + 1 < s.size()) {
            cp = ((c & 0x1F) << 6) | (s[i + 1] & 0x3F); n = 2;
        } else if ((c & 0xF0) == 0xE0 && i + 2 < s.size()) {
            cp = ((c & 0x0F) << 12) | ((s[i + 1] & 0x3F) << 6) | (s[i + 2] & 0x3F); n = 3;
        } else if ((c & 0xF8) == 0xF0 && i + 3 < s.size()) {
            cp = ((c & 0x07) << 18) | ((s[i + 1] & 0x3F) << 12) |
                 ((s[i + 2] & 0x3F) << 6) | (s[i + 3] & 0x3F); n = 4;
        } else {
            cp = 0xFFFD;
        }
        i += n;
        if (cp <= 0xFFFF) {
            utf16.push_back(static_cast<jchar>(cp));
        } else {
            cp -= 0x10000;
            utf16.push_back(static_cast<jchar>(0xD800 + (cp >> 10)));
            utf16.push_back(static_cast<jchar>(0xDC00 + (cp & 0x3FF)));
        }
    }
    return env->NewString(utf16.data(), static_cast<jsize>(utf16.size()));
}

}  // namespace

extern "C" {

JNIEXPORT jlong JNICALL
Java_com_yuyin_reverb_playback_translate_TranslateNative_nativeOpen(
    JNIEnv* env, jclass, jstring encoder, jstring decoder, jstring tokenizer,
    jstring prefix, jint threads) {
    std::string e = fromJString(env, encoder);
    std::string d = fromJString(env, decoder);
    std::string t = fromJString(env, tokenizer);
    std::string p = fromJString(env, prefix);
    ReverbTranslator* h = reverb_translator_open(e.c_str(), d.c_str(), t.c_str(), p.c_str(), threads);
    return reinterpret_cast<jlong>(h);
}

JNIEXPORT jstring JNICALL
Java_com_yuyin_reverb_playback_translate_TranslateNative_nativeTranslate(
    JNIEnv* env, jclass, jlong handle, jstring text, jint maxTokens) {
    std::string in = fromJString(env, text);
    char* out = reverb_translator_translate(
        reinterpret_cast<ReverbTranslator*>(handle), in.c_str(), maxTokens);
    if (out == nullptr) return nullptr;
    std::string result(out);
    reverb_translator_free(out);
    return toJString(env, result);
}

JNIEXPORT void JNICALL
Java_com_yuyin_reverb_playback_translate_TranslateNative_nativeClose(
    JNIEnv*, jclass, jlong handle) {
    reverb_translator_close(reinterpret_cast<ReverbTranslator*>(handle));
}

JNIEXPORT jstring JNICALL
Java_com_yuyin_reverb_playback_translate_TranslateNative_nativeLastError(
    JNIEnv* env, jclass) {
    return toJString(env, reverb_translator_last_error());
}

}  // extern "C"
