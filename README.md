<p align="center">
  <img src="Resources/WindowFlick.png" width="144" height="144" alt="Window Flick app icon">
</p>

<h1 align="center">Window Flick</h1>

<p align="center">
  Move, snap, and maximize Mac windows across displays with five customizable keyboard shortcuts.
</p>

<p align="center">
  <a href="https://github.com/pistole-labs/window-flick/releases/download/v2.4.0/Window-Flick-2.4.0-Source.zip"><strong>Download Window Flick 2.4.0</strong></a> ·
  <a href="https://screen-shooter-mac.pistolelabs-8430.chatgpt.site/">Website</a> ·
  <a href="https://screen-shooter-mac.pistolelabs-8430.chatgpt.site/guides">Guides</a> ·
  <a href="LICENSE">MIT license</a>
</p>

Window Flick lives in your menu bar. Press **Control + Option + →** to snap your window to the right half of the screen. Press it again to move to the display on the right.

## Install on macOS 13 or later

The source installer builds a universal Mac app for Apple silicon and Intel. You'll need Apple's Command Line Tools and Python 3. The resulting app is signed locally and has no Apple notarization ticket.

1. Download [Window-Flick-2.4.0-Source.zip](https://github.com/pistole-labs/window-flick/releases/download/v2.4.0/Window-Flick-2.4.0-Source.zip) and unzip it in Downloads. Keep the new folder separate from any older copy.
2. Quit Window Flick if it’s running. If you’re upgrading from Screen Shooter, turn off **Open at login** in the old app first if you use it, then quit it.
3. Review the installer and build scripts. In Terminal, run the following command with the folder named `Window-Flick`.

   ```bash
   bash "$HOME/Downloads/Window-Flick/Install Window Flick.command"
   ```

   If you cloned the repository or your folder has another name, open Terminal in that folder and run `bash "Install Window Flick.command"`. If macOS prompts for Command Line Tools, finish installing them and repeat the command.
4. Open `~/Applications/Window Flick.app` if it hasn't already launched. In **System Settings → Privacy & Security → Accessibility**, allow Window Flick to control windows. macOS may ask again after an upgrade.
5. Select a Finder window and try the shortcut above. If you want the app to start when you log in, enable **Open at login** in Window Flick’s settings.

Window Flick was previously called Screen Shooter. It keeps the same app identifier to preserve your saved shortcuts.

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

Try a resizable window outside full-screen mode. Some apps have a minimum width that limits how far they can shrink. If shortcuts stop working after an update, check the Accessibility entry for the installed copy. The installer keeps a backup of the previous app in your personal Applications folder.

Window Flick uses Accessibility to read window positions and sizes and to move and resize windows. The app does not take screenshots or send analytics. **Copy details** includes the app name, macOS version, and display and window coordinates. Review those details before sharing them.

## Build and test

From the project folder, run `bash build.sh` to run the Swift checks, compile both architectures, and verify the app signature and Hardened Runtime. The output is `build/Window Flick.app`. This command leaves your installed copy alone.

Run `python3 Tests/test_installer.py` for isolated installer simulations. These use simulated system tools and temporary app folders. Live shortcuts and display behavior require a Mac with Accessibility access.

See [release history](CHANGELOG.md) and [signing and notarization](SECURITY.md).
