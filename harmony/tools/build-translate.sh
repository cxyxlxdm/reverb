#!/bin/bash
#
# 备齐**端侧翻译**的模型(不入版本管理、也不进包):
#
#   .translate-cache/translate-opus-mt-en-zh/v1/{en-zh-encoder.int8.onnx,en-zh-decoder.int8.onnx,en-zh-tokenizer.json}
#   .translate-cache/translate-opus-mt-zh-en/v1/{zh-en-encoder.int8.onnx,zh-en-decoder.int8.onnx,zh-en-tokenizer.json}
#
# 用法:
#   ./tools/build-translate.sh          备齐(已存在且校验通过则跳过)
#   ./tools/build-translate.sh --force  强制重来
#
# ⚠️ **1.1.7 起翻译模型按需下载,不进 hap**(见 `docs/ON-DEMAND-ASSETS.md` / `docs/ON-DEVICE-TRANSLATION.md`)。
# 落点是 `.translate-cache/`,不是 `entry/src/main/resources/rawfile/` —— 后者会被原样打进包。
# 脚本会主动清掉 `rawfile/translate/` 的残留。
#
# 推理引擎(`libreverb_translate.so`)不在这里:sherpa har 的 libonnxruntime.so 随包,
# 共享 C++ 核心 + NAPI 胶水由 hvigor 的 CMake 构建(见 `entry/src/main/cpp/CMakeLists.txt`)。
# 模型上传到镜像用 `android/tools/pack-models.sh`(两端共用同一组文件与 sha256)。
#
# 模型来源与许可:onnx-community/opus-mt-en-zh、onnx-community/opus-mt-zh-en(HuggingFace),
# 模型卡声明 cc-by-4.0,上游 Helsinki-NLP/opus-mt-*。
# 同机有 Android 端的 `.translate-cache` 时直接拷贝并校验(同一个文件、同一组 sha256)。
#
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"

HOST="${TRANSLATE_MODEL_HOST:-https://huggingface.co}"
DEST="$ROOT/.translate-cache"
ANDROID_CACHE="$ROOT/../android/.translate-cache"

FORCE=0
[ "${1:-}" = "--force" ] && FORCE=1

sha_of() { shasum -a 256 "$1" | cut -d' ' -f1; }

if [ -d "$ROOT/entry/src/main/resources/rawfile/translate" ]; then
  echo "▸ 清掉 rawfile 里的翻译模型残留(按需下载,不该随包)"
  rm -rf "$ROOT/entry/src/main/resources/rawfile/translate"
fi

# fetch <repo 相对路径> <目标文件> <sha> <说明>
fetch() {
  local rel="$1" out="$2" sha="$3" label="$4"
  local same_dir
  same_dir="$(basename "$(dirname "$out")")"
  local local_src
  local_src=""
  case "$out" in
    */translate-opus-mt-en-zh/*) local_src="$ANDROID_CACHE/translate-opus-mt-en-zh/v1/$(basename "$out")" ;;
    */translate-opus-mt-zh-en/*) local_src="$ANDROID_CACHE/translate-opus-mt-zh-en/v1/$(basename "$out")" ;;
  esac
  if [ $FORCE -eq 0 ] && [ -s "$out" ] && [ "$(sha_of "$out")" = "$sha" ]; then
    echo "▸ $label 已在,校验通过,跳过($(du -h "$out" | cut -f1))"
    return
  fi
  mkdir -p "$(dirname "$out")"
  if [ -s "$local_src" ] && [ "$(sha_of "$local_src")" = "$sha" ]; then
    echo "▸ $label 从 Android 端拷贝($(du -h "$local_src" | cut -f1))"
    cp "$local_src" "$out.part"
  else
    echo "▸ 下载 $label"
    curl -fL --progress-bar -o "$out.part" "$HOST/$rel"
  fi
  local actual
  actual=$(sha_of "$out.part")
  if [ "$actual" != "$sha" ]; then
    echo "✗ $label 的 sha256 与清单不一致"
    echo "    期望 ${sha:0:12}…,实际 ${actual:0:12}…"
    rm -f "$out.part"
    exit 1
  fi
  mv "$out.part" "$out"
  echo "✓ $out"
}

fetch "onnx-community/opus-mt-en-zh/resolve/main/onnx/encoder_model_int8.onnx" \
  "$DEST/translate-opus-mt-en-zh/v1/en-zh-encoder.int8.onnx" \
  "cb02c542d2ab3010766031f3ce04e9041ffb6bd2df15caa7c41f3aead7cfe6dc" "en→zh encoder(约 53 MB)"
fetch "onnx-community/opus-mt-en-zh/resolve/main/onnx/decoder_model_merged_int8.onnx" \
  "$DEST/translate-opus-mt-en-zh/v1/en-zh-decoder.int8.onnx" \
  "c6fe901b5bae6235237f07ac0dfb421bf2a14aaaa02d4024bd1965be5b1d215e" "en→zh decoder(约 193 MB)"
fetch "onnx-community/opus-mt-en-zh/resolve/main/tokenizer.json" \
  "$DEST/translate-opus-mt-en-zh/v1/en-zh-tokenizer.json" \
  "d0c7da27056e8f42adce9e76d8e792e5daa64e15f5acd2e7aabf0121877dd4c1" "en→zh tokenizer"

fetch "onnx-community/opus-mt-zh-en/resolve/main/onnx/encoder_model_int8.onnx" \
  "$DEST/translate-opus-mt-zh-en/v1/zh-en-encoder.int8.onnx" \
  "86b0dc5a1d5d8062583800654864aae1311fce2172bba80910d02020d3693577" "zh→en encoder(约 53 MB)"
fetch "onnx-community/opus-mt-zh-en/resolve/main/onnx/decoder_model_merged_int8.onnx" \
  "$DEST/translate-opus-mt-zh-en/v1/zh-en-decoder.int8.onnx" \
  "714881fafd326c8cb56bc6e3e542d1d106a5acf90e6abb71e20423ebf1b47875" "zh→en decoder(约 193 MB)"
fetch "onnx-community/opus-mt-zh-en/resolve/main/tokenizer.json" \
  "$DEST/translate-opus-mt-zh-en/v1/zh-en-tokenizer.json" \
  "b306d0301cf280bfd647d7067b5ade2a97b987e6d678df110703c002433643ff" "zh→en tokenizer"

echo
echo "✓ 翻译模型在 $DEST,**不进 hap**。"
echo "  上传到镜像用 ../android/tools/pack-models.sh(两端共用那一份)。"
