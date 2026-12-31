# 余音构建指南

[中文首页](../README.zh-CN.md) · [English](../README.md#building-from-source)

以下各组命令都从仓库根目录开始。完整命令（含渠道解包核对、ASR 产物）见 `AGENTS.md`「常用命令」。

**Android** —— JDK（language level 17）+ Android SDK（platform 37）

```bash
cd android
export JAVA_HOME=/Users/cxyxl/Library/Java/JavaVirtualMachines/jdk-21.0.12.1+1.jdk/Contents/Home   # 绝对路径,原因见下方说明
./tools/build-asr.sh                # 备齐引擎 jar/两个 .so 和本地模型缓存；引擎进包，模型用于上传，不随包
./build-play.sh                     # Play 正式版 → dist/play/<版本>-<构建号>-<摘要>/reverb-play.aab，需上传密钥与 bundletool，仅本地验签归档
./gradlew :app:assembleDebug        # 只要一个能装的 debug 包
```

> ⚠️ **别用 `$(/usr/libexec/java_home -v 17)` 要 JDK**（10-24 在新机实测：它**忽略版本参数**，
> 返回当前注册的最新 JVM 并 exit 0 —— `-v 99` 给的是同一个串，所以它既不是"找到 17"也不是"没找到"）。
> 旧机（macOS 12 / 用户 `liang`）上它返回空，症状是"Gradle 报找不到 Java"；新机（Apple Silicon / 用户 `cxyxl`）
> 上它静默给 21，症状变成"要 17 拿到 21 而且退出码是 0"。**两次都不是版本校验。**
> 本机只有 Temurin 21，而项目要的是 **language level 17**（`build.gradle` 里钉的
> `VERSION_17` / `jvmTarget '17'`）而不是 JDK 17 这个运行时，用它出包实测全绿
> （编译门 + `build-release.sh` + 解包审计 6/6 PASS，见 `docs/TROUBLESHOOTING.md` H208）。
> 认版本用 `java_home -V`（大写，列出全部）或 `"$JAVA_HOME/bin/java" -version`。
> 换机器时上面那串绝对路径必变 —— 环境清单与一分钟自检见 `AGENTS.md`「环境准备」。

当前仅构建 Play 正式版的工作区也可以用 `./build-release.sh` 生成同一 AAB。旧版本中该命令生成 APK，跨版本构建 Play 包请使用 `./build-play.sh`。

**HarmonyOS** —— DevEco Studio 的 SDK 与 hvigor

```bash
cd harmony
export DEVECO_SDK_HOME=/Applications/DevEco-Studio.app/Contents/sdk
./build-release.sh                  # Mac 上保存 dist/reverb.app.zip 和 reverb-symbol.zip
./tools/with-release-app.sh shasum -a 256  # 读取内层签名包，命令结束自动清理
# 旧脚本若必须直接读取 dist/reverb.app，可用 KEEP_RELEASE_APP=1 ./build-release.sh
```

在 Mac 上，`./tools/install-device.sh --app` 自动解包。发布时沿用原有文件名，提交 ZIP 中的 `reverb.app` 和配套符号包。命令行工具可用 `./tools/with-release-app.sh 命令 参数…`，签名包路径会追加到最后。其他系统默认保留原有裸包。

**macOS** —— 无需 Xcode GUI

```bash
cd macos
./package.sh                        # swift build → 组装 .app → ad-hoc 签名 → 打 dmg
```

产物:`macos/dist/余音-Reverb-<版本>-universal.dmg`(架构标记由脚本推导，临时应用在退出时清理)

**iOS** —— Xcode 27 / iOS SDK 27;编译门不需要证书,TestFlight 需要 Apple Developer Program

```bash
cd ios
./build-ios.sh                      # 编译 + 产物验收(不需要签名)
DEVELOPMENT_TEAM=XXXXXXXXXX ./build-ios.sh --export   # → dist/reverb-ios-<版本>-<构建号>.ipa
BUILD_NUMBER=2 DEVELOPMENT_TEAM=XXXXXXXXXX \
  ASC_KEY_ID=… ASC_ISSUER_ID=… ./build-ios.sh --upload # → TestFlight
```

签名团队与上传凭据只从环境变量读,不写进工程文件;完整前置条件(账号、App Store Connect 记录、
内部 / 外部测试员差异)见 `docs/IOS.md`。

## 配置项
- Android：minSdk 26 / targetSdk 37 / compileSdk 37（Android 17；构建工具链 AGP 9.5.1 / Gradle 9.9.1 / Kotlin 2.2.10，见 H282）
- 无需任何配置或密钥：所有播客源均为公开、免鉴权接口。
