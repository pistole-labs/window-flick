# Screen Shooter

Move a window to another display, maximize it, or snap it to half the screen with five customizable keyboard shortcuts. Screen Shooter runs in the Mac menu bar.

**Version 2.3.1** · macOS 13 Ventura or later · Apple silicon and Intel · [MIT license](LICENSE)

## Install from source

The source installer builds the app on your Mac. It requires Apple's Command Line Tools and Python 3. The resulting app is signed locally and has no Apple notarization ticket.

1. Download **Screen-Shooter-2.3.1-Source.zip** from the release and unzip it in Downloads. Keep the new folder separate from any older copy.
2. If Screen Shooter is running, quit it from the menu bar.
3. Review the installer and build scripts. In Terminal, run the following command if the folder is named `Screen-Shooter`.

   ```bash
   bash "$HOME/Downloads/Screen-Shooter/Install Screen Shooter.command"
   ```

   If you cloned the repository or your folder has another name, open Terminal in that folder and run `bash "Install Screen Shooter.command"`. If macOS prompts for Command Line Tools, finish installing them and repeat the command.
4. The installer opens the app from `~/Applications/Screen Shooter.app`. In **System Settings → Privacy & Security → Accessibility**, allow Screen Shooter to control windows.
5. Select a Finder window and press **Control + Option + Right Arrow** to snap it to the right half of your display.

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

Try a resizable window outside full-screen mode. Some apps have a minimum width that limits how far they can shrink. If shortcuts stop working after an update, check the Accessibility entry for the installed copy. The installer backs up a previous Screen Shooter installation in your personal Applications folder.

Screen Shooter uses Accessibility to read window positions and sizes and to move and resize windows. The app does not take screenshots or send analytics. **Copy details** includes the app name, macOS version, and display and window coordinates. Review those details before sharing them.

## Build and test

From the project folder, run `bash build.sh` to run the Swift checks, compile both architectures, and verify the app signature and Hardened Runtime. The output is `build/Screen Shooter.app`. This command leaves your installed copy alone.

Run `python3 Tests/test_installer.py` for isolated installer simulations. These use simulated system tools and temporary app folders. Live shortcuts and display behavior require a Mac with Accessibility access.

See [release history](CHANGELOG.md) and [signing and notarization](SECURITY.md).
