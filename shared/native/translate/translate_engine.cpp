// 余音 · 端侧离线翻译核心（Opus-MT / Marian seq2seq，ONNX Runtime C API）。
//
// 设计取舍：
//  - **不新增第三方 SDK**：ONNX Runtime 已经随 sherpa-onnx 在包里（libonnxruntime.so），
//    这里用 dlopen + OrtGetApiBase 取 C API，不链接、不引入第二份运行时。
//  - **greedy 解码**：手机端逐句翻译，beam search 只会把 40 句的耗时翻几倍；逐句贪心
//    与 Apple 系统翻译的逐句语义一致，够用。
//  - **词表从 tokenizer.json 读**：它是 HuggingFace Unigram 分词器（65001 项，带分数），
//    比解析 SentencePiece 的预编译 charsmap 简单得多，且与模型导出是同一份映射。
//    （Marian 的 vocab 与 spm id 不对齐，所以不能用 spm 顺序当 id，见 docs 的踩坑记录。）
//  - **一次只常驻一个方向**：每个方向 int8 模型约 246 MB，两个方向同时加载在手机上会
//    OOM；调用方（TranslateEngine）切换方向时关掉旧句柄再开新的。
#include "translate_engine.h"

#include <dlfcn.h>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <algorithm>
#include <fstream>
#include <mutex>
#include <string>
#include <unordered_map>
#include <vector>

#include "onnxruntime/onnxruntime_c_api.h"


