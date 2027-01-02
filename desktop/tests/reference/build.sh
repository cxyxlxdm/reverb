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
cat >>"$src/UI/TimeBudget.swift" <<'SWIFT'

@MainActor func referenceBudget() -> some View { TimeBudgetSheet() }
SWIFT
# Preload the guest list before the view appears. Rendering the SMS picker
# directly avoids mounting the QR pane, which would request a live login.
# Resolve loginDialog inside body, after SwiftUI installs its environment.
bili="$src/UI/BilibiliFollowSheet.swift"
sed -i '' 's/^        if let profile {$/        if !embedded { loginDialog } else if let profile {/' "$bili"
grep -q 'if !embedded { loginDialog }' "$bili"
cat >>"$bili" <<'SWIFT'

extension BilibiliFollowSheet {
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
music="$src/UI/OnlineMusicView.swift"
sed -i '' 's/@State private var cloud = MusicSearchState()/@State private var cloud = MusicSearchState(query: Reference.query, items: Reference.results)/;s/@State private var categories: \[NeteaseSource.Category\]?$/@State private var categories: [NeteaseSource.Category]? = Reference.tags/;s/@State private var expanded: Bool?$/@State private var expanded: Bool? = Reference.tags == nil ? nil : true/' "$music"
# 离屏窗口首次布局可能把 scrollPosition 回写成第 0 页。等待布局完成后定位指定标签。
sed -i '' 's/reader.scrollTo(selected, anchor: .center)/try? await Task.sleep(nanoseconds: 100_000_000); selected = Reference.musicTab; reader.scrollTo(Reference.musicTab, anchor: .center)/' "$music"
for field in Reference.musicTab Reference.query Reference.tags Reference.results; do grep -Fq "$field" "$music"; done
cat >>"$music" <<'SWIFT'

extension MusicDiscovery {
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
cp desktop/tests/reference/Reference.swift "$src/"
swift build --package-path "$work" --product Reverb
if [[ ${1:-} == --compile-only ]]; then exit 0; fi
# These stores expect a disposable macOS account, never a developer's real profile.
[[ ${GITHUB_ACTIONS:-} == true && ${REVERB_RUNNER_KIND:-} == github-hosted ]]
mkdir -p desktop/build/macos-reference
# Disallow IP connections during rendering, including future on-appear loaders.
sandbox-exec -p '(version 1)(allow default)(deny network-outbound (remote ip "*:*"))' \
  "$work/.build/debug/Reverb" "$PWD/desktop/build/macos-reference" -AppleLanguages '(zh-Hans)' -AppleLocale zh_CN
