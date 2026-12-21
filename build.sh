#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "Window Flick must be built on a Mac (macOS 13 or newer)."
    exit 1
fi
if ! /usr/bin/xcrun --find swiftc >/dev/null 2>&1; then
    echo "Apple's free Command Line Tools are needed. Run xcode-select --install,"
    echo "complete Apple's installer, then run setup again. Full Xcode is not required."
    exit 2
fi
# Keep compiler caches inside the checkout so sandboxed builds do not need home-cache access.
mkdir -p build/module-cache
export CLANG_MODULE_CACHE_PATH="$PWD/build/module-cache"
export SWIFT_MODULECACHE_PATH="$PWD/build/module-cache"
signing_identity="${WINDOW_FLICK_SIGNING_IDENTITY:-${SCREEN_SHOOTER_SIGNING_IDENTITY:--}}"
if [[ "$signing_identity" != "-" && "$signing_identity" != "Developer ID Application:"* ]]; then
    echo "Use a Developer ID Application identity, or leave the identity unset for a local development build."
    exit 1
fi
sdk_path="$(/usr/bin/xcrun --sdk macosx --show-sdk-path)"
swift_path="$(/usr/bin/xcrun --find swiftc)"
echo "Checking placements, cycling, and shortcut settings…"
"$swift_path" -swift-version 5 -sdk "$sdk_path" Sources/Geometry.swift Sources/Motion.swift Sources/Settings.swift Tests/main.swift -o build/LayoutTests -framework AppKit -framework Carbon
./build/LayoutTests > build/test-results.txt
tail -n 1 build/test-results.txt
build_root="$(mktemp -d "$PWD/build/.compile.XXXXXX")"
trap 'rm -rf -- "$build_root"' EXIT
app_path="$build_root/Window Flick.app"
mkdir -p "$app_path/Contents/MacOS" "$app_path/Contents/Resources"
cp Info.plist "$app_path/Contents/Info.plist"
cp Resources/WindowFlick.icns "$app_path/Contents/Resources/WindowFlick.icns"
echo "Compiling for Apple silicon…"
"$swift_path" -swift-version 5 -O -sdk "$sdk_path" -target arm64-apple-macosx13.0 Sources/*.swift -o build/WindowFlick-arm64 -framework AppKit -framework Carbon -framework ApplicationServices -framework ServiceManagement
echo "Compiling for Intel…"
"$swift_path" -swift-version 5 -O -sdk "$sdk_path" -target x86_64-apple-macosx13.0 Sources/*.swift -o build/WindowFlick-x86_64 -framework AppKit -framework Carbon -framework ApplicationServices -framework ServiceManagement
/usr/bin/lipo -create build/WindowFlick-arm64 build/WindowFlick-x86_64 -output "$app_path/Contents/MacOS/WindowFlick"
/usr/bin/plutil -lint "$app_path/Contents/Info.plist"
# No Hardened Runtime exceptions: no JIT, unsigned executable memory, debugger
# entitlement, or disabled library validation. Local builds are explicitly ad hoc.
if [[ "$signing_identity" == "-" ]]; then
    /usr/bin/codesign --force --sign - --options runtime --timestamp=none --identifier local.gridlet.windowmanager "$app_path"
else
    /usr/bin/codesign --force --sign "$signing_identity" --options runtime --timestamp --identifier local.gridlet.windowmanager "$app_path"
fi
python3 scripts/verify-security.py "$app_path"
/usr/bin/codesign --verify --strict "$app_path"
if [[ -e "build/Window Flick.app" || -L "build/Window Flick.app" ]]; then
    if [[ -L "build/Window Flick.app" ]]; then echo "Refusing to replace a symbolic link at build/Window Flick.app"; exit 1; fi
    rm -rf -- "build/Window Flick.app"
fi
mv "$app_path" "build/Window Flick.app"
echo "Built: $PWD/build/Window Flick.app"
