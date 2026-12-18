// 主机端自测 CLI（不进包、不进 App）：用真实模型或玩具模型验证 C++ 引擎。
// 用法：REVERB_ORT_LIB=/path/to/libonnxruntime.dylib ./translate_cli <model_dir> <prefix> <text> [max_tokens]
#include "translate_engine.h"

#include <cstdio>
#include <cstdlib>

int main(int argc, char** argv) {
    if (argc < 4) {
        std::fprintf(stderr, "usage: %s <model_dir> <prefix> <text> [max_tokens]\n", argv[0]);
        return 2;
    }
    const char* dir = argv[1];
    const char* prefix = argv[2];
    const char* text = argv[3];
    int maxTokens = argc > 4 ? std::atoi(argv[4]) : 64;
    char enc[1024], dec[1024], tok[1024];
    std::snprintf(enc, sizeof(enc), "%s/encoder.onnx", dir);
    std::snprintf(dec, sizeof(dec), "%s/decoder.onnx", dir);
    std::snprintf(tok, sizeof(tok), "%s/tokenizer.json", dir);
    ReverbTranslator* t = reverb_translator_open(enc, dec, tok, prefix, 4);
    if (t == nullptr) {
        std::fprintf(stderr, "open failed: %s\n", reverb_translator_last_error());
        return 1;
    }
    char* out = reverb_translator_translate(t, text, maxTokens);
    if (out == nullptr) {
        std::fprintf(stderr, "translate failed: %s\n", reverb_translator_last_error());
        reverb_translator_close(t);
        return 1;
    }
    std::printf("%s\n", out);
    reverb_translator_free(out);
    reverb_translator_close(t);
    return 0;
}
