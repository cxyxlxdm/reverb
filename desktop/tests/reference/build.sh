#!/bin/bash
# Build a disposable executable, never a release product or a user's installed app.
set -euo pipefail
cd "$(dirname "$0")/../../.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -R macos/{Sources,Tests,Package.swift,Resources} "$work/"
src="$work/Sources/Reverb"
sed -i '' '/^@main$/d' "$src/ReverbApp.swift"
# Test fixtures can reach the file-private sheet and prefill the inbox without RSS requests.
cat >>"$src/Data/InboxStore.swift" <<'SWIFT'

extension InboxStore {
    func fixture(_ items: [Episode], _ subscriptions: [Podcast]) {
        loadedSignature = Self.signature(subscriptions)
        episodes = items
    }
}
SWIFT
# Capture the shipped channel view without requesting a feed. The compact
# pin is the Mac fix from 91beea75. Only the disposable copy needs this
# fallback until NavigationPins.swift itself contains ChannelPinButton.
channel="$src/UI/PodcastDetailView.swift"
sed -i '' '
/^        \.task(id: podcast.id) { await load() }$/d
s/NavigationPin(route: .channel(display.id))/ChannelPinButton(pinned: Reference.pinned, accent: accent, action: {})/
' "$channel"
if grep -q 'task(id: podcast.id)' "$channel"; then exit 1; fi
grep -q 'ChannelPinButton(pinned: Reference' "$channel"
if ! grep -q 'struct ChannelPinButton:' "$src/UI/NavigationPins.swift"; then
cat >>"$channel" <<'SWIFT'

struct ChannelPinButton: View {
    let pinned: Bool
    let accent: Color
    let action: () -> Void

