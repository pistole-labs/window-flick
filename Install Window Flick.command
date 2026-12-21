#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
stage_root=""
previous=""
backup=""
old_moved=0
committed=0
finish_setup() {
    local code=$?
    trap - EXIT
    if [[ $code -ne 0 && $old_moved -eq 1 && $committed -eq 0 ]]; then
        if [[ ! -e "$previous" && ! -L "$previous" ]]; then
            if mv "$backup" "$previous"; then
                echo "Previous installation restored."
            else
                echo "Your previous app is preserved at: $backup"
            fi
        else
            echo "Your previous app is preserved at: $backup"
        fi
    fi
    if [[ -n "$stage_root" && -d "$stage_root" ]]; then
        rm -rf -- "$stage_root"
    fi
    if [[ $code -ne 0 ]]; then
        echo
        echo "Setup stopped. Copy the error above if you need help."
        if [[ -t 0 ]]; then read -r -p "Press Return to close." || true; fi
    fi
    exit "$code"
}
trap finish_setup EXIT
if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "Please run this setup on your Mac."
    exit 1
fi
major_version="$(/usr/bin/sw_vers -productVersion | /usr/bin/cut -d. -f1)"
if (( major_version < 13 )); then
    echo "This build targets macOS 13 Ventura or newer."
    exit 1
fi
if ! /usr/bin/xcrun --find swiftc >/dev/null 2>&1; then
    echo "Installing Apple's free Command Line Tools is a one-time step."
    echo "Accept Apple's installer, wait for it to finish, then run this file again."
    /usr/bin/xcode-select --install || true
    exit 2
fi
if /usr/bin/pgrep -x WindowFlick >/dev/null || /usr/bin/pgrep -x ScreenShooter >/dev/null || /usr/bin/pgrep -x Gridlet >/dev/null; then
    echo "Quit Window Flick or any earlier Screen Shooter or Gridlet version, then run setup again."
    exit 1
fi
/bin/bash ./build.sh
apps="$HOME/Applications"
destination="$apps/Window Flick.app"
legacy="$apps/Screen Shooter.app"
if [[ -L "$apps" ]]; then
    echo "The Applications folder is a symbolic link. Setup cannot continue safely."
    exit 1
fi
mkdir -p "$apps"
# Prepare and verify the entire new app before moving an existing installation.
stage_root="$(mktemp -d "$apps/.WindowFlick-install.XXXXXX")"
/usr/bin/ditto "build/Window Flick.app" "$stage_root/Window Flick.app"
/usr/bin/codesign --verify --strict "$stage_root/Window Flick.app"

# Upgrade only one verified bundle. Never overwrite an unrelated file or follow
# a symlink. A failed migration restores the old app under its original name.
if [[ -e "$destination" || -L "$destination" ]]; then
    previous="$destination"
    backup_name="Window-Flick"
elif [[ -e "$legacy" || -L "$legacy" ]]; then
    previous="$legacy"
    backup_name="Screen-Shooter"
fi
if [[ -n "$previous" ]]; then
    plist="$previous/Contents/Info.plist"
    if [[ -L "$previous" || -L "$previous/Contents" || -L "$plist" || ! -f "$plist" ]]; then
        echo "Cannot verify the existing installation at $previous. Move it before installing."
        exit 1
    fi
    bundle_id="$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$plist" 2>/dev/null || true)"
    if [[ "$bundle_id" != "local.gridlet.windowmanager" ]]; then
        echo "A different app already exists at $previous. Move it before installing."
        exit 1
    fi
    backup="$apps/$backup_name-backup-$(date +%Y%m%d-%H%M%S)-$$.app"
    if [[ -e "$backup" || -L "$backup" ]]; then
        echo "Backup destination already exists. No app was changed."
        exit 1
    fi
    mv "$previous" "$backup"
    old_moved=1
fi
if [[ -e "$destination" || -L "$destination" ]]; then
    echo "The destination changed during installation. Setup stopped."
    exit 1
fi
mv "$stage_root/Window Flick.app" "$destination"
committed=1
if [[ $old_moved -eq 1 ]]; then echo "Previous version backed up to: $backup"; fi
if ! /usr/bin/open "$destination"; then
    echo "Installation succeeded. Open Window Flick manually from your home Applications folder."
fi
echo
echo "Window Flick is installed in your home Applications folder."
echo "Allow it in System Settings → Privacy & Security → Accessibility."
echo "Then select a window and press Control + Option + Space."
if [[ -t 0 ]]; then read -r -p "Press Return to close this setup window." || true; fi
