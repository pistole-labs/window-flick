#!/usr/bin/env python3
"""Inspect the actual bundle; fail closed on missing runtime protections."""
import argparse
import plistlib
import re
import subprocess
from pathlib import Path


def run(*args):
    result = subprocess.run(args, capture_output=True, text=True)
    if result.returncode:
        raise RuntimeError(result.stderr.strip() or result.stdout.strip() or str(args))
    return result.stdout, result.stderr


def verify(app, require_developer_id=False, require_notarized=False):
    app = Path(app).resolve(strict=True)
    info = plistlib.loads((app / 'Contents/Info.plist').read_bytes())
    if info.get('CFBundleIdentifier') != 'local.gridlet.windowmanager':
        raise RuntimeError('Unexpected bundle identity')
    executable = app / 'Contents/MacOS' / info['CFBundleExecutable']
    run('/usr/bin/codesign', '--verify', '--deep', '--strict', str(app))
    architectures = run('/usr/bin/lipo', '-archs', str(executable))[0].split()
    if set(architectures) != {'arm64', 'x86_64'}:
        raise RuntimeError('Expected Apple silicon and Intel architectures')
    for architecture in architectures:
        out, err = run('/usr/bin/codesign', '-d', '--verbose=4', '--arch', architecture, str(app))
        metadata = out + err
        flags = re.search(r'flags=0x([0-9a-fA-F]+)', metadata)
        if not flags or not int(flags.group(1), 16) & 0x10000:
            raise RuntimeError(f'{architecture}: Hardened Runtime is missing')
        if require_developer_id:
            if 'Authority=Developer ID Application:' not in metadata or 'Signature=adhoc' in metadata:
                raise RuntimeError(f'{architecture}: Developer ID Application signature required')
            if not re.search(r'^TeamIdentifier=(?!not set$)\S+', metadata, re.M):
                raise RuntimeError(f'{architecture}: Apple team identifier required')
            if not re.search(r'^Timestamp=', metadata, re.M):
                raise RuntimeError(f'{architecture}: Secure signing timestamp required')
        out, _ = run('/usr/bin/codesign', '-d', '--arch', architecture, '--entitlements', '-', str(app))
        # This app needs no entitlements. Reject every exception, including future
        # additions, unless it has first been reviewed and this policy changed.
        if out.strip():
            # Recent codesign versions show a human-readable dictionary by default.
            if out.lstrip().startswith("[Dict]"):
                out, _ = run('/usr/bin/codesign', '-d', '--arch', architecture,
                             '--entitlements', '-', '--xml', str(app))
            entitlements = plistlib.loads(out.encode())
            if not isinstance(entitlements, dict):
                raise RuntimeError(f'{architecture}: Malformed entitlements')
            if entitlements:
                raise RuntimeError(f'{architecture}: Unexpected entitlements: {sorted(entitlements)}')
        print(f'{architecture}: signature valid; Hardened Runtime on; no exception entitlements')
    if require_notarized:
        if not require_developer_id:
            raise RuntimeError('Notarization verification also requires Developer ID verification')
        run('/usr/bin/xcrun', 'stapler', 'validate', str(app))
        run('/usr/sbin/spctl', '--assess', '--type', 'execute', '--verbose=2', str(app))
        print('Stapled notarization ticket and Gatekeeper assessment passed')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('app')
    parser.add_argument('--require-developer-id', action='store_true')
    parser.add_argument('--require-notarized', action='store_true')
    args = parser.parse_args()
    try:
        verify(args.app, args.require_developer_id, args.require_notarized)
    except (RuntimeError, OSError, ValueError, plistlib.InvalidFileException) as error:
        parser.exit(1, f'Security verification failed: {error}\n')
