# Window Flick security

## Current local build

Version 2.4.0 retains Hardened Runtime, with no exceptions for code injection,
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

Set `WINDOW_FLICK_SIGNING_IDENTITY` to the full Developer ID Application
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
Quit the running app before updating. The installer builds Window Flick locally
and backs up the previous installation in the user's Applications folder.
macOS may require Accessibility approval again after a signature or path change.
Keep Gatekeeper and other system protections enabled.

Full runtime, shortcut, and login-item testing on a Mac is still required before
public distribution. Notarization and valid signatures reduce risk; neither is
a guarantee that software is free from vulnerabilities.
