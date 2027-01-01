# Reverb · 余音

[Windows and Linux desktop preview](docs/DESKTOP.md) · Listen offline, annotate transcripts, manage playlists, sync over LAN and cast to DLNA players. Play Bilibili and NetEase Cloud Music audio with native controls, continuous playback, synced lyrics or captions, and QR sign-in saved on this device. Try the offline UI preview on a Mac. Test builds are separate from stable releases.

English · [简体中文](README.zh-CN.md) · [中文构建指南](docs/BUILD.zh-CN.md)

*Every echo lingers.*

Reverb is a lightweight podcast player with native apps for Android, HarmonyOS, macOS, and iOS. The Chinese name comes from 余音绕梁, an image of music lingering among the rafters. The icon traces a sound wave around a golden beam, set against the ink and celadon colors of the app.

## Get Reverb

- **[Android on Google Play](https://play.google.com/store/apps/details?id=com.yuyin.reverb.android)** is in closed testing. Before opening the store, [check eligibility, join the group, and claim a code](https://cxyxl.cn/reverb/alpha.html). Use the same Google account to opt in, redeem the code, and install the app.
- **[HarmonyOS on Huawei AppGallery](https://appgallery.huawei.com/app/detail?id=com.yuyin.reverb&channelId=SHARE&source=appshare)** supports adding podcast feeds by URL. See [platform differences](docs/FEATURES.md) for details.
- **[macOS and iOS downloads](https://cxyxl.cn/reverb/download.html)** are also available in [GitHub Releases](https://github.com/cxyxlxdm/reverb/releases). The macOS disk image supports Apple silicon and Intel. Development-signed iOS builds require a registered device and a valid provisioning profile.

**Moving to Google Play from an earlier Android release?** Starting with 1.2.4 (build 33), the Play build uses the same signing certificate as the official website and GitHub builds. Back up your data first. Once you have test access, try updating in place. If the update fails or you installed Play Alpha 1, keep the app installed and contact the developer.

## How Reverb finds and plays podcasts

Reverb searches public directories for an RSS feed. When you press play, the native player streams the episode from the publisher’s `enclosure` URL. You can also paste a feed URL or import subscriptions from another player. Public podcast discovery requires no account or API key.

| Step | Source | How it works |
| --- | --- | --- |
| Default search | Apple iTunes Search API | `search?media=podcast` returns a `feedUrl`. Use `lookup?id=` for details. |
| First fallback | fyyd.de | Read the feed URL from `data[].xmlURL`. |
| Second fallback | gpodder.net | Look up the feed URL in the public directory. |
| Direct subscription | RSS or OPML | Paste an HTTP or HTTPS URL, or import multiple feeds from an OPML file. |
| Playback | Publisher’s RSS feed | Stream the original audio from the episode’s enclosure URL. |

Android, macOS, and iOS include `seed_podcasts.json` and support directory search. The AppGallery build omits directory browsing and keyword search. You can still add an RSS URL and play its episodes. The bundled radio list has no entry in the HarmonyOS interface.

### Why connect directly?

A directory that requires a key, such as Podcast Index, adds setup and quota management. A relay such as a web downloader adds another service that can fail or change its terms. Reverb talks directly to Apple, fyyd, gpodder, and publishers’ feeds. This keeps public podcast discovery free to operate without running a search proxy.

Reverb does not rehost audio, proxy playback, or bypass paywalls. Publishers serve the audio from their own infrastructure.

## Android architecture

- **Interface** — A single activity hosts Jetpack Compose, Material 3, and Navigation Compose (Compose BOM 2024.06).
- **Playback** — Media3 1.3.1 combines ExoPlayer and MediaSessionService for background playback, notifications, and lock-screen controls.
- **Networking** — OkHttp handles requests. Android’s built-in `org.json` and `XmlPullParser` parse JSON, RSS, and OPML.
- **Storage** — Each feature stores its data in a JSON file in the app’s private directory.
- **Dependencies** — A handwritten `AppContainer` wires services together.

```text
data/
  model/      Podcast, Episode, FeedResult
  remote/     ITunesSource, AppleChartsSource, FyydSource, GpodderSource
              RssParser, OpmlSupport, TranscriptFetcher, PodcastRepository
  local/      SubscriptionStore, HistoryStore, InboxStore, ListenStatsStore
              TranscriptStore, BackupManager
playback/     PlaybackService, PlayerController and its StateFlow
ui/           ReverbRoot, themes, components, screens, share cards, view models
update/       WorkManager subscription checks and new episode notifications
```

## Repository guide

| Directory | Native client |
| --- | --- |
| [android/](android/) | Kotlin and Jetpack Compose |
| [harmony/](harmony/) | ArkTS and ArkUI |
| [macos/](macos/) | Swift and SwiftUI |
| [ios/](ios/) | Swift and SwiftUI, sharing the macOS data and playback layers since November 2026 |

Most project documentation is in Simplified Chinese.

- [Product guide](docs/PRODUCT.md) and [feature matrix](docs/FEATURES.md) describe how to use each feature and where it is available. Update both when behavior changes.
- [Architecture](docs/ARCHITECTURE.md) covers playback, persistence, distribution variants, and native modules. [Transcription](docs/TRANSCRIPT.md) explains speech recognition and the HarmonyOS integration with sherpa-onnx.
- [Development history](docs/HISTORY.md) and the [changelog](CHANGELOG.md) track design decisions and user-visible changes.
- The [roadmap](docs/ROADMAP.md) links to [open checks](docs/ROADMAP-OPEN.md), [completed work](docs/ROADMAP-ARCHIVE.md), and the release checklists for [1.0.4](docs/ROADMAP-GATES-104.md) and [1.0.5](docs/ROADMAP-GATES-105.md).
- The [troubleshooting index](docs/TROUBLESHOOTING.md) maps each H-number to the original incident, cause, and fix.
- Keep the [privacy policy](docs/PRIVACY.md) in sync with the [website](site/reverb/privacy.html).
- [Local assets and migration](docs/LOCAL-ASSETS.md) explains how to restore files kept outside Git, including store screenshots, submission materials, and release copy.
- [Contributor instructions](AGENTS.md) cover setup, verification, and release conventions. `CLAUDE.md` points to the same guide.

## Building from source

Start each block from the repository root. See [AGENTS.md](AGENTS.md) for package inspection and speech recognition checks.

### Android

Use Android SDK 37 and a JDK that supports Java language level 17. The project has been built with Temurin 21. On macOS, list installed JDKs with `/usr/libexec/java_home -V` and verify the selected executable. A successful `java_home -v 17` can still return a different version (see H208).

```bash
cd android
export JAVA_HOME="/path/to/your/jdk/Contents/Home"
"$JAVA_HOME/bin/java" -version
./tools/build-asr.sh
./gradlew :app:assembleDebug
./build-play.sh
```

The ASR script prepares the engine JAR, two native libraries, and a local model cache. Only the engine ships in the app. The app downloads models on demand.

The Play build needs an upload key and bundletool. It verifies and archives the signed AAB under `dist/play/<version>-<build>-<digest>/reverb-play.aab` without uploading it. In Play-only checkouts, `./build-release.sh` builds the same bundle. Older checkouts use that command for APKs.

Android targets SDK 37 (Android 17) with a minimum SDK of 26. The toolchain uses AGP 9.5.1, Gradle 9.9.1, and Kotlin 2.2.10 (H282).

### HarmonyOS

Install DevEco Studio with its SDK and hvigor.

```bash
cd harmony
export DEVECO_SDK_HOME=/Applications/DevEco-Studio.app/Contents/sdk
./build-release.sh
./tools/with-release-app.sh shasum -a 256
```

On macOS, the build saves `dist/reverb.app.zip` and `reverb-symbol.zip`. The helper appends the extracted signed package path to your command and cleans up afterward. The device installer also extracts it automatically with `./tools/install-device.sh --app`. For older scripts that require `dist/reverb.app`, run `KEEP_RELEASE_APP=1 ./build-release.sh`. Other systems keep the unpacked file by default. Store submissions use the inner `reverb.app` and its matching symbols.

### macOS

With Xcode installed, run the packaging script from the terminal.

```bash
cd macos
./package.sh
```

The script builds the app, applies an ad hoc signature, verifies the bundle, and creates `macos/dist/余音-Reverb-<version>-universal.dmg`. It derives the architecture label from the binary and removes the temporary app on exit.

### iOS

Use Xcode 27 and iOS SDK 27. The unsigned build check requires no certificate.

```bash
cd ios
./build-ios.sh
DEVELOPMENT_TEAM=XXXXXXXXXX ./build-ios.sh --export
```

Export produces `dist/reverb-ios-<version>-<build>.ipa`. Keep signing and upload credentials in environment variables. The [iOS guide](docs/IOS.md) covers shared code, project setup, and signing. Its historical TestFlight workflow requires Apple Developer Program membership and an App Store Connect record.

```bash
BUILD_NUMBER=2 DEVELOPMENT_TEAM=XXXXXXXXXX \
  ASC_KEY_ID=… ASC_ISSUER_ID=… ./build-ios.sh --upload
```
