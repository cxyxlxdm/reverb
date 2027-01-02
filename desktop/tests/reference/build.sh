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
    init(offlineVideos: [Episode], sms: Bool = false) {
        self.init(embedded: !sms)
        _hot = State(initialValue: offlineVideos)
        _loginMode = State(initialValue: .sms)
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
