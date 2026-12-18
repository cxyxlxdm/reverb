#!/bin/bash
#
# 备齐**端侧翻译**所需的两样东西(都不入版本管理):
#
#   入包(引擎,约 0.9 MB,已 strip):
#     app/src/main/jniLibs/arm64-v8a/libreverb_translate.so
#       自写翻译核心(shared/native/translate/translate_engine.cpp + app/src/main/cpp/translate_jni.cpp)。
#       用 NDK 的 clang++ 直接编译,不需要 CMake;推理通过 dlopen 加载包里已有的
#       libonnxruntime.so(sherpa-onnx 带的那一份),所以 NEEDED 里只有 libc/libm/libdl。
#
#   不入包(模型,每方向约 246 MB,共 492 MB):
#     .translate-cache/translate-opus-mt-en-zh/v1/{en-zh-encoder.int8.onnx,en-zh-decoder.int8.onnx,en-zh-tokenizer.json}
#     .translate-cache/translate-opus-mt-zh-en/v1/{zh-en-encoder.int8.onnx,zh-en-decoder.int8.onnx,zh-en-tokenizer.json}
#
# ⚠️ **模型不进包**(与 ASR 同一口径,见 `docs/ON-DEMAND-ASSETS.md`)。它们落在
# `.translate-cache/`,由 `tools/pack-models.sh` 整理成上传目录并核对 sha256。
# 脚本会主动清掉 `app/src/main/assets/translate/` 里的残留 —— 那会被原样打进 APK。
#
# 用法:
#   ./tools/build-translate.sh                 引擎 + 模型(已存在且校验通过则跳过)
#   ./tools/build-translate.sh --engine-only   只编 .so(发布构建只需要这个)
#   ./tools/build-translate.sh --force         强制重来
#
# 为什么不把 .so 提交进仓库:和 sherpa 的 .so 一样,可由脚本一条命令重建,
# 放 git 里每次打包都多 0.9 MB 二进制。**发布前先跑一遍本脚本**,build-release.sh 会检查。
#
# 模型来源与许可:
#   onnx-community/opus-mt-en-zh、onnx-community/opus-mt-zh-en(HuggingFace)
#   文件:onnx/encoder_model_int8.onnx、onnx/decoder_model_merged_int8.onnx、tokenizer.json
#   模型卡声明 cc-by-4.0;上游为 Helsinki-NLP/opus-mt-en-zh、opus-mt-zh-en。
#   下面的字节数与 sha256 与 `data/assets/ModelCatalog.kt` 是**同一组值**,改一处必须同改。
#
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"

SDK="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
if [ -f local.properties ]; then
  LP_SDK=$(sed -n 's/^sdk\.dir=//p' local.properties | head -1)
  [ -n "$LP_SDK" ] && SDK="$LP_SDK"
