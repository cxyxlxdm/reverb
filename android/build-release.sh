#!/bin/bash
# 唯一正式版：构建并验证本地 Play AAB，不覆盖已有自分发 APK 或映射。
set -euo pipefail
cd "$(dirname "$0")"
umask 077
if [[ $# -gt 1 || ( $# -eq 1 && "$1" != "--bundle" ) ]]; then
  echo "用法: ./build-release.sh [--bundle]（默认构建 AAB）" >&2
  exit 2
fi
upload="${REVERB_PLAY_UPLOAD_DIR:-$HOME/.config/reverb/play-upload}"
tool="${BUNDLETOOL_JAR:-$HOME/Library/Caches/Reverb/bundletool-all-1.18.3.jar}"
[[ "$upload" = /* && -s "$upload/upload.p12" && -s "$upload/password" ]] ||
  { echo "缺少 Play 独立上传密钥或目录不是绝对路径，见 docs/GOOGLE-PLAY.md" >&2; exit 1; }
test -s "$tool" || { echo "请设置 BUNDLETOOL_JAR，见 docs/GOOGLE-PLAY.md" >&2; exit 1; }
export REVERB_PLAY_UPLOAD_DIR="$upload"
if [ -n "${JAVA_HOME:-}" ]; then export PATH="$JAVA_HOME/bin:$PATH"; fi
# 离线语音识别的产物**不入版本管理**。1.1.2 起分两类:
#  - **代码**(jar + 两份 .so,约 26 MB):必须进包,由 tools/build-asr.sh 备好;
#  - **模型**(228 MB + 词表):**不许进包**,按需下载(见 docs/ON-DEMAND-ASSETS.md)。
# 两类都缺一样东西就出问题,而且都是"打出来装上才发现"的那种,所以在这里挡住。
# 只有引擎真的启用时才检查 —— HAS_ENGINE 是合规降级的备用闸,置成 false 时
# 任何机器都该能直接构建,不该被这些本地产物挡住。
ASR_ON=$(grep -c 'HAS_ENGINE = true' app/src/main/java/com/yuyin/reverb/playback/asr/AsrFactory.kt || true)
if [ "$ASR_ON" != "0" ]; then
  MISSING=0
  [ -f app/libs/sherpa-onnx.jar ] || MISSING=1
  [ -f app/src/main/jniLibs/arm64-v8a/libonnxruntime.so ] || MISSING=1
  [ -f app/src/main/jniLibs/arm64-v8a/libsherpa-onnx-jni.so ] || MISSING=1
  if [ "$MISSING" = "1" ]; then
    echo "✗ 缺少离线识别的产物,先跑一次:"
    echo "    ./tools/build-asr.sh"
    echo "  (会下载 sherpa-onnx 的 AAR 与约 228 MB 的 SenseVoice 模型;只需跑一次)"
    exit 1
  fi
  # 模型留在 assets 里就会被原样打进包(noCompress onnx),包体一点没变小 ——
  # 这正是 1.1.2 要解决的问题本身,所以它是**硬错误**,不是提醒。
  if [ -e app/src/main/assets/sensevoice ]; then
    echo "✗ app/src/main/assets/sensevoice 还在 —— 1.1.2 起模型按需下载,不该随包。"
    echo "    ./tools/build-asr.sh   # 会清掉这一份,并把模型放到 .asr-cache/models/"
    exit 1
  fi
fi

# 端侧翻译(1.1.7):引擎 .so **必须进包**,模型**不许进包**(与 ASR 同一判据方向)。
# 翻译不挂在 HAS_ENGINE 闸下(发布方给的官方稿没有 ASR 也能译),所以这里无条件检查。
if [ ! -f app/src/main/jniLibs/arm64-v8a/libreverb_translate.so ]; then
  echo "✗ 缺少端侧翻译引擎 app/src/main/jniLibs/arm64-v8a/libreverb_translate.so"
  echo "    先跑一次:./tools/build-translate.sh --engine-only"
  exit 1
fi
if [ -e app/src/main/assets/translate ]; then
  echo "✗ app/src/main/assets/translate 还在 —— 翻译模型按需下载,不该随包。"
  exit 1
fi

./gradlew :app:bundleRelease -q
aab=app/build/outputs/bundle/release/app-release.aab
mapping=app/build/outputs/mapping/release/mapping.txt
test -s "$aab" && test -s "$mapping" || exit 1
mkdir -p dist/play
stage=$(mktemp -d dist/play/.audit-XXXXXXXX)
trap 'rm -rf "$stage"' EXIT
# 用本机上传证书校验签名，拒收未签名包和其他渠道签名。
jarsigner -verify -strict -keystore "$upload/upload.p12" -storepass:file "$upload/password" \
  "$aab" upload >"$stage/signature.log" 2>&1 || { cat "$stage/signature.log" >&2; exit 1; }
java -jar "$tool" validate --bundle="$aab" >"$stage/validation.log"
java -jar "$tool" dump manifest --bundle="$aab" >"$stage/manifest.xml"
java -jar "$tool" dump config --bundle="$aab" >"$stage/config.json"
python3 tools/verify-play.py "$aab" "$mapping" "$stage"
out="dist/play/$(cat "$stage/name")"
if [ -d "$out" ]; then
  cmp "$aab" "$out/reverb-play.aab"
  cmp "$mapping" "$out/mapping.txt"
else
  cp -p "$aab" "$stage/reverb-play.aab"
  cp -p "$mapping" "$stage/mapping.txt"
  mv "$stage" "$out"
fi
echo "本地待审包 $out/reverb-play.aab"
echo "仅供 Play Console 使用。授权确认前不上传，不放入 GitHub Releases 或下载镜像。"
