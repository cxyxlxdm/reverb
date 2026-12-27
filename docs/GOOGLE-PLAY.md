# 余音 Android · Google Play 买断版

2026-12-27 本地准备，尚未注册开发者账号、上传、定价或开放购买。**第三方内容商用授权确认前不上传任何 Play 轨道。** 鸿蒙继续免费。

## 两个发行渠道

| | 官网和 GitHub | Google Play |
|---|---|---|
| 包名 | `com.yuyin.reverb.android` | `com.yuyin.reverb.android.play` |
| 构建 | `./build-release.sh` | `./build-play.sh` |
| 交付 | 免费 APK，原签名 | 付费下载 AAB，独立上传密钥，分发签名由 Play 管理 |
| 更新 | 站内检查、下载，交给系统安装 | Google Play 负责安装和更新，无站外更新服务和安装权限 |
| 功能 | 播客、音乐、视频平台、电台、本地工具 | 保留相同内容功能，购买不包含第三方会员或付费内容 |

用户在商店付款后安装应用。没有订阅、应用内购买、余音账号或附加付费墙。用户在兼容设备上用购买时的 Google 账号[重新安装](https://support.google.com/googleplay/answer/113410?hl=zh-Hans)。这里没有另做应用授权校验，不能保证 APK 被复制后无法使用。官网版仍然免费，商店说明须如实披露功能范围和交付差异。

两个版本可以同时安装，资料不会自动合并。先在旧版导出应用备份，再到新版导入。仅迁移订阅也可使用 OPML。备份不包含本地音乐、音乐收藏与歌单、第三方登录凭据或下载的音频。核对迁移结果之前保留旧版和原始文件。

## 开户与定价

1. 由账号所有者[注册 Play Console](https://play.google.com/console/signup)。[一次性注册费为 25 美元](https://support.google.com/googleplay/android-developer/answer/6112435?hl=zh-Hans)。根据实际身份选择个人或组织，准备[中国地区身份和地址证明](https://support.google.com/googleplay/android-developer/answer/15633622?co=GENIE.CountryCode%3DCN&hl=zh-Hans)。个人新账号还要完成[真实 Android 设备验证](https://support.google.com/googleplay/android-developer/answer/14316361?hl=zh-Hans)。
2. 如使用中国大陆付款资料，[开发者和商家注册均受支持](https://support.google.com/googleplay/android-developer/answer/9306917?hl=zh-Hans)。[中国商家收美元电汇](https://support.google.com/googleplay/android-developer/answer/7161440?hl=zh-Hans)，先向银行核对收款信息和费用。[电汇付款门槛](https://support.google.com/googleplay/android-developer/answer/2700656?hl=zh-Hans)通常为 100 美元。**变现后商家完整地址将公开展示**，见[开发者账号资料](https://support.google.com/googleplay/android-developer/answer/13634081?hl=zh-Hans)。
3. [付费应用可购买地区](https://support.google.com/googleplay/answer/143779?hl=zh-Hans)未列中国大陆。面向支持付费下载的市场选择国家和价格，注意用户所在商店、结算币种和[服务费](https://support.google.com/googleplay/android-developer/answer/112622?hl=zh-Hans)的差异。此前鸿蒙 2 元方案已经取消，Play 价格另定。
4. 在 Console 创建独立应用，核实包名可用，首次发布即选择[付费应用](https://support.google.com/googleplay/android-developer/answer/6334373?hl=zh-Hans)。在 Play 免费提供后不能把同一应用改为付费。官网 APK 属于另一包名。下载交易由 [Google Play 结算](https://support.google.com/googleplay/android-developer/answer/9858738?hl=zh-Hans)，无需创建内购商品或接入应用内结算 SDK。
5. 新个人账号需有至少 12 名测试人员连续参与封闭测试至少 14 天，然后[申请正式发布权限](https://support.google.com/googleplay/android-developer/answer/14151465?hl=zh-Hans)，保留真实反馈、修改和复测记录。[内部测试可免费安装，封闭或开放测试通常需要购买](https://support.google.com/googleplay/android-developer/answer/9845334?hl=zh-Hans)。内部测试不计作封闭测试。

## 提交前检查

- 核对 B 站、网易云、Audius、电台目录、播客封面、截图和品牌素材的商用权限及署名要求，保留证据。重点核实平台登录、第三方客户端播放、缓存与下载的许可范围。个人账号可播不代表应用可商业分发。参见 [Google Play 知识产权政策](https://support.google.com/googleplay/android-developer/answer/9888072?hl=zh-Hans)。
- 上线核对过的[隐私政策](https://cxyxl.cn/reverb/privacy.html)，确认 Play 分发说明已在网页生效。按实际数据流填写[数据安全](https://support.google.com/googleplay/android-developer/answer/10787469?hl=zh-Hans)，包含对外发送的搜索词、登录、网络播放、模型下载、外部服务、备份和可选语音能力。明确真实频谱与麦克风的使用时机。未运营业务后台不能替代逐项申报。
- 完成内容分级、目标受众、广告声明、支持邮箱、商店图文和应用访问说明。按[前台服务要求](https://support.google.com/googleplay/android-developer/answer/13392821?hl=zh-Hans)准备用户发起播放、后台音频、通知及停止操作的演示。需要登录才能访问的功能应准备审核可用的说明与访问条件。
- 把以下命令生成的 AAB 用于 Play。首次配置[Play 应用签名](https://support.google.com/googleplay/android-developer/answer/9842756?hl=zh-Hans)时可选择 Google 生成应用签名密钥。本地测试分包用上传密钥签名，和 Play 分发包的签名可能不同。首次从 Play 切换安装前单独备份本地测试版，不能覆盖时只卸载该测试包。每次向 Play 上传新包都要使用尚未用过且递增的 versionCode。
- 账号、商品、签名和审核状态以 Console 为准。首次发布后更新 CHANGELOG.md，注明实际市场、版本和定价。

## 构建与验收

在 `android/` 目录工作，使用 JDK 21、Android SDK 37 及已备好的本地语音和翻译引擎。Play 和自分发共用内容代码。自更新模块只在 `src/direct` 编译，`src/play` 提供专用说明及空更新入口。不要把 `build-release.sh --bundle` 生成的自分发 AAB 传到 Play。也不要把 Play 构建上传到官网或 GitHub Releases。

- 上传材料在仓库外的 `~/.config/reverb/play-upload/`。如需换路径，可设置绝对路径 `REVERB_PLAY_UPLOAD_DIR`。包含 `upload.p12`（PKCS12，别名 upload）、权限受限的 `password` 和公钥证书 `upload-cert.pem`。私钥与口令须妥善加密备份，换机恢复原材料。不要写入代码、公开仓库、发行附件或聊天。
- 使用 [Google bundletool 1.18.3](https://github.com/google/bundletool/releases/tag/1.18.3) 的完整 jar，默认位置为 `~/Library/Caches/Reverb/bundletool-all-1.18.3.jar`，可通过 `BUNDLETOOL_JAR` 覆盖。该版本 SHA-256 为 `a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29`。

```bash
./gradlew :app:testDebugUnitTest :app:assembleRelease
./build-play.sh
```

后者只生成本地待审包，执行严格签名验证、bundletool 校验、解包检查和 R8 映射比对，按版本号、构建号和摘要归档到 `dist/play/`。五种语言不拆分，保证系统语言列表之外的应用内语言可选。当前原生库仅包含 arm64-v8a，检查 [16 KB 页兼容性](https://developer.android.com/guide/practices/page-sizes?hl=zh-cn)。自更新相关权限、服务、清单 URL 和安装路径不得进 Play 包，见[安装包权限政策](https://support.google.com/googleplay/android-developer/answer/12085295?hl=zh-Hans)。

本地验收使用 bundletool 针对已连接设备生成分包，检查包名、签名、五语种资源及 `zipalign -c -P 16 -v 4`，再安装到独立包名。确认免费版仍在，商店版隐私说明和关于页不再宣称站外更新，设置中保留订阅更新提醒。购买、重新下载、升级及商店签名只在 Play 测试轨道上验收。

### 2026-12-27 本地验证记录

- 1.1.10（26）沿用当前版本。自分发 Release 构建成功，192 项 Debug 单测通过，已发布 APK 与 mapping 的 SHA-256 均未改变。
- Play AAB 为 18,444,633 字节，SHA-256 为 `1409d09d5a0d0179d9b9b7102bf55d3a306efddcf73edb705451a3c716c4d319`。JDK 21 严格验签通过，提示流式读取时无法首先读取清单，详见本地归档的 `signature.log`。bundletool 校验及分包成功。缺少密钥、错误包名、残留安装权限、启用语言拆分四种情况均被脚本拦截。
- Pixel 3 安装由该 AAB 生成的分包，与免费版共存。检查设置、关于、音阁及音乐来源菜单，切换法语和西班牙语后恢复跟随系统。本轮只验分发与入口，未验证第三方内容播放、购买、重装或 Play 签名升级。
