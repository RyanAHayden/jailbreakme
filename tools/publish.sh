#!/usr/bin/env bash
# Build the unsigned IPA and publish it to the shared tailnet app source via ipa-send.
# Run automatically by agent-runner after each merge ([hooks] merge in runner.toml).
set -euo pipefail
cd "$(dirname "$0")/.."
export SWIFT_TOOLCHAIN=${SWIFT_TOOLCHAIN:-$HOME/.local/share/swift/swift-6.4.2-RELEASE-ubuntu24.04}
export IOS_SDK=${IOS_SDK:-$HOME/.local/share/ios-sdk/iPhoneOS27.1.sdk}

inputs=(
  ios
  index.html
  info.html
  app.js
  style.css
  ios.js
  scroller.js
  bg.jpg
  back.svg
  back-pressed.svg
  apple-touch-icon.png
  favicon.png
  icon.svg
  manifest.json
)
state=$(git rev-parse --path-format=absolute --git-common-dir)/jailbreakme-published
head=$(git rev-parse HEAD)
last=$(cat "$state" 2>/dev/null || true)

if [ -n "$last" ] && git diff --quiet "$last" "$head" -- "${inputs[@]}" 2>/dev/null; then
  echo "publish: app unchanged since ${last:0:7}; nothing to do"
  exit 0
fi

notes=$(git log --no-merges -n 20 --format='- %s' ${last:+"$last..$head"} -- "${inputs[@]}" 2>/dev/null || true)
ios/build.sh --unsigned
ipa-send ios/build/JailbreakMe-unsigned.ipa \
  --icon ios/JailbreakMe/Assets.xcassets/AppIcon.appiconset/AppIcon.png \
  --about "JailbreakMe lock-screen iOS app." \
  --notes="Development build.
${notes:-New build.}"
printf '%s\n' "$head" > "$state"