    var body: some View {
        let hint = pinned ? Text("移出导航") : Text("固定到主导航")
        Button(action: action) {
            Image(systemName: pinned ? "pin.fill" : "pin")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(pinned ? accent : Color.secondary)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .fixedSize()
        .help(hint)
        .accessibilityLabel(hint)
        .accessibilityAddTraits(pinned ? .isSelected : [])
    }
}
SWIFT
fi
cat >>"$channel" <<'SWIFT'

extension PodcastDetailView {
    @MainActor init(offline podcast: Podcast, items: [Episode], picking: Bool = false, unavailable: Bool = false) {
        self.init(podcast: podcast)
        _episodes = State(initialValue: items)
        _sourceUnavailable = State(initialValue: unavailable)
        let batch = EpisodeSelection()
        if picking {
            batch.selecting = true
            batch.picked = [items[0].id, items[2].id]
        }
        _selection = StateObject(wrappedValue: batch)
    }
}
SWIFT
cat >>"$src/UI/NoteReplay.swift" <<'SWIFT'

extension NoteReplaySheet {
    init(offlineSelection: [String]) {
        self.init()
        _ids = State(initialValue: offlineSelection)
    }
}
@MainActor func referenceReplay(_ ids: [String]) -> some View {
    NoteReplaySheet(offlineSelection: ids)
}
SWIFT
cat >>"$src/UI/TimeBudget.swift" <<'SWIFT'

@MainActor func referenceBudget() -> some View { TimeBudgetSheet() }
SWIFT
# Only render preloaded guest views. Remove both QR tasks in the disposable
# copy before mounting the pane, including the poll triggered by a test key.
# Resolve loginDialog inside body, after SwiftUI installs its environment.
bili="$src/UI/BilibiliFollowSheet.swift"
sed -i '' 's/^        if let profile {$/        if !embedded { loginDialog } else if let profile {/' "$bili"
grep -q 'if !embedded { loginDialog }' "$bili"
# Do not start the profile request. Use the actual profile view with two offline rows.
sed -i '' '/^                \.task(id: profile.mid) { await openUp(profile) }$/d' "$bili"
if grep -Fq '.task(id: profile.mid)' "$bili"; then exit 1; fi
sed -i '' '
/^        \.task(id: qrRefresh) {$/,/^        }$/d
/^        \.task(id: qr?.qrcodeKey) { await pollLoop() }$/d
' "$bili"
if grep -Eq 'qrcodeGenerate|task.*pollLoop' "$bili"; then exit 1; fi
sms="$src/UI/SmsLoginView.swift"
sed -i '' '
s/@State private var captchaKey = ""/@State private var captchaKey = Reference.codeEntry ? "offline" : ""/
s/@State private var remaining = 0/@State private var remaining = Reference.codeEntry ? 60 : 0/
' "$sms"
grep -q 'captchaKey = Reference.codeEntry' "$sms"
cat >>"$bili" <<'SWIFT'

extension BilibiliFollowSheet {
    init(offlineCreator: BiliUser, uploads: [Episode]) {
        self.init(embedded: true, profile: offlineCreator)
        _upVideos = State(initialValue: uploads)
    }
    init(offlineQR: String) {
        self.init(embedded: false)
        _loginMode = State(initialValue: .qr)
        _qr = State(initialValue: QrLogin(url: offlineQR, qrcodeKey: "offline"))
        _qrMessage = State(initialValue: "离线样例 · 无法登录")
    }
    init(offlineVideos: [Episode], sms: Bool = false, search: String = "") {
        self.init(embedded: !sms)
        _hot = State(initialValue: offlineVideos)
        _query = State(initialValue: search)
        _searched = State(initialValue: !search.isEmpty)
        _results = State(initialValue: offlineVideos.filter { $0.podcastTitle.contains(search) })
        _loginMode = State(initialValue: .sms)
    }
}
SWIFT
# 仅替换临时副本的初始状态，复用正式视图的导航、滚动和布局。禁止访问实际账号。
# Match the temporary Radio Browser directory in interaction.js. Skip the
# launch task in this disposable source tree so no directory request can run.
radio="$src/UI/RadioView.swift"
sed -i '' '/^        \.task { await loadPopular() }$/d' "$radio"
if grep -Fq '.task { await loadPopular() }' "$radio"; then exit 1; fi
cat >>"$radio" <<'SWIFT'

extension RadioView {
    init(offlinePopular: [Station]) {
        _popular = State(initialValue: offlinePopular)
    }
}
SWIFT
music="$src/UI/OnlineMusicView.swift"
sed -i '' 's/@State private var cloud = MusicSearchState()/@State private var cloud = MusicSearchState(query: Reference.query, items: Reference.results)/;s/@State private var categories: \[NeteaseSource.Category\]?$/@State private var categories: [NeteaseSource.Category]? = Reference.tags/;s/@State private var expanded: Bool?$/@State private var expanded: Bool? = Reference.tags == nil ? nil : true/' "$music"
# 离屏 NSHostingView 偶尔只滚动了指示器，正文仍停在首页。
# 固定采集目标子视图，复用原有标签、焦点环境和内容布局。横向手势另由桌面交互测试验证。
sed -i '' 's/^            pages$/            if Reference.musicTab == 2 { musicPageContent(2, mine()).onAppear { scroll.page = 2 } } else if Reference.musicTab == 1 { musicPageContent(1, local()).onAppear { scroll.page = 1 } } else { pages }/' "$music"
for field in Reference.musicTab Reference.query Reference.tags Reference.results; do grep -Fq "$field" "$music"; done
# Render the real login sheet with a non-login fixture matching interaction.js.
# The reference copy must never ask the provider for a key or poll it.
sed -i '' '
s/^private struct NeteaseLoginView:/struct NeteaseLoginView:/
s|@State private var key: String?$|@State private var key: String? = "https://example.invalid/preview/2"|
s|Self.qrImage("https://music.163.com/login?codekey=.*") {|Self.qrImage(key) {|
s/Text(statusText)/Text(verbatim: "离线样例 · 无法登录")/
/^        \.task(id: nonce) {$/,/^        }$/d
' "$music"
grep -Fq 'Self.qrImage(key)' "$music"
grep -Fq 'https://example.invalid/preview/2' "$music"
if grep -Fq 'env.netease.qrKey()' "$music"; then exit 1; fi
cat >>"$music" <<'SWIFT'

extension MusicDiscovery {
    init(offlineSongs: [Episode]) {
        self.init(root: .playlist(id: "600", title: "通勤 · 清晨的第一班车"))
        _content = State(initialValue: .songs(offlineSongs))
    }
    init(offlineLists: [String], personal: Bool) {
        self.init(root: personal ? .cloud : .lists)
        if personal {
            let items = offlineLists.enumerated().map { index, title in
                NeteaseSource.Collection(id: String(600+index), name: title, liked: index == 0, subscribed: index == 2)
            }
            _content = State(initialValue: .library(items))
        } else {
            let items = offlineLists.enumerated().map { index, title in
                NeteaseSource.Selection(id: String(600+index), title: title, cover: "", count: 7)
            }
            _content = State(initialValue: .lists(items))
        }
    }
}
SWIFT
# Use the production music pager and scrolling code with the same synthetic
# timestamps as continuous.js. Only change the disposable copy's initial state.
library="$src/UI/MusicLibraryView.swift"
sed -i '' 's/@State private var page = 0$/@State private var page = Reference.showLyrics ? 1 : 0/;s/guard active, loading else { return }$/guard active, loading else { return }; if Reference.showLyrics { lines = Reference.guideCues; loading = false; return }/' "$library"
grep -Fq 'Reference.showLyrics ? 1' "$library"
grep -Fq 'lines = Reference.guideCues' "$library"
# Render metadata only. Do not prepare an AVPlayer item.
cat >>"$src/Playback/PlayerController.swift" <<'SWIFT'

extension PlayerController {
    func offlineManualQueue(_ source: [Episode], extra: Episode, stop: Bool) {
        offlinePlayback(source[0], at: 0)
        queue = source
        queueIndex = 0
        activeListTag = ListTag.fav
        userQueue = [extra, source[1], source[3]]
        sleepEndOfEpisode = stop
    }
    func offlineQueue(_ songs: [Episode]) {
        musicQueue = songs
        current = songs.first
    }
    func offlineTick(_ milliseconds: Int) { positionMs = milliseconds }
    func offlinePlayback(_ item: Episode, at seconds: Int, last: Bool = false) {
        current = item
        positionMs = seconds * 1000
        durationMs = item.durationSec * 1000
        hasPrev = last
        hasNext = !last
        userQueue = item.isMusic ? [] : [item, item]
    }
}
SWIFT
cat >>"$src/Data/ChapterStore.swift" <<'SWIFT'

extension ChapterStore {
    func offlineChapters(_ item: Episode) {
        episodeId = item.id
        chapters = [Chapter(startMs: 2000, title: "第一章"), Chapter(startMs: 6000, title: "第二章"),
                    Chapter(startMs: 23000, title: "第三章")]
        state = .done
    }
}
SWIFT
cp desktop/tests/reference/Reference.swift "$src/"
swift build --package-path "$work" --product Reverb
if [[ ${1:-} == --compile-only ]]; then exit 0; fi
# These stores expect a disposable macOS account, never a developer's real profile.
[[ ${GITHUB_ACTIONS:-} == true && ${REVERB_RUNNER_KIND:-} == github-hosted ]]
mkdir -p desktop/build/macos-reference
# Disallow IP connections during rendering, including future on-appear loaders.
sandbox-exec -p '(version 1)(allow default)(deny network-outbound (remote ip "*:*"))' \
  "$work/.build/debug/Reverb" "$PWD/desktop/build/macos-reference" "$PWD/shared/guide/guide_intro.m4a" -AppleLanguages '(zh-Hans)' -AppleLocale zh_CN
