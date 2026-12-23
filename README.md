<p align="center">
  <img src="Resources/WindowFlick.png" width="144" height="144" alt="Window Flick app icon">
</p>

<h1 align="center">Window Flick</h1>

<p align="center">
  Move, snap, and maximize Mac windows across displays with five customizable keyboard shortcuts.
</p>

<p align="center">
  <a href="https://github.com/pistole-labs/window-flick/releases/download/v2.4.1/Window-Flick-2.4.1-Notarized-Mac.zip"><strong>Download Window Flick 2.4.1</strong></a> ·
  <a href="https://window-flick.pistolelabs-8430.chatgpt.site/">Website</a> ·
  <a href="https://window-flick.pistolelabs-8430.chatgpt.site/guides">Guides</a> ·
  <a href="LICENSE">MIT license</a>
</p>

Window Flick lives in your menu bar. Press **Control + Option + →** to snap your window to the right half of the screen. Press it again to move to the display on the right.

## Install on macOS 13 or later

1. [Download Window Flick for Mac](https://github.com/pistole-labs/window-flick/releases/download/v2.4.1/Window-Flick-2.4.1-Notarized-Mac.zip). Open the ZIP if your browser hasn’t expanded it.
2. Quit any running copy. Drag **Window Flick** into **Applications**, open it there and look for the window icon in your menu bar.
3. Enable **Window Flick** in **System Settings → Privacy & Security → Accessibility**. Select a Finder window and press **Control + Option + →**.

This ZIP contains the universal Mac app for Apple silicon and Intel, signed with Developer ID and notarized by Apple. macOS may ask for Accessibility access again after an update.

**Upgrading from Screen Shooter?** Turn off **Open at login** in the old app and quit it first. Window Flick keeps your shortcuts. Re-enable **Open at login** in Window Flick if you use it.

## Shortcuts

| Press Control + Option with | Action |
| --- | --- |
| ↑ | Maximize on the topmost display |
| ↓ | Maximize on the bottommost display |
| → | Snap right. Press again to move to the next display on the right. |
| ← | Snap left. Press again to move to the next display on the left. |
| Space | Cycle through top, bottom, right half, and left half for this window. |

On one display, both up and down maximize the window. Maximize keeps the menu bar and Dock available. With more than one display, the directions follow the arrangement in macOS Display settings.

Use **Settings** in the menu bar to change shortcuts or enable **Open at login**. Select a shortcut field and enter a combination that includes Control or Command. Escape cancels the change and Delete clears the shortcut.

## Troubleshooting and privacy

Try a resizable window outside full-screen mode. Some apps have a minimum width that limits how far they can shrink. If shortcuts stop working after an update, check the Accessibility entry for the installed copy.

Window Flick uses Accessibility to read window positions and sizes and to move and resize windows. The app does not take screenshots or send analytics. **Copy details** includes the app name, macOS version, and display and window coordinates. Review those details before sharing them.

## Build and test

Developers can also [download the source installer](https://github.com/pistole-labs/window-flick/releases/download/v2.4.1/Window-Flick-2.4.1-Source.zip). Building locally requires Apple’s Command Line Tools and Python 3. Review the scripts, then run `bash "Install Window Flick.command"` inside the extracted folder to build and install the app in your personal Applications folder.

From the project folder, run `bash build.sh` to run the Swift checks, compile both architectures, and verify the app signature and Hardened Runtime. The output is `build/Window Flick.app`. This command leaves your installed copy alone.

Run `python3 Tests/test_installer.py` for isolated installer simulations. These use simulated system tools and temporary app folders. Live shortcuts and display behavior require a Mac with Accessibility access.

See [release history](CHANGELOG.md) and [signing and notarization](SECURITY.md).
