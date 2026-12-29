#!/usr/bin/env bash
# Build JailbreakMe for iphoneos arm64 on Linux (no Mac, no Xcode), matching ~/repos/openwhispr-local/ios/build.sh.
#
#   ios/build.sh --unsigned  compile, link, bundle -> ios/build/JailbreakMe-unsigned.ipa (default)
#   ios/build.sh --compile   compile and link only (tools/check.sh)
#   ios/build.sh --probe     exit 0 if the toolchain is ready, else print what is missing and exit 3
#
# Env:
#   SWIFT_TOOLCHAIN  swift.org Linux toolchain matching the SDK (dir holding usr/bin/swiftc; default: via PATH)
#   IOS_SDK          iPhoneOS.sdk extracted from Xcode (required)
#   LD64_LLD         ld64.lld binary (default: rustup's gcc-ld/ld64.lld, then ld64.lld on PATH)
#   RCODESIGN        rcodesign binary for ad-hoc signing (default: PATH, then ~/.cargo/bin/rcodesign)
set -euo pipefail
cd "$(dirname "$0")"
mode=${1:---unsigned}
case $mode in --unsigned|--compile|--probe) ;; *) echo "usage: build.sh [--unsigned|--compile|--probe]" >&2; exit 2 ;; esac

missing=()
tc=${SWIFT_TOOLCHAIN:-}
if [ -z "$tc" ] && command -v swiftc >/dev/null 2>&1; then
  tc=$(dirname "$(dirname "$(dirname "$(readlink -f "$(command -v swiftc)")")")")
fi
swiftc=$tc/usr/bin/swiftc
[ -n "$tc" ] && [ -x "$swiftc" ] || missing+=("swiftc (set SWIFT_TOOLCHAIN to a swift.org 6.4.x toolchain)")

sdk=${IOS_SDK:-}
if [ -z "$sdk" ]; then missing+=("IOS_SDK (point it at an iPhoneOS.sdk)")
elif [ ! -d "$sdk" ]; then missing+=("IOS_SDK=$sdk (not a directory)"); fi

lld=${LD64_LLD:-$(rustc --print sysroot 2>/dev/null || true)/lib/rustlib/x86_64-unknown-linux-gnu/bin/gcc-ld/ld64.lld}
[ -x "$lld" ] || lld=$(command -v ld64.lld || true)
[ -n "$lld" ] || missing+=("ld64.lld (rustup's, or set LD64_LLD)")

rcodesign=${RCODESIGN:-$(command -v rcodesign || echo "$HOME/.cargo/bin/rcodesign")}
[ -x "$rcodesign" ] || missing+=("rcodesign (cargo install apple-codesign, or set RCODESIGN)")

