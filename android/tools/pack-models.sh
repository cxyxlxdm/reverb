#!/bin/bash
#
# 把**按需下载的模型**整理成一个可以直接上传的目录,并打印 sha256 / 字节数。
#
# 用法:
#   ./tools/pack-models.sh
#
# 产出:
#   android/dist/models/asr-sensevoice-int8/v1/model.int8.onnx
#   android/dist/models/asr-sensevoice-int8/v1/tokens.txt
#
# 上传到(两个地址都要,客户端按序尝试,见 `data/assets/ModelCatalog.kt`):
#   1. https://cxyxl.cn/reverb/models/asr-sensevoice-int8/v1/<file>
#   2. https://github.com/cxyxlxdm/reverb/releases/download/models-v1/<file>
#
# ⚠️ **上线前必须做**。没传之前,新装用户点「生成转录」会下不到模型 ——
# 而那不是"转写失败",是"本机识别用不了",两者在用户眼里都是坏了。
#
# 为什么单独一个脚本而不是让 build-asr.sh 顺手拷一份:上传是一次性动作、模型是长期缓存,
# 两件事的生命周期不一样。build-asr.sh 管"把东西备齐",这个管"把要发布的那份摆好"。
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"

SRC="$ROOT/.asr-cache/models"
OUT="$ROOT/dist/models/asr-sensevoice-int8/v1"

# 与 `data/assets/ModelCatalog.kt`、`tools/build-asr.sh` **同一组值**。
# 三处任何一处改了都要同步,否则客户端会一直判"校验失败"并重下 228 MB。
MODEL_BYTES=239233841
MODEL_SHA=c71f0ce00bec95b07744e116345e33d8cbbe08cef896382cf907bf4b51a2cd51
TOKENS_BYTES=315894
TOKENS_SHA=f449eb28dc567533d7fa59be34e2abca8784f771850c78a47fb731a31429a1dc

[ -f "$SRC/model.int8.onnx" ] || { echo "✗ 缺 $SRC/model.int8.onnx,先跑 ./tools/build-asr.sh"; exit 1; }
[ -f "$SRC/tokens.txt" ] || { echo "✗ 缺 $SRC/tokens.txt,先跑 ./tools/build-asr.sh"; exit 1; }

mkdir -p "$OUT"
cp "$SRC/model.int8.onnx" "$OUT/"
cp "$SRC/tokens.txt" "$OUT/"

fail=0
check() {   # check <文件> <期望字节> <期望sha> <名字>
  local size sha
  size=$(stat -f%z "$1")
  sha=$(shasum -a 256 "$1" | cut -d' ' -f1)
  if [ "$size" != "$2" ] || [ "$sha" != "$3" ]; then
    echo "✗ $4 与客户端清单不一致"
    echo "    期望 ${2} B / ${3:0:12}…"
    echo "    实际 ${size} B / ${sha:0:12}…"
    fail=1
  else
    printf '  ✓ %-18s %12s B  %s…\n' "$4" "$size" "${sha:0:12}"
  fi
}
echo "▸ 校验(与 ModelCatalog 逐字对齐)"
check "$OUT/model.int8.onnx" "$MODEL_BYTES" "$MODEL_SHA" "model.int8.onnx"
check "$OUT/tokens.txt" "$TOKENS_BYTES" "$TOKENS_SHA" "tokens.txt"

echo
if [ "$fail" != "0" ]; then
  echo "✗ 校验没过,**不要上传** —— 客户端会判失败并反复重下。"
  exit 1
fi

echo "✓ 待上传目录:$OUT"
echo
echo "  上传后逐个核对(期望 200 且 Content-Length 与上面一致):"
echo "    curl -sI https://cxyxl.cn/reverb/models/asr-sensevoice-int8/v1/model.int8.onnx | head -3"
echo "    curl -sI https://cxyxl.cn/reverb/models/asr-sensevoice-int8/v1/tokens.txt      | head -3"
echo
echo "  再验一次断点续传(期望 206):"
echo "    curl -sI -H 'Range: bytes=1000-' https://cxyxl.cn/reverb/models/asr-sensevoice-int8/v1/tokens.txt | head -2"
