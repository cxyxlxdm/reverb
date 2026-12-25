# Spotify 账号关联：1.1.10 迭代说明与调研结论

> **状态**：Android 部分已实现并提交在分支 `codex/spotify-guide-android`（PR #39，**未合并、未发版**）；
> 应用内播放的调研结论为「音乐不可行、播客可走 RSS 匹配但未开工」；HarmonyOS / macOS / iOS 未同步。
> 记录日期 2026-12-24 ～ 2026-12-25。

## 这个迭代要做什么

1.1.9 刚上线时 Android 的 Spotify 关联只有一个「填 Client ID + 一行回调地址提示」的面板，用户实际用下来
发现三个问题：引导不清楚（要去开发者后台建应用、改回调地址、再复制 Client ID）、遇到报错不知道看哪里
（授权页只回一句 `client_id: invalid`）、以及**非 Premium 账号根本走不通官方路线**（Spotify 自 2026-02 起
要求开发者主账号为 Premium，免费账号在后台的「Create app」按钮是灰的）。

所以这个迭代的目标是：**让 Android 端不做开发者、不是 Premium 也能把 Spotify 账号关联起来，
同时把官方路线保留给愿意走的人，由用户自己选。**

范围（只做 Android，其余三端维持 1.1.9 的旧面板）：

- **官方 API 路线做成 4 步引导**：打开开发者后台 → 创建应用并复制回调地址（`reverb-spotify://callback`）→
  粘贴 Client ID（32 位十六进制即时校验，粘贴时清洗零宽空格 / BOM 等不可见字符）→ 去 Spotify 授权。
  每步有按钮、复制 / 粘贴、等待态和失败后的排查提示；第 1 步写明主账号需 Premium、白名单测试用户（最多 5 个）
  不需要 Premium。
- **失败提示按原因分开**：`access_denied`、state 不匹配、换凭证失败、无可用浏览器、Client ID 格式不对、
  用户停在浏览器报错页直接切回应用。真机复现过 Spotify 对无效 Client ID 的原文就是 `client_id: invalid`
  （假 ID 复现），提示里按原文对照写。
- **新增网页登录路线**（不需要建应用、不要求 Premium）：应用内 WebView 打开 Spotify 自己的登录页，
  取本机会话 Cookie `sp_dc`，经 TOTP 换网页版访问令牌；数据走 Spotify 网页播放器自己的 GraphQL 接口。
- **两条路线可切换**：未登录面板顶部「网页登录 / 官方 API」两个标签，选择记在本机 `spotify_auth_mode`
  （没选过时填过 Client ID 默认官方，否则默认网页登录）。
- **隐私口径同步**：同意页 Spotify 段改写为双模式说明，`SettingsStore.PRIVACY_VERSION` 15 → 16；
  `docs/PRIVACY.md`、`site/reverb/privacy.html`（**本轮未部署**）、`docs/FEATURES.md`、`docs/PRODUCT.md`、
  `CHANGELOG.md` 同步；五语种文案新增 12 键并重写同意页段落。

## 调研结论 A：Spotify 登录到底有几种方式

| 方式 | 是否需要开发者账号 | 是否要求 Premium | 结论 |
|---|---|---|---|
| 官方 Web API（OAuth 2.0 授权码 + PKCE） | 要，自建应用填 Client ID，回调 `reverb-spotify://callback` 合法 | **要**：2026-02 起开发者主账号必须 Premium（免费号后台 Create app 灰）；被加白名单的测试用户最多 5 个，不需要 Premium；每账号最多 25 个应用 | 保留为「官方 API」档 |
| 官方免注册（借用公共 Client ID） | — | — | 不存在这种途径 |
| 网页版内部接口读 `sp_dc`（Spotube / Spotui 的做法） | 不要 | 不要 | 采用为「网页登录」档；**非官方、违反 ToS、随时可能失效**，面板底部有风险说明 |

### 网页登录链路的实测细节（2026-12-24 ～ 12-25）

1. **WebView 登录**：`https://accounts.spotify.com/login?continue=https%3A%2F%2Fopen.spotify.com%2F`。
   必须去掉 WebView 默认 UA 里的 `; wv` 与 `Version/x.x `，并把同源请求的 `X-Requested-With` 覆盖为
   `XMLHttpRequest`（WebView 默认带包名，登录接口会报 `internal_error`）；`setAcceptThirdPartyCookies(true)`；
   注入 CSS 撑满登录页视口。登录后轮询 `CookieManager`（`open.spotify.com` 与 `accounts.spotify.com` 拼接）
   取 `sp_dc`。
