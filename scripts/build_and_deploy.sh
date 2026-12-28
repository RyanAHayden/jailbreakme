#!/usr/bin/env bash
set -euo pipefail

# ------------------------------------------------------------
# Build the unsigned IPA (the same steps as .github/workflows)
# ------------------------------------------------------------
cd "$(dirname "$0")/.."   # repo root

xcodebuild \
  -project ios/JailbreakMe.xcodeproj \
  -scheme JailbreakMe \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO

# Package IPA
mkdir -p build/ipa/Payload
cp -R build/DerivedData/Build/Products/Release-iphoneos/JailbreakMe.app build/ipa/Payload/
(cd build/ipa && zip -qr ../JailbreakMe.ipa Payload)

echo "✅ Built unsigned IPA at $(pwd)/build/JailbreakMe.ipa"

# ------------------------------------------------------------
# Deploy to the iPhone via ifizbox (uses ipa‑send under the hood)
# ------------------------------------------------------------
if command -v ipa-send >/dev/null; then
  ipa-send "$(pwd)/build/JailbreakMe.ipa" \
    --notes "Agent‑runner build – SliderBridge ready" \
    --icon ios/JailbreakMe/Assets.xcassets/AppIcon.appiconset/AppIcon.png
else
  echo "⚠️ ipa‑send not found – you can manually copy the IPA to ~/repos/ipa-source and install via the ifizbox app."
fi

# Done
echo "🚀 Runner task finished. Install the IPA on your iPhone 15 Pro (if not already) and test the slider."