for t in clang python3 zip; do command -v "$t" >/dev/null 2>&1 || missing+=("$t"); done
if [ ${#missing[@]} -gt 0 ]; then
  printf 'ios build: missing %s\n' "${missing[@]}" >&2
  exit 3
fi
[ "$mode" = --probe ] && exit 0

name=JailbreakMe
bundle_id=dev.jailbreakme.app
version=1.0
build_num=${BUILD_NUM:-$(git rev-list --count HEAD 2>/dev/null || echo 1)}
min=15.0
target=arm64-apple-ios$min
out=build
mkdir -p "$out"

# Clang's module cache records its absolute path; reset it if the worktree moved.
if [ -d "$out/modules" ] && [ "$(cat "$out/modules/.path" 2>/dev/null || true)" != "$PWD/$out/modules" ]; then
  rm -rf "$out/modules"
fi
mkdir -p "$out/modules"
printf '%s' "$PWD/$out/modules" > "$out/modules/.path"

# The ubuntu24.04 Swift toolchain expects libncurses.so.6; Arch ships only the wide variant.
if [[ "$(ldd "$swiftc" 2>/dev/null || true)" == *'libncurses.so.6 => not found'* ]]; then
  mkdir -p "$out/libshim"
  ln -sf /usr/lib/libncursesw.so.6 "$out/libshim/libncurses.so.6"
  export LD_LIBRARY_PATH=$PWD/$out/libshim${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}
fi

# Resource dir with only SwiftShims and clang headers so Linux Glibc module maps do not clash with the iOS SDK.
rd=$out/resource
mkdir -p "$rd"
rm -rf "$rd/shims"
cp -r "$tc/usr/lib/swift/shims" "$rd/shims"
ln -sfn "$tc/usr/lib/swift/clang" "$rd/clang"

"$swiftc" -parse-as-library -O -wmo -swift-version 5 -runtime-compatibility-version none \
  -target "$target" -sdk "$sdk" -resource-dir "$rd" -I "$rd/shims" -module-cache-path "$out/modules" \
  -Xcc -Wno-nullability-completeness -Xcc -Wno-nullability-inferred-on-nested-type \
  -module-name "$name" -c JailbreakMe/*.swift -o "$out/$name.o"

# __isPlatformVersionAtLeast backs Swift availability checks without Apple's compiler-rt.
cat > "$out/availability.c" <<'EOF'
#include <stdint.h>
typedef struct { uint32_t platform; uint32_t version; } dyld_build_version_t;
extern _Bool _availability_version_check(uint32_t count, dyld_build_version_t versions[]);
int32_t __isPlatformVersionAtLeast(uint32_t platform, uint32_t major, uint32_t minor, uint32_t subminor) {
  dyld_build_version_t v = {platform, (major << 16) | ((minor & 0xff) << 8) | (subminor & 0xff)};
  return _availability_version_check(1, &v);
}
EOF
clang -target "$target" -isysroot "$sdk" -O2 -c "$out/availability.c" -o "$out/availability.o"

clang -target "$target" -isysroot "$sdk" -fuse-ld=lld --ld-path="$lld" \
  "$out/$name.o" "$out/availability.o" \
  -L "$sdk/usr/lib/swift" -Wl,-rpath,/usr/lib/swift -Wl,-dead_strip -Wl,-adhoc_codesign \
  -o "$out/$name"

[ "$mode" = --compile ] && exit 0

web_assets=(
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

ipa_dir=$out/ipa
app=$ipa_dir/Payload/$name.app
rm -rf "$ipa_dir" "$out/$name-unsigned.ipa"
mkdir -p "$app/Web"

cp "$out/$name" "$app/$name"
chmod 0755 "$app/$name"
"$rcodesign" sign "$app/$name" >/dev/null 2>"$out/rcodesign.log" || { cat "$out/rcodesign.log" >&2; exit 1; }

for f in "${web_assets[@]}"; do
  cp "../$f" "$app/Web/$f"
done
cp JailbreakMe/Assets.xcassets/AppIcon.appiconset/AppIcon.png "$app/AppIcon.png"
printf 'APPL????' > "$app/PkgInfo"

python3 - JailbreakMe/Info.plist "$app/Info.plist" "$name" "$bundle_id" "$version" "$build_num" "$min" <<'PY'
import plistlib, sys

src, dst, name, bundle_id, version, build_num, min_ios = sys.argv[1:]
subs = {
    "$(DEVELOPMENT_LANGUAGE)": "en",
    "$(EXECUTABLE_NAME)": name,
    "$(PRODUCT_BUNDLE_IDENTIFIER)": bundle_id,
    "$(PRODUCT_NAME)": name,
    "$(PRODUCT_BUNDLE_PACKAGE_TYPE)": "APPL",
    "$(MARKETING_VERSION)": version,
    "$(CURRENT_PROJECT_VERSION)": build_num,
}

def replace(obj):
    if isinstance(obj, str):
        for k, v in subs.items():
            obj = obj.replace(k, v)
        return obj
    if isinstance(obj, list):
        return [replace(x) for x in obj]
    if isinstance(obj, dict):
        return {k: replace(v) for k, v in obj.items()}
    return obj

with open(src, "rb") as f:
    info = replace(plistlib.load(f))

info.setdefault("MinimumOSVersion", min_ios)
info.setdefault("CFBundleSupportedPlatforms", ["iPhoneOS"])
info.setdefault("DTPlatformName", "iphoneos")
info.setdefault("UIDeviceFamily", [1, 2])
info.setdefault("UIRequiredDeviceCapabilities", ["arm64"])
info.setdefault("CFBundleIcons", {
    "CFBundlePrimaryIcon": {
        "CFBundleIconFiles": ["AppIcon"],
    }
})

with open(dst, "wb") as f:
    plistlib.dump(info, f, fmt=plistlib.FMT_XML)
PY

(cd "$ipa_dir" && zip -qr "../$name-unsigned.ipa" Payload)
echo "$out/$name-unsigned.ipa ($(du -h "$out/$name-unsigned.ipa" | cut -f1))"