namespace {

thread_local std::string g_last_error;

void setError(const std::string& msg) {
    g_last_error = msg;
}

// ── ONNX Runtime 动态加载 ──────────────────────────────────────────────

#ifdef REVERB_ORT_IR_DOWNGRADE
// 鸿蒙 har 里是 ORT 1.16.3,只认到 IR 9;我们发布的模型是 IR 10 / opset 14。
// 算子版本它全支持,只差 ModelProto 头里的 ir_version 一个字节。这里把模型读进内存、
// 把字段 1(varint)从 10 改成 9,再用 CreateSessionFromArray 建会话 —— 落盘文件与
// sha256 一个字节都不动,Android / 镜像 / 断点续传全部保持原样。
std::vector<unsigned char> readModelForHarmony(const char* path, std::string& err) {
    std::ifstream f(path, std::ios::binary | std::ios::ate);
    if (!f) {
        err = std::string("打开模型失败: ") + path;
        return {};
    }
    const std::streamoff size = f.tellg();
    if (size <= 1 || size > (1LL << 31)) {
        err = std::string("模型长度异常: ") + path;
        return {};
    }
    std::vector<unsigned char> bytes(static_cast<size_t>(size));
    f.seekg(0, std::ios::beg);
    f.read(reinterpret_cast<char*>(bytes.data()), size);
    if (!f) {
        err = std::string("读取模型失败: ") + path;
        return {};
    }
    // ModelProto.ir_version 是 field 1,编码固定是 0x08 + 一字节 varint(9/10)。
    if (bytes[0] == 0x08 && bytes[1] == 10) bytes[1] = 9;
    return bytes;
}
#endif

const OrtApi* loadOrtApi() {
#ifdef REVERB_ORT_DIRECT
    // 鸿蒙不能 dlopen(实测 SIGSEGV):原生库直接链接 sherpa har 带的 libonnxruntime.so,
    // 这里只取同一份进程的 C API 入口。
    const OrtApiBase* base = OrtGetApiBase();
    if (base == nullptr) {
        setError("OrtGetApiBase 返回空");
        return nullptr;
    }
    // har 里的运行时版本不随 App 版本走(1.1.7 实测是 1.16.3),从高到低问一次,
    // 命中哪个用哪个。新版 OrtApi 只是往结构体尾部追加函数,旧头文件访问前段是安全的。
    for (int v = 40; v >= 1; --v) {
        if (const OrtApi* api = base->GetApi(v)) return api;
    }
    setError("运行时没有可用的 OrtApi");
    return nullptr;
#else
    using GetBaseFn = const OrtApiBase* (ORT_API_CALL*)();
    auto tryFrom = [](void* handle) -> const OrtApi* {
        if (handle == nullptr) return nullptr;
        auto fn = reinterpret_cast<GetBaseFn>(dlsym(handle, "OrtGetApiBase"));
        if (fn == nullptr) return nullptr;
        const OrtApiBase* base = fn();
        if (base == nullptr) return nullptr;
        return base->GetApi(ORT_API_VERSION);
    };
    // 1) 按名字开（两端包里都有 libonnxruntime.so）。
    //    ⚠️ 鸿蒙上 `dlopen(nullptr)` 会让进程 SIGSEGV（真机实测），所以把按名字
    //    加载放到最前；命中后不再走 self 那条路。
    void* lib = dlopen("libonnxruntime.so", RTLD_NOW | RTLD_LOCAL);
    if (const OrtApi* api = tryFrom(lib)) return api;
    // 2) 按名字取不到时，再看进程自身符号（Android 上 sherpa JNI 已加载过的情况）
#ifdef __ANDROID__
    void* self = dlopen(nullptr, RTLD_LAZY);
    if (const OrtApi* api = tryFrom(self)) return api;
#endif
    // 3) 主机自测：允许用环境变量指定 dylib / so 路径
    if (const char* env = std::getenv("REVERB_ORT_LIB")) {
        void* custom = dlopen(env, RTLD_NOW | RTLD_LOCAL);
        if (const OrtApi* api = tryFrom(custom)) return api;
    }
    setError(std::string("加载 libonnxruntime.so 失败: ") + (dlerror() ? dlerror() : "unknown"));
    return nullptr;
#endif
}

bool checkStatus(const OrtApi* api, OrtStatus* status, const char* what) {
    if (status == nullptr) return true;
    const char* msg = api->GetErrorMessage(status);
    setError(std::string(what) + ": " + (msg == nullptr ? "unknown" : msg));
    api->ReleaseStatus(status);
    return false;
}

// ── JSON 字符串 / 数字的小工具（只服务 tokenizer.json 的 vocab 数组） ─────

bool parseJsonString(const char*& p, const char* end, std::string& out) {
    if (p >= end || *p != '"') return false;
    ++p;
    out.clear();
    while (p < end) {
        unsigned char c = static_cast<unsigned char>(*p++);
        if (c == '"') return true;
        if (c != '\\') {
            out.push_back(static_cast<char>(c));
            continue;
        }
        if (p >= end) return false;
        char e = *p++;
        switch (e) {
            case '"': out.push_back('"'); break;
            case '\\': out.push_back('\\'); break;
            case '/': out.push_back('/'); break;
            case 'b': out.push_back('\b'); break;
            case 'f': out.push_back('\f'); break;
            case 'n': out.push_back('\n'); break;
            case 'r': out.push_back('\r'); break;
            case 't': out.push_back('\t'); break;
            case 'u': {
                if (end - p < 4) return false;
                unsigned cp = 0;
                for (int i = 0; i < 4; ++i) {
                    char h = *p++;
                    cp <<= 4;
                    if (h >= '0' && h <= '9') cp |= static_cast<unsigned>(h - '0');
                    else if (h >= 'a' && h <= 'f') cp |= static_cast<unsigned>(h - 'a' + 10);
                    else if (h >= 'A' && h <= 'F') cp |= static_cast<unsigned>(h - 'A' + 10);
                    else return false;
                }
                if (cp < 0x80) {
                    out.push_back(static_cast<char>(cp));
                } else if (cp < 0x800) {
                    out.push_back(static_cast<char>(0xC0 | (cp >> 6)));
                    out.push_back(static_cast<char>(0x80 | (cp & 0x3F)));
                } else {
                    out.push_back(static_cast<char>(0xE0 | (cp >> 12)));
                    out.push_back(static_cast<char>(0x80 | ((cp >> 6) & 0x3F)));
                    out.push_back(static_cast<char>(0x80 | (cp & 0x3F)));
                }
                break;
            }
            default: return false;
        }
    }
    return false;
}

// ── Unigram 分词器 ────────────────────────────────────────────────────

struct Tokenizer {
    std::vector<std::string> id_to_piece;
    std::vector<float> id_to_score;
    std::unordered_map<std::string, int> piece_to_id;
    float min_score = -100.0f;
    int unk_id = 1;
    int eos_id = 0;
    int pad_id = 65000;

