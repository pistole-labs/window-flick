#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
stage_root=""
destination=""
backup=""
old_moved=0
committed=0
finish_setup() {
    local code=$?
    trap - EXIT
    if [[ $code -ne 0 && $old_moved -eq 1 && $committed -eq 0 ]]; then
        if [[ ! -e "$destination" && ! -L "$destination" ]]; then
            if mv "$backup" "$destination"; then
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
if /usr/bin/pgrep -x ScreenShooter >/dev/null || /usr/bin/pgrep -x Gridlet >/dev/null; then
    echo "Quit Screen Shooter from its menu-bar icon first, then run setup again."
    exit 1
fi
/bin/bash ./build.sh
destination="$HOME/Applications/Screen Shooter.app"
mkdir -p "$HOME/Applications"
if [[ -L "$destination" ]]; then
    echo "The install location is a symbolic link. Move it before installing."
    exit 1
fi
if [[ -e "$destination" ]]; then
    bundle_id="$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$destination/Contents/Info.plist" 2>/dev/null || true)"
    if [[ "$bundle_id" != "local.gridlet.windowmanager" ]]; then
        echo "A different app already exists at $destination. Move it before installing."
        exit 1
    fi
    backup="$HOME/Applications/Screen-Shooter-backup-$(date +%Y%m%d-%H%M%S)-$$.app"
    if [[ -e "$backup" || -L "$backup" ]]; then
        echo "Backup destination already exists; no app was changed."
        exit 1
    fi
fi
# Prepare and verify the entire new app before moving an existing installation.
stage_root="$(mktemp -d "$HOME/Applications/.ScreenShooter-install.XXXXXX")"
/usr/bin/ditto "build/Screen Shooter.app" "$stage_root/Screen Shooter.app"
/usr/bin/codesign --verify --strict "$stage_root/Screen Shooter.app"
if [[ -e "$destination" ]]; then
    mv "$destination" "$backup"
    old_moved=1
fi
mv "$stage_root/Screen Shooter.app" "$destination"
committed=1
if [[ $old_moved -eq 1 ]]; then echo "Previous version backed up to: $backup"; fi
if ! /usr/bin/open "$destination"; then
    echo "Installation succeeded. Open Screen Shooter manually from your home Applications folder."
fi
echo
echo "Screen Shooter is installed in your home Applications folder."
echo "Allow it in System Settings → Privacy & Security → Accessibility."
echo "Then select a window and press Control + Option + Space."
if [[ -t 0 ]]; then read -r -p "Press Return to close this setup window." || true; fi
