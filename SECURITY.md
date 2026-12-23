# Window Flick security

## Downloading the Mac app

[Download the macOS app from the Window Flick 2.4.1 release](https://github.com/pistole-labs/window-flick/releases/download/v2.4.1/Window-Flick-2.4.1-Notarized-Mac.zip). The expected publisher is **Pistole Labs LLC**. The app inside this ZIP is signed with Developer ID and notarized by Apple. Open the ZIP, drag Window Flick into Applications, then launch it from there. Keep macOS security protections enabled.

The separate source installer builds an app locally. Its signing details differ from those of the prebuilt app.

## Current local build

Version 2.4.1 retains Hardened Runtime, with no exceptions for code injection,
unsigned executable memory, JIT, debugging, or library validation. Every binary
architecture is checked before a build succeeds. The local development build is
ad-hoc signed; it has no Apple-verified publisher identity or notarization ticket.
Do not describe that artifact as notarized.

The app still needs Accessibility permission to move windows. macOS grants that
permission broadly; these changes cannot reduce it to moving windows only.
Hardened Runtime is not App Sandbox and does not block network access. The app's
source has no networking, remote-control service, screen capture, or updater.
The name change requires no new types of permission.

## Developer ID and notarization prerequisites

1. An Apple Developer Program account with permission to distribute Mac software.
2. A valid **Developer ID Application** certificate and its private key installed
   in the signing Mac's Keychain. Do not send private keys or passwords in chat.
3. A notarytool Keychain profile configured locally using Apple's instructions:
   https://developer.apple.com/documentation/security/customizing-the-notarization-workflow

Use `security find-identity -v -p codesigning` to check available identities.
Store notarization credentials through `xcrun notarytool store-credentials`
interactively. Do not put passwords or API private keys into this repository.

## Public release

For 2.4.1 we used Xcode’s Developer ID distribution and Apple’s notary service. Verify a freshly extracted download with `python3 scripts/verify-security.py "/path/to/Window Flick.app" --require-developer-id --require-notarized`. Compare the signing team and the executable for each architecture to the signed submission before publishing.

For the alternative workflow with a local certificate, set `WINDOW_FLICK_SIGNING_IDENTITY` to the full Developer ID Application
certificate name and `WINDOW_FLICK_NOTARY_PROFILE` to the saved profile's name.
Run `bash release.sh` on the signing Mac with network access. The workflow builds,
signs with Hardened Runtime and a secure timestamp, verifies both architectures,
submits to Apple, requires Accepted status, staples and validates the ticket,
and checks Gatekeeper before packaging the final `releases/` archive.

If any check fails, do not distribute intermediate build or upload archives.
If Apple rejects a submission, inspect its log with `xcrun notarytool log` using
the submission ID and the same Keychain profile, fix the issue, then retry.

No automatic updater is provided. Any future updater must validate signed updates
and the expected publisher identity; HTTPS or a checksum alone is insufficient.
Checksums detect accidental corruption when obtained from a trusted source; a
compromised download page could replace both an archive and its checksum.

## Updating the local installation

Window Flick keeps the previous bundle ID to preserve shortcut settings.
Quit the running app before updating. The source installer backs up the previous installation in the user's Applications folder. When installing the prebuilt app, keep your own backup if you need one.
macOS may require Accessibility approval again after a signature or path change.
Keep Gatekeeper and other system protections enabled.

Full runtime, shortcut, and login-item testing on a Mac is still required before
public distribution. Notarization and valid signatures reduce risk; neither is
a guarantee that software is free from vulnerabilities.