    bool load(const char* path) {
        std::ifstream in(path, std::ios::binary);
        if (!in) {
            setError(std::string("打不开分词器: ") + path);
            return false;
        }
        std::string text((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
        // tokenizer.json 里 "vocab" 只在 model 对象下出现；直接定位它的数组。
        const char* base = text.data();
        const char* end = base + text.size();
        const char* p = std::strstr(base, "\"vocab\"");
        if (p == nullptr) {
            setError("tokenizer.json 里找不到 vocab");
            return false;
        }
        p = std::strchr(p, '[');
        if (p == nullptr) {
            setError("tokenizer.json 的 vocab 不是数组");
            return false;
        }
        ++p;
        while (p < end) {
            while (p < end && (*p == ' ' || *p == '\n' || *p == '\r' || *p == '\t' || *p == ',')) ++p;
            if (p >= end || *p == ']') break;
            if (*p != '[') {
                setError("vocab 条目不是 [piece, score]");
                return false;
            }
            ++p;
            while (p < end && (*p == ' ' || *p == '\n' || *p == '\r' || *p == '\t')) ++p;
            std::string piece;
            if (!parseJsonString(p, end, piece)) {
                setError("vocab 条目的 piece 解析失败");
                return false;
            }
            while (p < end && (*p == ' ' || *p == '\n' || *p == '\r' || *p == '\t' || *p == ',')) ++p;
            char* next = nullptr;
            float score = std::strtof(p, &next);
            if (next == p) {
                setError("vocab 条目的 score 解析失败");
                return false;
            }
            p = next;
            while (p < end && *p != ']') ++p;
            if (p < end) ++p;
            int id = static_cast<int>(id_to_piece.size());
            id_to_piece.push_back(piece);
            id_to_score.push_back(score);
            // 同一个 piece 出现多次时保留首次出现（与 HF vocab 的语义一致）
            piece_to_id.emplace(piece, id);
            if (score < min_score && piece.rfind("<", 0) != 0) min_score = score;
        }
        if (id_to_piece.empty()) {
            setError("vocab 是空的");
            return false;
        }
        // 特殊 token 的 id 以词表实际位置为准（本仓库两个模型都是 0/1/65000）
        auto it = piece_to_id.find("<unk>");
        if (it != piece_to_id.end()) unk_id = it->second;
        it = piece_to_id.find("</s>");
        if (it != piece_to_id.end()) eos_id = it->second;
        it = piece_to_id.find("<pad>");
        if (it != piece_to_id.end()) pad_id = it->second;
        return true;
    }

    /// 把一个完整的语言标记（如 `>>cmn_Hans<<`）直接映射成 id；不在词表返回 -1。
    int specialId(const std::string& token) const {
        auto it = piece_to_id.find(token);
        return it == piece_to_id.end() ? -1 : it->second;
    }

    /// 把一段普通文本切成 id（Unigram Viterbi）。按 HF 的 WhitespaceSplit + Metaspace：
    /// 空白折叠成单个 `▁`，开头补一个 `▁`。
    std::vector<int> encode(const std::string& raw) const {
        // 1) 空白归一：首尾去掉、连续空白折成单个空格，再把空格换成 ▁，开头补 ▁
        std::string norm;
        norm.reserve(raw.size() * 2 + 1);
        bool pending_space = false;
        bool started = false;
        auto appendCp = [&](const char* s, size_t n) {
            if (pending_space && started) norm.append("\xE2\x96\x81");  // ▁
            pending_space = false;
            norm.append(s, n);
            started = true;
        };
        for (size_t i = 0; i < raw.size();) {
            unsigned char c = static_cast<unsigned char>(raw[i]);
            size_t n = 1;
            if ((c & 0x80) == 0) n = 1;
            else if ((c & 0xE0) == 0xC0) n = 2;
            else if ((c & 0xF0) == 0xE0) n = 3;
            else if ((c & 0xF8) == 0xF0) n = 4;
            if (i + n > raw.size()) n = 1;
            bool isSpace = (n == 1 && (c == ' ' || c == '\t' || c == '\n' || c == '\r'));
            // 全角空格 U+3000
            if (!isSpace && n == 3 && raw.compare(i, 3, "\xE3\x80\x80") == 0) isSpace = true;
            if (isSpace) {
                pending_space = true;
                i += n;
                continue;
            }
            appendCp(raw.data() + i, n);
            i += n;
        }
        if (!started) return {};
        norm = "\xE2\x96\x81" + norm;  // add_prefix_space

        // 2) 切 codepoint 边界
        std::vector<size_t> off;
        off.push_back(0);
        for (size_t i = 0; i < norm.size();) {
            unsigned char c = static_cast<unsigned char>(norm[i]);
            size_t n = 1;
            if ((c & 0x80) == 0) n = 1;
            else if ((c & 0xE0) == 0xC0) n = 2;
            else if ((c & 0xF0) == 0xE0) n = 3;
            else if ((c & 0xF8) == 0xF0) n = 4;
            i += std::min(n, norm.size() - i);
            off.push_back(i);
        }
        int n = static_cast<int>(off.size()) - 1;
        const float negInf = -1e30f;
        std::vector<float> dp(n + 1, negInf);
        std::vector<int> prev(n + 1, -1);
        std::vector<int> prevId(n + 1, -1);
        dp[0] = 0.0f;
        const float unkScore = min_score - 10.0f;
        const int maxCp = 48;
        for (int i = 0; i < n; ++i) {
            if (dp[i] <= negInf / 2) continue;
            int maxJ = std::min(n, i + maxCp);
            bool matched = false;
            for (int j = i + 1; j <= maxJ; ++j) {
                std::string sub = norm.substr(off[i], off[j] - off[i]);
                auto it = piece_to_id.find(sub);
                if (it == piece_to_id.end()) continue;
                matched = true;
                float cand = dp[i] + id_to_score[it->second];
                if (cand > dp[j]) {
                    dp[j] = cand;
                    prev[j] = i;
                    prevId[j] = it->second;
                }
            }
            // 单字未知兜底。即使有更长匹配，也允许单字 unknown 作为退路（Viterbi 会自己选）
            float cand = dp[i] + unkScore;
            if (cand > dp[i + 1]) {
                dp[i + 1] = cand;
                prev[i + 1] = i;
                prevId[i + 1] = unk_id;
            }
            (void)matched;
        }
        std::vector<int> ids;
        for (int cur = n; cur > 0; cur = prev[cur]) {
            if (prev[cur] < 0) return {};
            ids.push_back(prevId[cur]);
        }
        std::reverse(ids.begin(), ids.end());
        return ids;
    }

    /// token id → 可读文本（跳过特殊 token，▁ 还原成空格）。
    std::string decode(const std::vector<int>& ids) const {
        std::string out;
        for (int id : ids) {
            if (id < 0 || id >= static_cast<int>(id_to_piece.size())) continue;
            if (id == eos_id || id == unk_id || id == pad_id) continue;
            const std::string& piece = id_to_piece[id];
            if (!piece.empty() && piece.front() == '<' && piece.back() == '>' &&
                piece.find('>') == piece.size() - 1) {
                continue;
            }
            for (size_t i = 0; i < piece.size();) {
                if (piece.compare(i, 3, "\xE2\x96\x81") == 0) {
                    out.push_back(' ');
                    i += 3;
                } else {
                    out.push_back(piece[i]);
                    ++i;
                }
            }
        }
        // trim
        size_t a = 0, b = out.size();
        while (a < b && (out[a] == ' ' || out[a] == '\n' || out[a] == '\t' || out[a] == '\r')) ++a;
        while (b > a && (out[b - 1] == ' ' || out[b - 1] == '\n' || out[b - 1] == '\t' || out[b - 1] == '\r')) --b;
        return out.substr(a, b - a);
    }
};

// ── ONNX 会话 ─────────────────────────────────────────────────────────

struct Session {
    const OrtApi* api = nullptr;
    OrtEnv* env = nullptr;
    OrtSession* session = nullptr;
    OrtMemoryInfo* mem = nullptr;
    std::vector<std::string> inputNames;
    std::vector<std::string> outputNames;

    bool open(const OrtApi* a, OrtEnv* e, OrtMemoryInfo* m, const char* path, int threads, const char* tag) {
        api = a;
        env = e;
        mem = m;
        OrtSessionOptions* opts = nullptr;
        if (!checkStatus(api, api->CreateSessionOptions(&opts), "CreateSessionOptions")) return false;
        if (!checkStatus(api, api->SetIntraOpNumThreads(opts, threads), "SetIntraOpNumThreads")) {
            api->ReleaseSessionOptions(opts);
            return false;
        }
        if (!checkStatus(api, api->SetSessionGraphOptimizationLevel(opts, ORT_ENABLE_ALL), "SetSessionGraphOptimizationLevel")) {
            api->ReleaseSessionOptions(opts);
            return false;
        }
#ifdef REVERB_ORT_IR_DOWNGRADE
        std::string readErr;
        std::vector<unsigned char> modelBytes = readModelForHarmony(path, readErr);
        if (modelBytes.empty()) {
            setError(readErr);
            api->ReleaseSessionOptions(opts);
            return false;
        }
        OrtStatus* st = api->CreateSessionFromArray(
            env, modelBytes.data(), modelBytes.size(), opts, &session);
#else
        OrtStatus* st = api->CreateSession(env, path, opts, &session);
#endif
        api->ReleaseSessionOptions(opts);
        if (!checkStatus(api, st, (std::string("CreateSession ") + tag).c_str())) return false;

        OrtAllocator* alloc = nullptr;
        if (!checkStatus(api, api->GetAllocatorWithDefaultOptions(&alloc), "Allocator")) return false;
        size_t n = 0;
        if (!checkStatus(api, api->SessionGetInputCount(session, &n), "SessionGetInputCount")) return false;
        for (size_t i = 0; i < n; ++i) {
            char* name = nullptr;
            if (!checkStatus(api, api->SessionGetInputName(session, i, alloc, &name), "SessionGetInputName")) return false;
            inputNames.emplace_back(name == nullptr ? "" : name);
            if (name != nullptr) { void* ignored = api->AllocatorFree(alloc, name); (void)ignored; }
        }
        n = 0;
        if (!checkStatus(api, api->SessionGetOutputCount(session, &n), "SessionGetOutputCount")) return false;
        for (size_t i = 0; i < n; ++i) {
            char* name = nullptr;
            if (!checkStatus(api, api->SessionGetOutputName(session, i, alloc, &name), "SessionGetOutputName")) return false;
            outputNames.emplace_back(name == nullptr ? "" : name);
            if (name != nullptr) { void* ignored = api->AllocatorFree(alloc, name); (void)ignored; }
        }
        return true;
    }

    int inputIndex(const std::string& name) const {
        for (size_t i = 0; i < inputNames.size(); ++i) if (inputNames[i] == name) return static_cast<int>(i);
        return -1;
    }
    int outputIndex(const std::string& name) const {
        for (size_t i = 0; i < outputNames.size(); ++i) if (outputNames[i] == name) return static_cast<int>(i);
        return -1;
    }

    OrtValue* tensor(void* data, size_t bytes, const int64_t* shape, size_t ndim,
                     ONNXTensorElementDataType type) const {
        OrtValue* v = nullptr;
        OrtStatus* st = api->CreateTensorWithDataAsOrtValue(mem, data, bytes, shape, ndim, type, &v);
        if (!checkStatus(api, st, "CreateTensor")) return nullptr;
        return v;
    }

    void close() {
        if (session != nullptr && api != nullptr) api->ReleaseSession(session);
        session = nullptr;
    }
};

// ── 引擎 ──────────────────────────────────────────────────────────────

struct TranslatorImpl {
    const OrtApi* api = nullptr;
    OrtEnv* env = nullptr;
    OrtMemoryInfo* mem = nullptr;
    Session encoder;
    Session decoder;
    Tokenizer tok;
    std::string targetPrefix;
    std::vector<std::string> pastInputNames;   // 与 decoder.inputNames 同序的对应关系
    std::vector<int> pastInputIndex;
    std::vector<std::string> pastOutputNames;
    std::vector<int> pastOutputIndex;
    std::vector<int> emptyPastIdx;
    int logitsIndex = -1;
    bool ready = false;

    ~TranslatorImpl() {
        encoder.close();
        decoder.close();
        if (mem != nullptr && api != nullptr) api->ReleaseMemoryInfo(mem);
        if (env != nullptr && api != nullptr) api->ReleaseEnv(env);
    }

    bool init(const char* encoderPath, const char* decoderPath, const char* tokenizerPath,
              const char* prefix, int threads) {
        api = loadOrtApi();
        if (api == nullptr) return false;
        if (!checkStatus(api, api->CreateEnv(ORT_LOGGING_LEVEL_WARNING, "reverb-translate", &env), "CreateEnv")) return false;
        if (!checkStatus(api, api->CreateCpuMemoryInfo(OrtArenaAllocator, OrtMemTypeDefault, &mem), "CreateCpuMemoryInfo")) return false;
        if (!tok.load(tokenizerPath)) return false;
        if (!encoder.open(api, env, mem, encoderPath, threads, "encoder")) return false;
        if (!decoder.open(api, env, mem, decoderPath, threads, "decoder")) return false;
        targetPrefix = prefix == nullptr ? "" : prefix;

        logitsIndex = decoder.outputIndex("logits");
        if (logitsIndex < 0) {
            setError("解码器没有 logits 输出");
            return false;
        }
        // 建立 past_key_values.X → present.X 的映射；不依赖层数写死（6 层 × decoder/encoder）
        for (const auto& name : decoder.inputNames) {
            const std::string kPrefix = "past_key_values.";
            if (name.rfind(kPrefix, 0) != 0) continue;
            std::string outName = "present." + name.substr(kPrefix.size());
            int oi = decoder.outputIndex(outName);
            if (oi < 0) {
                // 有的导出把 encoder 的 present 命名为 present.X.encoder.key；名字对不上就跳过
                continue;
            }
            pastInputNames.push_back(name);
            pastOutputIndex.push_back(oi);
        }
        if (pastInputNames.empty()) {
            setError("解码器没有 past_key_values 输入（需要 decoder_model_merged 导出）");
            return false;
        }
        ready = true;
        return true;
    }

    /// 一次编码。返回 encoder hidden states 的 OrtValue（调用方释放）。
    OrtValue* runEncoder(const std::vector<int>& ids) {
        std::vector<int64_t> ids64(ids.begin(), ids.end());
        std::vector<int64_t> mask(ids.size(), 1);
        int64_t shape[2] = {1, static_cast<int64_t>(ids.size())};
        OrtValue* inIds = encoder.tensor(ids64.data(), ids64.size() * sizeof(int64_t),
                                         shape, 2, ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64);
        OrtValue* inMask = encoder.tensor(mask.data(), mask.size() * sizeof(int64_t),
                                          shape, 2, ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64);
        if (inIds == nullptr || inMask == nullptr) return nullptr;
        const char* names[2] = {"input_ids", "attention_mask"};
        const OrtValue* values[2] = {inIds, inMask};
        // 输入顺序按 session 实际声明，避免不同导出的顺序差异
        std::vector<const char*> orderedNames;
        std::vector<const OrtValue*> orderedValues;
        for (const auto& n : encoder.inputNames) {
            if (n == "input_ids") { orderedNames.push_back(n.c_str()); orderedValues.push_back(inIds); }
            else if (n == "attention_mask") { orderedNames.push_back(n.c_str()); orderedValues.push_back(inMask); }
        }
        (void)names; (void)values;
        OrtValue* out = nullptr;
        const char* outName = encoder.outputNames.empty() ? "last_hidden_state" : encoder.outputNames[0].c_str();
        OrtStatus* st = api->Run(encoder.session, nullptr, orderedNames.data(), orderedValues.data(),
                                 orderedNames.size(), &outName, 1, &out);
        api->ReleaseValue(inIds);
        api->ReleaseValue(inMask);
        if (!checkStatus(api, st, "encoder run")) return nullptr;
        return out;
    }

    std::string translate(const std::string& text, int maxTokens) {
        if (!ready) {
            setError("翻译引擎未就绪");
            return {};
        }
        // 1) 分词。语言标记（>>cmn_Hans<<）不走 SentencePiece，直接映射到 id 后接在句首。
        std::vector<int> src;
        std::string body = text;
        if (!targetPrefix.empty()) {
            int sid = tok.specialId(targetPrefix);
            if (sid >= 0) src.push_back(sid);
        }
        auto bodyIds = tok.encode(body);
        src.insert(src.end(), bodyIds.begin(), bodyIds.end());
        if (src.empty()) return {};
        src.push_back(tok.eos_id);
        if (src.size() > 500) src.resize(500);  // 模型最大位置 512，给解码留余量

        // 2) 编码
        OrtValue* encHidden = runEncoder(src);
        if (encHidden == nullptr) return {};

        // 3) 解码准备：encoder_attention_mask（全 1）、use_cache_branch、空 past
        std::vector<int64_t> encMask(src.size(), 1);
        int64_t encShape[2] = {1, static_cast<int64_t>(src.size())};
        OrtValue* encMaskVal = decoder.tensor(encMask.data(), encMask.size() * sizeof(int64_t),
                                              encShape, 2, ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64);
        if (encMaskVal == nullptr) { api->ReleaseValue(encHidden); return {}; }

        // 空 past 张量：[1, 8, 0, 64]（Opus-MT：8 头、每头 64 维、6 层）
        const int64_t emptyShape[4] = {1, 8, 0, 64};
        float dummy = 0.0f;
        std::vector<OrtValue*> emptyPast;
        for (size_t i = 0; i < pastInputNames.size(); ++i) {
            OrtValue* v = decoder.tensor(&dummy, 0, emptyShape, 4, ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT);
            if (v == nullptr) {
                for (auto* p : emptyPast) api->ReleaseValue(p);
                api->ReleaseValue(encMaskVal);
                api->ReleaseValue(encHidden);
                return {};
            }
            emptyPast.push_back(v);
        }

        // 初始 decoder 输入：<pad>（65000），与 generation_config 的 decoder_start_token_id 一致
        std::vector<int64_t> curIds = {tok.pad_id};
        std::vector<int> generated;
        std::vector<OrtValue*> firstOutputs;   // step 0 的 present：encoder past 全程沿用这一份
        std::vector<OrtValue*> prevOutputs;    // 最新一步的 present：decoder past 用
        bool prevOwned = false;
        const int limit = std::max(8, std::min(maxTokens, 256));
        bool ok = true;
        int repeatCount = 0;
        int lastToken = -1;

        for (int step = 0; step < limit; ++step) {
            int64_t idsShape[2] = {1, static_cast<int64_t>(curIds.size())};
            OrtValue* idsVal = decoder.tensor(curIds.data(), curIds.size() * sizeof(int64_t),
                                              idsShape, 2, ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64);
            bool useCache = step > 0;
            int64_t cacheShape[1] = {1};
            OrtValue* cacheVal = decoder.tensor(&useCache, sizeof(bool), cacheShape, 1,
                                                ONNX_TENSOR_ELEMENT_DATA_TYPE_BOOL);
            if (idsVal == nullptr || cacheVal == nullptr) {
                if (idsVal) api->ReleaseValue(idsVal);
                if (cacheVal) api->ReleaseValue(cacheVal);
                ok = false;
                break;
            }
            // 按 decoder.inputNames 顺序拼输入
            std::vector<const char*> inNames;
            std::vector<const OrtValue*> inValues;
            std::vector<OrtValue*> ownedPast;
            for (const auto& name : decoder.inputNames) {
                inNames.push_back(name.c_str());
                if (name == "input_ids") {
                    inValues.push_back(idsVal);
                } else if (name == "encoder_attention_mask") {
                    inValues.push_back(encMaskVal);
                } else if (name == "encoder_hidden_states") {
                    inValues.push_back(encHidden);
                } else if (name == "use_cache_branch") {
                    inValues.push_back(cacheVal);
                } else {
                    // past_key_values.X
                    int k = -1;
                    for (size_t j = 0; j < pastInputNames.size(); ++j) {
                        if (pastInputNames[j] == name) { k = static_cast<int>(j); break; }
                    }
                    if (k < 0) {
                        setError("解码器有未知输入: " + name);
                        ok = false;
                        break;
                    }
                    if (step == 0) {
                        inValues.push_back(emptyPast[k]);
                    } else if (name.find(".encoder.") != std::string::npos) {
                        // merged 解码器在 use_cache=true 分支里不沿用 encoder past，
                        // 只认 step 0 算出来的那一份（step 1 的 present.encoder 是空壳 [0,8,1,64]）
                        inValues.push_back(firstOutputs[pastOutputIndex[k]]);
                    } else {
                        inValues.push_back(prevOutputs[pastOutputIndex[k]]);
                    }
                }
            }
            if (!ok) {
                api->ReleaseValue(idsVal);
                api->ReleaseValue(cacheVal);
                break;
            }
            std::vector<OrtValue*> outputs(decoder.outputNames.size(), nullptr);
            std::vector<const char*> outNames;
            for (const auto& n : decoder.outputNames) outNames.push_back(n.c_str());
            OrtStatus* st = api->Run(decoder.session, nullptr, inNames.data(), inValues.data(),
                                     inNames.size(), outNames.data(), outNames.size(), outputs.data());
            api->ReleaseValue(idsVal);
            api->ReleaseValue(cacheVal);
            // 上一轮的 present 作为这一轮输入已经用完，可以释放（step 0 那份由 firstOutputs 持有）
            if (prevOwned) {
                for (auto* v : prevOutputs) api->ReleaseValue(v);
            }
            prevOutputs.clear();
            if (!checkStatus(api, st, "decoder run")) {
                for (auto* v : outputs) if (v != nullptr) api->ReleaseValue(v);
                prevOutputs.clear();
                prevOwned = false;
                ok = false;
                break;
            }
            if (step == 0) firstOutputs = outputs;
            prevOutputs = outputs;
            prevOwned = step > 0;

            // 取 logits 最后一个位置做 argmax
            OrtValue* logits = outputs[logitsIndex];
            OrtTensorTypeAndShapeInfo* info = nullptr;
            if (!checkStatus(api, api->GetTensorTypeAndShape(logits, &info), "logits shape")) {
                ok = false;
                break;
            }
            size_t ndim = 0;
            bool shapeOk = checkStatus(api, api->GetDimensionsCount(info, &ndim), "GetDimensionsCount");
            std::vector<int64_t> dims(shapeOk ? ndim : 0);
            if (shapeOk) shapeOk = checkStatus(api, api->GetDimensions(info, dims.data(), ndim), "GetDimensions");
            api->ReleaseTensorTypeAndShapeInfo(info);
            if (!shapeOk) {
                ok = false;
                break;
            }
            if (dims.size() != 3) {
                setError("logits 形状不是 [1, seq, vocab]");
                ok = false;
                break;
            }
            int64_t seq = dims[1];
            int64_t vocab = dims[2];
            float* data = nullptr;
            if (!checkStatus(api, api->GetTensorMutableData(logits, reinterpret_cast<void**>(&data)), "logits data")) {
                ok = false;
                break;
            }
            const float* last = data + (seq - 1) * vocab;
            int best = 0;
            float bestScore = -1e30f;
            for (int64_t v = 0; v < vocab; ++v) {
                if (v == tok.pad_id) continue;
                if (last[v] > bestScore) {
                    bestScore = last[v];
                    best = static_cast<int>(v);
                }
            }
            if (best == tok.eos_id) break;
            if (best == lastToken) {
                if (++repeatCount >= 8) break;
            } else {
                repeatCount = 0;
                lastToken = best;
            }
            generated.push_back(best);
            curIds.assign(1, best);
        }

        if (prevOwned) for (auto* v : prevOutputs) api->ReleaseValue(v);
        for (auto* v : firstOutputs) api->ReleaseValue(v);
        for (auto* v : emptyPast) api->ReleaseValue(v);
        api->ReleaseValue(encMaskVal);
        api->ReleaseValue(encHidden);
        if (!ok) return {};
        return tok.decode(generated);
    }
};

}  // namespace

extern "C" {

ReverbTranslator* reverb_translator_open(const char* encoder_path,
                                         const char* decoder_path,
                                         const char* tokenizer_path,
                                         const char* target_prefix,
                                         int threads) {
    if (encoder_path == nullptr || decoder_path == nullptr || tokenizer_path == nullptr) {
        setError("模型路径为空");
        return nullptr;
    }
    auto* t = new TranslatorImpl();
    if (!t->init(encoder_path, decoder_path, tokenizer_path,
                 target_prefix == nullptr ? "" : target_prefix, threads > 0 ? threads : 4)) {
        delete t;
        return nullptr;
    }
    return reinterpret_cast<ReverbTranslator*>(t);
}

void reverb_translator_close(ReverbTranslator* handle) {
    delete reinterpret_cast<TranslatorImpl*>(handle);
}

char* reverb_translator_translate(ReverbTranslator* handle, const char* text, int max_tokens) {
    if (handle == nullptr || text == nullptr) {
        setError("句柄或文本为空");
        return nullptr;
    }
    std::string out;
    try {
        out = reinterpret_cast<TranslatorImpl*>(handle)->translate(text, max_tokens);
    } catch (const std::exception& e) {
        setError(std::string("翻译异常: ") + e.what());
        return nullptr;
    }
    if (out.empty()) {
        if (g_last_error.empty()) setError("翻译结果为空");
        return nullptr;
    }
    char* copy = static_cast<char*>(std::malloc(out.size() + 1));
    if (copy == nullptr) {
        setError("内存不足");
        return nullptr;
    }
    std::memcpy(copy, out.c_str(), out.size() + 1);
    return copy;
}

void reverb_translator_free(char* text) {
    std::free(text);
}

const char* reverb_translator_last_error(void) {
    return g_last_error.c_str();
}

}  // extern "C"