fi
NDK="${ANDROID_NDK_HOME:-}"
if [ -z "$NDK" ]; then
  NDK=$(ls -d "$SDK"/ndk/* 2>/dev/null | sort -V | tail -1 || true)
fi
PREBUILT=""
if [ -n "$NDK" ] && [ -d "$NDK/toolchains/llvm/prebuilt" ]; then
  PREBUILT=$(ls -d "$NDK"/toolchains/llvm/prebuilt/* 2>/dev/null | head -1 || true)
fi
CXX="$PREBUILT/bin/aarch64-linux-android26-clang++"
[ -x "$CXX" ] || {
  echo "✗ 找不到 NDK 的 clang++(需要 Android NDK,minSdk 26 的 arm64 工具链)"
  echo "  找过:$SDK/ndk/*;可用 ANDROID_NDK_HOME 指定"
  exit 1
}

ENGINE_ONLY=0
FORCE=0
for a in "$@"; do
  case "$a" in
    --engine-only) ENGINE_ONLY=1 ;;
    --force) FORCE=1 ;;
    *) echo "✗ 未知参数:$a"; exit 1 ;;
  esac
done

# ── 1. 引擎(入包)──
JNI_DIR="$ROOT/app/src/main/jniLibs/arm64-v8a"
SO_OUT="$JNI_DIR/libreverb_translate.so"
SHARED="$ROOT/../shared/native/translate"
mkdir -p "$JNI_DIR"
# 模型残留一律清掉(见文件头)
if [ -d "$ROOT/app/src/main/assets/translate" ]; then
  echo "▸ 清掉 assets 里的翻译模型残留(按需下载,不该随包)"
  rm -rf "$ROOT/app/src/main/assets/translate"
fi

if [ $FORCE -eq 1 ] || [ ! -f "$SO_OUT" ] || [ "$SHARED/translate_engine.cpp" -nt "$SO_OUT" ] \
   || [ "$SHARED/translate_engine.h" -nt "$SO_OUT" ] || [ "$ROOT/app/src/main/cpp/translate_jni.cpp" -nt "$SO_OUT" ]; then
  echo "▸ 编译 libreverb_translate.so(NDK:$(basename "$NDK"))"
  "$CXX" -std=c++17 -O2 -fPIC -shared -static-libstdc++ -s \
    -I"$SHARED" -I"$SHARED/onnxruntime" \
    "$SHARED/translate_engine.cpp" "$ROOT/app/src/main/cpp/translate_jni.cpp" \
    -o "$SO_OUT" -ldl
else
  echo "▸ libreverb_translate.so 已是最新,跳过"
fi
echo "✓ $SO_OUT ($(du -h "$SO_OUT" | cut -f1))"

if [ $ENGINE_ONLY -eq 1 ]; then
  exit 0
fi

# ── 2. 模型(不入包,供上传镜像)──
HOST="${TRANSLATE_MODEL_HOST:-https://huggingface.co}"
CACHE="$ROOT/.translate-cache"

fetch() {   # fetch <url> <out> <sha> <说明>
  if [ $FORCE -eq 1 ] || [ ! -f "$2" ]; then
    mkdir -p "$(dirname "$2")"
    echo "▸ 下载$4"
    curl -fL --progress-bar -o "$2.part" "$1"
    mv "$2.part" "$2"
  else
    echo "▸ $4已在,跳过($(du -h "$2" | cut -f1))"
  fi
  local actual
  actual=$(shasum -a 256 "$2" | cut -d' ' -f1)
  if [ "$actual" != "$3" ]; then
    echo "✗ $(basename "$2") 的 sha256 与清单不一致"
    echo "    期望 ${3:0:12}…,实际 ${actual:0:12}…"
    echo "  不要上传 —— 客户端会判校验失败并反复重下。"
    exit 1
  fi
}

# en → zh
EN_ZH="$CACHE/translate-opus-mt-en-zh/v1"
fetch "$HOST/onnx-community/opus-mt-en-zh/resolve/main/onnx/encoder_model_int8.onnx" \
  "$EN_ZH/en-zh-encoder.int8.onnx" "cb02c542d2ab3010766031f3ce04e9041ffb6bd2df15caa7c41f3aead7cfe6dc" " en→zh encoder(约 53 MB)"
fetch "$HOST/onnx-community/opus-mt-en-zh/resolve/main/onnx/decoder_model_merged_int8.onnx" \
  "$EN_ZH/en-zh-decoder.int8.onnx" "c6fe901b5bae6235237f07ac0dfb421bf2a14aaaa02d4024bd1965be5b1d215e" " en→zh decoder(约 193 MB)"
fetch "$HOST/onnx-community/opus-mt-en-zh/resolve/main/tokenizer.json" \
  "$EN_ZH/en-zh-tokenizer.json" "d0c7da27056e8f42adce9e76d8e792e5daa64e15f5acd2e7aabf0121877dd4c1" " en→zh tokenizer"

# zh → en
ZH_EN="$CACHE/translate-opus-mt-zh-en/v1"
fetch "$HOST/onnx-community/opus-mt-zh-en/resolve/main/onnx/encoder_model_int8.onnx" \
  "$ZH_EN/zh-en-encoder.int8.onnx" "86b0dc5a1d5d8062583800654864aae1311fce2172bba80910d02020d3693577" " zh→en encoder(约 53 MB)"
fetch "$HOST/onnx-community/opus-mt-zh-en/resolve/main/onnx/decoder_model_merged_int8.onnx" \
  "$ZH_EN/zh-en-decoder.int8.onnx" "714881fafd326c8cb56bc6e3e542d1d106a5acf90e6abb71e20423ebf1b47875" " zh→en decoder(约 193 MB)"
fetch "$HOST/onnx-community/opus-mt-zh-en/resolve/main/tokenizer.json" \
  "$ZH_EN/zh-en-tokenizer.json" "b306d0301cf280bfd647d7067b5ade2a97b987e6d678df110703c002433643ff" " zh→en tokenizer"

echo
echo "✓ 引擎在包内($SO_OUT);模型在 $CACHE,不进包。"
echo "  上传到镜像用 tools/pack-models.sh;按需下载口径见 docs/ON-DEMAND-ASSETS.md。"