2. **换令牌**：`GET https://open.spotify.com/api/server-time` 取 `serverTime` 校准；
   TOTP 密钥来自社区 Gist `gist.githubusercontent.com/raw/22ed9c6ba463899e933427f7de1f0eef/nuances.json`
   （JSON 数组 `[{"s":"<Base32>","v":61}]`，取 `v` 最大；Spotify 偶尔轮换，所以不写死在包里）；
   RFC 6238 HMAC-SHA1、30 秒步长、6 位；请求
   `GET https://open.spotify.com/api/token?reason=transport&productType=web-player&totp=<6位>&totpServer=<同>&totpVer=<v>`，
   头 `Cookie: sp_dc=<值>;`。响应 `{accessToken, accessTokenExpirationTimestampMs, isAnonymous}`；
   假 Cookie 实测 401；`isAnonymous` 或空 token 视为未授权。nuance 缓存 6 小时，失败清缓存。
3. **`sp_dc` 存本机 `spotify_cookie.json`**（tmp + rename 写入，不写日志值，不进备份 / 导出 / 日志），
   退出登录与令牌一并删除；令牌过期用同一份 `sp_dc` 自动续期，遇到 401 强制续期一次重试。

### 踩过的坑：网页版令牌调公开 API 一律 429

网页登录成功后昵称空白、最新动态 / 收藏节目 / 搜索全空，日志 `http 429 endpoint=https://api.spotify.com`。
实测**网页版令牌调 `api.spotify.com/v1` 的任何接口都回 429 `API rate limit exceeded`**，
带 `client-token`（`clienttoken.spotify.com/v1/clienttoken` 换得）与 `Spotify-App-Version` 头也一样。
只能改走网页播放器自己的 GraphQL：`POST https://api-partner.spotify.com/pathfinder/v2/query`，
头 `Authorization: Bearer`、`app-platform: WebPlayer`、`Origin/Referer: https://open.spotify.com`。
操作名与哈希从 `open.spotify.com` 的网页播放器脚本（`web-player.*.js`）里提取：

| 操作 | 哈希（2026-12-25 提取） | 用途与注意 |
|---|---|---|
| `profileAttributes` | `08ffb4730af3746e04a8301396f20875dbbce10c75243803091a9274eacc8ac0` | 昵称、`username` / `uri`、头像 |
| `libraryV3` | `83c39c86ce0bd2f045ba068154ef1bf7a75483951fa1c7f1bf28a77b9540f38c` | 收藏节目。过滤器是 `["Podcasts & Shows"]`（`Podcasts` / `Shows` 等会回 `LibraryInvalidFilterIdError`）；结果混有 Playlist「Your Episodes」，只取 `data.__typename == "Podcast"`；`pagingInfo.nextOffset` 翻页 |
| `queryPodcastEpisodes` | `3539d746cf882f3909660de40b4ef472b3f5893a0761d617c282541de5d412c5` | 节目单集，`podcastUnionV2.episodesV2`；地区受限单集是 `RestrictedContent` 要跳过；`pagingInfo.nextOffset` 翻页 |
| `searchDesktop` | `4801118d4a100f756e833d33984436a3899cff359c532f8fd3aaf174b60b3b49` | 搜索节目与单集：`searchV2.podcasts.items[].data`、`searchV2.episodes.items[].data`（单集带 `podcastV2.data`） |

⚠️ 这些哈希随 Spotify 更新网页播放器会轮换，失效时按上表方式重新从 `web-player.*.js` 提取。
隐私文档相应补上 `api-partner.spotify.com`（五语种同意页、`docs/PRIVACY.md`、`site/reverb/privacy.html`）。

## 调研结论 B：能不能在应用内播放

用户提出「不跳外部浏览器，用应用内播放器或 WebView，这样也能锁屏和后台播放」。三条路都核实过：

