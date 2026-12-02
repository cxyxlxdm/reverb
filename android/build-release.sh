#!/bin/bash
#
# 打发布包。产物统一命名并放到 android/dist/(与鸿蒙端 harmony/build-release.sh 一致):
#   reverb.apk           已签名 —— 发布传这个
#   reverb-unsigned.apk  未签名 —— 缺 keystore.properties 时才会出现,不能发布
#   reverb-mapping.txt   R8 混淆映射 —— **务必留档并上传**,否则崩溃栈无法还原
#
# 用法:
#   ./build-release.sh            → dist/reverb.apk         (full 渠道:官网 / GitHub 自分发)
#   ./build-release.sh --store    → dist/reverb-store.apk   (store 渠道:大陆应用市场)
#   ./build-release.sh --bundle   同时打 AAB(Google Play 需要 AAB)
#
# **2026-10-18 合并过,2026-12-02 又分流回来**(两段都记一下,免得只看到一半):
# 10-18 按「只维护一个包」把 default / store 合成一份(H205);12-02 华为以
# 「应用含知名播客、CCTV 电台等内容,未提供授权证明」第二次驳回 1.1.0,维护者决定
# 商店包不再内置任何内容目录(H312)。两个渠道**同包名**,只是功能面不同 ——
# 装哪一份由分发渠道决定,不存在两个应用。
#
# 包名自 1.0.1 起就是 com.yuyin.reverb.android(产品决策:鸿蒙端独占 com.yuyin.reverb)。
#
set -euo pipefail

cd "$(dirname "$0")"
ROOT="$PWD"
# SDK 解析:**先读 local.properties 的 sdk.dir**,再退到 ANDROID_HOME,最后才是默认路径。
# 顺序不能反:本机 SDK 在 /usr/local/share/android-commandlinetools,而默认那条
# $HOME/Library/Android/sdk 压根不存在 —— 于是 SDK 变成一个指向空目录的字符串,
# 后面找 apksigner / aapt2 全部落空,脚本既不报错也不签名(见 TROUBLESHOOTING H151)。
SDK="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
if [ -f local.properties ]; then
  LP_SDK=$(sed -n 's/^sdk\.dir=//p' local.properties | head -1)
  [ -n "$LP_SDK" ] && SDK="$LP_SDK"
fi
[ -d "$SDK/build-tools" ] || { echo "✗ 找不到 Android SDK 的 build-tools:$SDK/build-tools"; echo "  (ANDROID_HOME 或 local.properties 的 sdk.dir 给一个)"; exit 1; }

[ -x ./gradlew ] || { echo "✗ 找不到 ./gradlew"; exit 1; }

# 签名材料检查。缺了不会构建失败,而是**静默打出未签名包** —— 那种包发布会被拒,
# 且不易察觉,所以提前说清楚。
SIGNED_EXPECTED=1
if [ ! -f keystore.properties ]; then
  SIGNED_EXPECTED=0
  echo "⚠ 缺 keystore.properties,将打出**未签名**包(不能发布)。"
  echo "  需要它包含 storeFile / storePassword / keyAlias / keyPassword 四项;"
  echo "  该文件与 .jks 都不入版本管理。"
fi

# 解析参数。2026-12-02 重新分流后又有了渠道:
#   ./build-release.sh             → full   渠道(自分发,完整)  → dist/reverb.apk
#   ./build-release.sh --store     → store  渠道(应用市场,无内置内容) → dist/reverb-store.apk
# 两个渠道的差异只有两处:BuildConfig 里那几个布尔,以及 assets 里两份内置清单
# (只放在 src/full/assets)。见 app/build.gradle 的 productFlavors 与 H312。
BUNDLE=0
FLAVOR=full
for a in "$@"; do
  case "$a" in
    --bundle) BUNDLE=1 ;;
    --store) FLAVOR=store ;;
    *) echo "✗ 未知参数:$a"; exit 1 ;;
  esac
done
APP_ID="com.yuyin.reverb.android"
if [ "$FLAVOR" = "store" ]; then
  OUT_APK=reverb-store.apk
  GRADLE_FLAVOR=Store
else
  OUT_APK=reverb.apk
  GRADLE_FLAVOR=Full
fi

# 离线语音识别的产物**不入版本管理**(228 MB 的模型 + 两份 .so + 一个 jar),
# 由 tools/build-asr.sh 备好。缺了照样能构建成功,只是装上之后转写入口点了没反应 ——
# 那种"打出来才发现"的包最难查,所以在这里挡住。
# 只有引擎真的启用时才检查 —— HAS_ENGINE 是合规降级的备用闸,置成 false 时
# 任何机器都该能直接构建,不该被这些本地产物挡住。
ASR_ON=$(grep -c 'HAS_ENGINE = true' app/src/main/java/com/yuyin/reverb/playback/asr/AsrFactory.kt || true)
if [ "$ASR_ON" != "0" ]; then
  MISSING=0
  [ -f app/libs/sherpa-onnx.jar ] || MISSING=1
  [ -f app/src/main/jniLibs/arm64-v8a/libonnxruntime.so ] || MISSING=1
  [ -f app/src/main/jniLibs/arm64-v8a/libsherpa-onnx-jni.so ] || MISSING=1
  [ -f app/src/main/assets/sensevoice/model.int8.onnx ] || MISSING=1
  [ -f app/src/main/assets/sensevoice/tokens.txt ] || MISSING=1
  if [ "$MISSING" = "1" ]; then
    echo "✗ 缺少离线识别的产物,先跑一次:"
    echo "    ./tools/build-asr.sh"
    echo "  (会下载 sherpa-onnx 的 AAR 与约 228 MB 的 SenseVoice 模型;只需跑一次)"
    exit 1
  fi
