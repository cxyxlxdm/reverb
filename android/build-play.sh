#!/bin/bash
# Google Play 专用。保留官网 APK、mapping 和以前的 Play 构建，不调用 build-release.sh。
set -euo pipefail
cd "$(dirname "$0")"
umask 077
upload="${REVERB_PLAY_UPLOAD_DIR:-$HOME/.config/reverb/play-upload}"
tool="${BUNDLETOOL_JAR:-$HOME/Library/Caches/Reverb/bundletool-all-1.18.3.jar}"
[[ "$upload" = /* && -s "$upload/upload.p12" && -s "$upload/password" ]] ||
  { echo "缺少 Play 独立上传密钥或目录不是绝对路径，见 docs/GOOGLE-PLAY.md" >&2; exit 1; }
test -s "$tool" || { echo "请设置 BUNDLETOOL_JAR，见 docs/GOOGLE-PLAY.md" >&2; exit 1; }
export REVERB_PLAY_UPLOAD_DIR="$upload"
if [ -n "${JAVA_HOME:-}" ]; then export PATH="$JAVA_HOME/bin:$PATH"; fi
./gradlew :app:bundlePlay -q
aab=app/build/outputs/bundle/play/app-play.aab
mapping=app/build/outputs/mapping/play/mapping.txt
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
