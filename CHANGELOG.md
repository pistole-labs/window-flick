# 2.4.1 — New app icon

- The new Window Flick icon shows an arrow pushing a Mac window into place.
- The app, Settings, and menu bar now share that design. The menu bar adapts to light and dark backgrounds.
- Keyboard shortcuts, saved preferences, and permissions are unchanged.

# 2.4.0 — Window Flick

- Rename Screen Shooter to Window Flick and introduce a new app icon.
- Carry saved shortcuts forward with the existing bundle identifier.
- Update the source installer to recognize the previous app and back it up during an upgrade.

# 2.3.1 — Hardened Runtime

- Enable Hardened Runtime for every architecture and keep all exception entitlements absent.
- Validate signatures, runtime flags, identity, and entitlements before accepting build output.
- Add a fail-closed Developer ID signing and notarization release workflow.
- Preserve window shortcuts, login preferences, and Accessibility behavior; add no remote access or updater.

# 2.3.0 — Open at login

- Add an Open at login checkbox in Settings using macOS ServiceManagement.
- Show actual system status, approval requirements, and registration errors.
- Refresh status when Settings regains focus; do not enable login startup automatically.
- Rename the menu item to Settings and explain the personal Applications install location.

# 2.2.2 — Approved icon

- Use the approved charcoal icon with four outward arrows integrated into the screen edges.
- Preserve existing window behavior and shortcut settings.

# 2.2.1 — App icon

- Add a blue overlapping-windows icon with multiple macOS resolutions.
- Declare CFBundleIconFile and copy the ICNS resource into the app before signing.

# 2.2.0 — Settings redesign

- Native grouped shortcut card, vector placement icons, and clearer text hierarchy.
- Compact permission status, selected-app context, and separate action feedback.
- Disable Try until access and target app are available; disable Copy details until there is content.
- Native light/dark colors, keyboard-accessible controls, and VoiceOver action labels.
- Resizable settings window with scrolling at smaller heights.
- Preserve 2.1 window behaviors and shortcut preferences.

# 2.1.0 — Directional shortcuts

- Five actions: top monitor maximized, bottom monitor maximized, right half/repeat to right monitor, left half/repeat to left monitor, and a four-step cycle.
- Physical display positions determine routing; full display bounds avoid Dock/menu inset bias.
- Side transfers retain the selected half, stop when no neighbor exists, and never wrap.
- Preserve the saved Cycle all binding; initialize new actions to Control–Option arrow keys with conflict handling.
- Keep the user-confirmed 2.0 movement engine and extend routing/migration regressions.

# 2.0.0 — Work rebuild

- Replaced back-to-back Accessibility writes with a paced, cancellable movement engine shared with regression tests.
- Commit cycle state only after verified placement; remember actual bounds so size limits do not trap repeated actions.
- Align minimum-width right halves to the display edge, with bounded retries and explicit failure for incorrect placements.
- Wait for target focus with a deadline; cancel when the user changes app/window or display configuration.
- Prevent overlapping commands; preserve existing custom shortcuts and installation identity.
- Include macOS version and before/requested/actual frames in Copy details, including successful results.
- Removed unnecessary reading of window titles.

# 1.0.1 · Try targeting and placement feedback

- Capture the external target window, focus its app, and wait briefly before moving it.
- Allow several settling checks; reapply the same placement once without advancing the cycle.
- Cancel pending checks after another command or app switch.
- Show which app Try affects and provide Copy details with actual/requested coordinates if placement still fails.
- Preserve existing shortcut assignments.

The reported mismatch after Try / Cycle all has not been reproduced or confirmed fixed on a Mac.

# 1.0.0 · simplified rewrite

- Replace the grid with four shortcut rows in a native AppKit settings window.
- Add a left/right-half toggle, maximize on the current monitor, maximize/next monitor, and a cycle-all action.
- Record and disable custom global shortcuts, reject duplicate assignments, and report unavailable registrations.
- Remember cycle progress per window; invalidate it after manual movement, other actions, or display changes.
- Ignore held-key repeats using key-release events, and move windows across differently sized displays by shrinking before moving and enlarging.
- Remove SwiftUI, its macro dependencies, saved layouts, preview, margins, and undo history.
- Keep the application identity and installer safeguards; use a separate preference key for the simplified shortcut settings.

This implementation still requires a successful Mac build and live test.