fi

VER_NAME=$(sed -n 's/.*versionName "\([^"]*\)".*/\1/p' app/build.gradle | head -1)
VER_CODE=$(sed -n 's/.*versionCode \([0-9]*\).*/\1/p' app/build.gradle | head -1)
echo "▸ 余音 Reverb (Android · $FLAVOR)  versionName=$VER_NAME  versionCode=$VER_CODE"
echo "  applicationId=$APP_ID"

echo "▸ 构建 release(R8 混淆 + 资源压缩)"
./gradlew "assemble${GRADLE_FLAVOR}Release" -q
if [ "$BUNDLE" = "1" ]; then
  echo "▸ 构建 AAB"
  ./gradlew "bundle${GRADLE_FLAVOR}Release" -q
fi

DIST="$ROOT/dist"
mkdir -p "$DIST"

APK=$(find "app/build/outputs/apk/$FLAVOR/release" -name "*.apk" 2>/dev/null | head -1)
[ -n "$APK" ] || { echo "✗ 没找到 release APK"; exit 1; }

# 用 apksigner 判定是否真的签了,以及签名者是谁 —— 不靠"有没有 keystore.properties"猜。
# 早先在鸿蒙端就吃过"以为签了其实是调试签名"的亏,这里直接验产物。
APKSIGNER=$(ls "$SDK"/build-tools/*/apksigner 2>/dev/null | sort -V | tail -1 || true)
# 「没签名」和「验不了」是两回事,以前混成一个数:apksigner 找不到时 IS_SIGNED 停在 0,
# 于是签名材料齐全的一构建也被写成就一个 -unsigned.apk,而退出码还是 0 ——
# 看日志的人只会以为是 keystore 的问题,而真正的问题是 SDK 路径没解析出来(见 H151)。
IS_SIGNED=0
SIGNER_DN=""
if [ -n "$APKSIGNER" ] && "$APKSIGNER" verify "$APK" >/dev/null 2>&1; then
  IS_SIGNED=1
  SIGNER_DN=$("$APKSIGNER" verify --print-certs "$APK" 2>/dev/null | sed -n 's/^Signer #1 certificate DN: //p' | head -1)
fi

# 调试证书**先挡,再动 dist**。
# 顺序在这里不是风格问题(REVIEW-2026-10-25 低·族 F-1):下面那句 `rm -f` 原先排在本拦截之前,
# 于是注释里承诺的「清旧产物放在签名结果已经判出来之后」只做对了一半 ——
# DN 确实在删之前就取到了,但**决定(Exit 1)在删之后**才发生:
# 一次签名材料配错(调试证书)的构建会先把 dist 里那个还能用的旧包**和它的 mapping** 一起删掉,
# 然后才报"这是调试证书"退出。而 H204/H205 反复写过:**在架那份的 mapping 本地只此一份**。
# 现在删之前先判,判不过就原样保留旧产物。
if [ "$IS_SIGNED" = "1" ]; then
  case "$SIGNER_DN" in
    *"CN=Android Debug"*)
      echo "✗ 这个包是**调试证书**签的($SIGNER_DN),发布会被拒。检查 keystore.properties。"
      echo "  dist/ 里的旧产物未动 —— 重打成功后再取。"
      exit 1;;
  esac
fi

# 清旧产物放在「签名结果已经判出来」之后。原先它紧跟构建,于是后面任一步失败
# (SDK 没解析出来 → 找不到 apksigner → 判成未签名;或证书是调试签名被挡)都会先把
# dist 里那个还能用的旧包删掉,而脚本的退出码可能仍然是 0 —— 见 H151。
rm -f "$DIST/$OUT_APK" "$DIST/${OUT_APK%.apk}-unsigned.apk" "$DIST/${OUT_APK%.apk}.aab" "$DIST/${OUT_APK%.apk}-mapping.txt"

if [ "$IS_SIGNED" = "1" ]; then
  # v1 补签:AGP 8.5 在 minSdk>=24 时会忽略 enableV1Signing,v1(JAR)签名块进不了包
  # (build.gradle 里的 enableV3Signing 有效,v1 无效 —— 实测确认过)。
  # 部分国内风控的静态解析器只认 META-INF 里的 JAR 签名块,读不到证书就走
  # 「未知签名 → 风险」分支(a.gray.BulimiaTGen.f 误报期间的包面收敛)。
  # 这里用 apksigner 显式做 v1+v2+v3 全方案重签,再交给下面的验证环节。
  # 注意 verify 的口径:补签后 apksigner verify 仍显示「v1:false」—— 那是
  # 「minSdk>=24 的平台安装校验不采用 v1」的如实报告,不是块无效;jarsigner
  # -verify 为「jar verified」,keytool -printcert -jarfile 能从块里读出证书,
  # 这正是老风控解析器要做的两件事。
  if [ -n "$APKSIGNER" ]; then
    KS_FILE=$(sed -n 's/^storeFile=//p' keystore.properties)
    # keystore.properties 的 storeFile 由 build.gradle 相对 app/ 解析;本脚本在仓库
    # android/ 根目录跑,这里做一次同样的回退
    [ -f "$KS_FILE" ] || KS_FILE="app/$KS_FILE"
    KS_ALIAS=$(sed -n 's/^keyAlias=//p' keystore.properties)
    KS_PASS=$(sed -n 's/^storePassword=//p' keystore.properties)
    KEY_PASS=$(sed -n 's/^keyPassword=//p' keystore.properties)
    "$APKSIGNER" sign \
      --ks "$KS_FILE" --ks-key-alias "$KS_ALIAS" \
      --ks-pass "pass:$KS_PASS" --key-pass "pass:$KEY_PASS" \
      --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true \
      --out "$APK.resigned" "$APK"
    mv "$APK.resigned" "$APK"
  fi
  cp "$APK" "$DIST/$OUT_APK"
  OUT_NAME="$OUT_APK"
else
  OUT_NAME="${OUT_APK%.apk}-unsigned.apk"
  cp "$APK" "$DIST/$OUT_NAME"
fi

# 校验产物包名。两个渠道同包名(自 1.0.1 起就是 com.yuyin.reverb.android),
# 所以这一步拦的是「包名整体错掉」,不是渠道。
AAPT=$(ls "$SDK"/build-tools/*/aapt2 2>/dev/null | sort -V | tail -1 || true)
if [ -n "$AAPT" ]; then
  REAL_ID=$("$AAPT" dump packagename "$DIST/$OUT_NAME" 2>/dev/null || true)
  if [ -n "$REAL_ID" ] && [ "$REAL_ID" != "$APP_ID" ]; then
    echo "✗ 产物包名是 $REAL_ID,期望 $APP_ID"; exit 1
  fi
  echo "  产物包名校验通过:$REAL_ID"