| 路线 | 实测结果 | 结论 |
|---|---|---|
| 用余音原生播放器播 Spotify 音频 | 网页版令牌可调 `gue1-spclient.spotify.com/track-playback/v1/media/spotify:episode:<id>?manifestFileFormat=file_ids_mp4&manifestFileFormat=manifest_ids_video`（带 `client-token` 头，200）拿 `file_id`，再调 `storage-resolve/v2/files/audio/interactive/10/<file_id>?version=10000000&product=9&platform=39&alt=json` 拿 CDN 地址；但下载文件检查是 **CENC 加密 MP4**（`enca`、`pssh`，Widevine 系统 ID `edef8ba9-79d6-4ace-a3c8-27dcd51d21ed`，`schm cenc`） | **不做**：要出声必须向 Spotify 申请 Widevine 许可解密，等于绕 DRM；且非 Premium 账号本来也没有点播音乐流的权限 |
| 应用内 WebView 跑 `open.spotify.com` | Pixel 3 实测：注入 `sp_dc` Cookie 后加载，WebView（Chrome 159）控制台 `EMEError: No supported keysystem was found`、`local_player_disabled`，页面显示「播放已禁用：阻止受保护的内容、使用不兼容浏览器……」；且 WebView 里 `navigator.mediaSession` 不存在，锁屏无法桥接 | **不可行**：WebView 没有 Widevine，Spotify 网页版直接拒绝播放。临时探针 Activity 已删除，未入库 |
| 播客走公开 RSS，交给余音播放器 | 用 Apple iTunes Search API 按节目名搜（cn 区搜不到换 tw / hk / us），拉 feed 后按归一化标题匹配单集。抽查 6 档：看理想时刻、半拿铁、放学以后、纵横四海在 cn 区命中；端聞需换 tw / hk 区；Joe Rogan feed 存在但拉取被截断，未验完 | **可行，未开工**：命中后锁屏 / 后台 / 倍速 / 队列 / 下载 / 逐字稿都有；Spotify 独家或标题对不上的会漏，漏掉的回退「在 Spotify 中打开」；**音乐没有公开 RSS** |

**当前口径**：Spotify 单集与音乐仍交给系统在 Spotify 中打开，应用内不播放；播客 RSS 匹配方案待拍板后再做。

## 验收记录（Android，Pixel 3 / `8CBX1LP64`）

- 单测 190 项全过（新增 `SpotifySourceTest` 校验清洗项、`SpotifyWebAuthTest` 5 项含 RFC 6238 标准向量）。
- `tools/check-l10n.py` PASS：五语种各 679 条。
- 真机：默认进「网页登录」→ 切「官方 API」看到 4 步引导与 Premium 提示、选择落盘 `official` →
  切回 `cookie` → 打开登录页 WebView 正常渲染「欢迎回来」→ 返回键回到面板。
- 用真实非 Premium 账号完成网页登录后：昵称 `cxyxl`；收藏节目 49 / 页、共 178 档（可翻到 50 条一页）；
  最新动态 60 档节目合并 111 集；搜索 `history` 得 20 个节目 + 20 条单集；点进「看理想时刻」单集列表正常。
- 未验证：官方 API 路线因没有 Premium 开发者账号，只验到 `client_id: invalid` 的报错提示与格式校验，
  完整授权换令牌闭环未跑通；HarmonyOS / macOS / iOS 未同步；官网隐私页未部署。

## 代码落点

| 文件 | 内容 |
|---|---|
| `android/.../data/remote/SpotifyWebAuth.kt` | `parseSpDc`、`parseNuance`、`base32Decode`、`totp`、`fetchAccessToken`，以及 GraphQL 操作名与哈希常量 |
| `android/.../data/local/SpotifyAuthStore.kt` | `mode`（`spotify_auth_mode`）、`spDc` 读写（`spotify_cookie.json`）、`updateProfile`、`clear()` 同删两份文件 |
| `android/.../data/remote/SpotifySource.kt` | `cookieLogin`；cookie 模式下资料 / 收藏 / 单集 / 搜索分派到 GraphQL；续期与 401 重试；请求头 |
| `android/.../ui/screens/SpotifyScreen.kt` | 双模式 `FilterChip`、cookie 分支、官方 4 步引导、失败排查提示 |
| `android/.../ui/screens/SpotifyWebLoginScreen.kt` | 应用内 WebView 登录页、UA 处理、`X-Requested-With` 与视口注入、Cookie 轮询、失败浮层 |
| `android/app/src/test/.../SpotifyWebAuthTest.kt` | TOTP / Base32 / nuance / sp_dc 解析单测 |
