#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
# Retain the existing release configuration for maintainers upgrading to Window Flick.
export WINDOW_FLICK_SIGNING_IDENTITY="${WINDOW_FLICK_SIGNING_IDENTITY:-${SCREEN_SHOOTER_SIGNING_IDENTITY:-}}"
WINDOW_FLICK_NOTARY_PROFILE="${WINDOW_FLICK_NOTARY_PROFILE:-${SCREEN_SHOOTER_NOTARY_PROFILE:-}}"
: "${WINDOW_FLICK_SIGNING_IDENTITY:?Set a Developer ID Application certificate identity.}"
: "${WINDOW_FLICK_NOTARY_PROFILE:?Set the name of an existing notarytool Keychain profile.}"
if [[ "$WINDOW_FLICK_SIGNING_IDENTITY" != "Developer ID Application:"* ]]; then
    echo "Public releases require a Developer ID Application certificate."
    exit 1
fi
bash build.sh
app_path="$PWD/build/Window Flick.app"
python3 scripts/verify-security.py "$app_path" --require-developer-id
release_root="$(mktemp -d "$PWD/build/.release.XXXXXX")"
trap 'rm -rf -- "$release_root"' EXIT
upload="$release_root/upload.zip"
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$app_path" "$upload"
result="$release_root/notarization.json"
/usr/bin/xcrun notarytool submit "$upload" --keychain-profile "$WINDOW_FLICK_NOTARY_PROFILE" --wait --output-format json > "$result"
python3 - "$result" <<'PY'
import json, sys
result = json.load(open(sys.argv[1]))
if result.get('status') != 'Accepted':
    raise SystemExit('Apple did not accept this release: ' + str(result.get('status')))
print('Apple accepted notarization submission ' + result['id'])
PY
/usr/bin/xcrun stapler staple "$app_path"
python3 scripts/verify-security.py "$app_path" --require-developer-id --require-notarized
version="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app_path/Contents/Info.plist")"
mkdir -p releases
archive="Window-Flick-${version}-Notarized-Mac.zip"
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$app_path" "$release_root/$archive"
/bin/cp "$result" "$release_root/notarization-receipt.json"
/bin/mv "$release_root/$archive" "releases/$archive"
/bin/mv "$release_root/notarization-receipt.json" "releases/${archive%.zip}-receipt.json"
(cd releases && /usr/bin/shasum -a 256 "$archive" > "${archive}.sha256")
echo "Verified notarized release: $PWD/releases/$archive"