fi

# 渠道验收(硬规矩 1:包里有/没有都要能证明)。store 包里**必须**没有两份内置清单,
# full 包里**必须**有 —— 两边都查,少查一边就等于没查(某个 flavor 的 source set
# 放错位置时,只有对照两边才能发现)。
if command -v unzip >/dev/null 2>&1; then
  N_SEED=$(unzip -l "$DIST/$OUT_NAME" 2>/dev/null | grep -c 'assets/seed_podcasts.json' || true)
  N_RADIO=$(unzip -l "$DIST/$OUT_NAME" 2>/dev/null | grep -c 'assets/radio_stations.json' || true)
  if [ "$FLAVOR" = "store" ]; then
    if [ "$N_SEED" != "0" ] || [ "$N_RADIO" != "0" ]; then
      echo "✗ store 包里出现了内置清单(seed=$N_SEED radio=$N_RADIO),资产应只放在 src/full/assets"; exit 1
    fi
    echo "  渠道验收:store 包不含 seed_podcasts.json / radio_stations.json ✓"
  else
    if [ "$N_SEED" = "0" ] || [ "$N_RADIO" = "0" ]; then
      echo "✗ full 包里缺内置清单(seed=$N_SEED radio=$N_RADIO),检查 src/full/assets"; exit 1
    fi
    echo "  渠道验收:full 包含两份内置清单 ✓"
  fi
fi

# R8 映射:发布后要靠它还原崩溃栈,每个版本都必须留档
MAP=$(find "app/build/outputs/mapping/$FLAVOR" -name mapping.txt 2>/dev/null | head -1 || true)
[ -n "$MAP" ] && cp "$MAP" "$DIST/${OUT_APK%.apk}-mapping.txt"
AAB=$(find "app/build/outputs/bundle/$FLAVOR" -name "*.aab" 2>/dev/null | head -1 || true)
[ -n "$AAB" ] && cp "$AAB" "$DIST/${OUT_APK%.apk}.aab"

echo
echo "▸ 产物(android/dist/):"
for f in "$OUT_APK" "${OUT_APK%.apk}-unsigned.apk" "${OUT_APK%.apk}.aab" "${OUT_APK%.apk}-mapping.txt"; do
  [ -f "$DIST/$f" ] && printf '    %-22s %6s KB\n' "$f" "$(( $(stat -f%z "$DIST/$f") / 1024 ))"
done
echo
if [ "$IS_SIGNED" = "1" ]; then
  echo "✓ 已签名:$SIGNER_DN"
  echo "  发布传 dist/$OUT_NAME;dist/${OUT_APK%.apk}-mapping.txt 请一并上传(崩溃栈还原)"
else
  echo "✗ 未签名 —— dist/$OUT_NAME 不能发布"
  exit 1
fi
