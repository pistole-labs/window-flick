# Screen Shooter security

## Current local build

Version 2.3.1 enables Hardened Runtime, with no exceptions for code injection,
unsigned executable memory, JIT, debugging, or library validation. Every binary
architecture is checked before a build succeeds. The local development build is
ad-hoc signed; it has no Apple-verified publisher identity or notarization ticket.
Do not describe that artifact as notarized.

The app still needs Accessibility permission to move windows. macOS grants that
permission broadly; these changes cannot reduce it to moving windows only.
Hardened Runtime is not App Sandbox and does not block network access. The app's
source has no networking, remote-control service, screen capture, or updater.
No new privacy permissions are requested by this security update.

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

Set `SCREEN_SHOOTER_SIGNING_IDENTITY` to the full Developer ID Application
certificate name and `SCREEN_SHOOTER_NOTARY_PROFILE` to the saved profile's name.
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

Keep the existing bundle ID and install path to preserve settings. Back up the
old app before replacement. Quit and reopen after an on-disk update. macOS may
require Accessibility approval again after a signature changes; never disable
Gatekeeper or other system protections to make a release pass validation.

Full runtime, shortcut, and login-item testing on a Mac is still required before
public distribution. Notarization and valid signatures reduce risk; neither is
a guarantee that software is free from vulnerabilities.
