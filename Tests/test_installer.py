"""Exercise the real installer's control flow using isolated, fake Mac tools.

This does not compile Swift, validate signatures, or establish Mac compatibility.
Run with Python 3 on Linux or macOS. No home directory or installed app is touched.
"""
from pathlib import Path
import os
import plistlib
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]

DISPATCHER = r'''
from pathlib import Path
import os, plistlib, shutil, subprocess, sys
name = Path(sys.argv[0]).name
args = sys.argv[1:]
mode = os.environ.get("GRIDLET_TEST_MODE", "")
if name == "uname": print("Darwin")
elif name == "sw_vers": print("12.0" if mode == "old_os" else "15.0")
elif name == "xcrun": sys.exit(1 if mode == "no_tools" else 0)
elif name == "xcode-select": sys.exit(0)
elif name == "pgrep": sys.exit(0 if mode == "running" or mode == "running_" + args[-1] else 1)
elif name == "PlistBuddy":
    try: print(plistlib.loads(Path(args[-1]).read_bytes())["CFBundleIdentifier"])
    except Exception: sys.exit(1)
elif name == "ditto":
    shutil.copytree(args[0], args[1])
    if mode == "copy_fail": sys.exit(1)
elif name == "codesign": sys.exit(1 if mode == "verify_fail" else 0)
elif name == "open": sys.exit(1 if mode == "launch_fail" else 0)
elif name == "mv":
    if mode == "commit_fail" and ".WindowFlick-install." in args[0]: sys.exit(1)
    sys.exit(subprocess.run(["/bin/mv"] + args).returncode)
else: raise RuntimeError(name)
'''


class InstallerTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="gridlet-installer-")
        self.base = Path(self.temporary.name)
        self.project = self.base / "source with spaces"
        self.project.mkdir()
        self.apps = self.base / "Applications with spaces"
        self.apps.mkdir()
        self.app = self.apps / "Window Flick.app"
        self.legacy = self.apps / "Screen Shooter.app"
        self.bin = self.base / "fake-tools"
        self.bin.mkdir()
        script = (ROOT / "Install Window Flick.command").read_text()
        for name in ["sw_vers", "xcrun", "xcode-select", "pgrep", "ditto", "codesign", "open"]:
            script = script.replace("/usr/bin/" + name, str(self.bin / name))
        script = script.replace("/usr/libexec/PlistBuddy", str(self.bin / "PlistBuddy"))
        script = script.replace("$HOME/Applications", "${GRIDLET_TEST_APPLICATIONS}")
        self.script = self.project / "Install Window Flick.command"
        self.script.write_text(script)
        (self.project / "build.sh").write_text(
            '#!/bin/bash\nset -eu\n'
            'if [[ "${GRIDLET_TEST_MODE:-}" == "build_fail" ]]; then exit 1; fi\n'
            'mkdir -p "build/Window Flick.app/Contents"\n'
            'cp Info.plist "build/Window Flick.app/Contents/Info.plist"\n'
            'echo new > "build/Window Flick.app/version"\n'
        )
        shutil.copyfile(ROOT / "Info.plist", self.project / "Info.plist")
        dispatcher = self.bin / "dispatch"
        dispatcher.write_text("#!" + sys.executable + "\n" + DISPATCHER)
        dispatcher.chmod(0o755)
        for name in ["uname", "sw_vers", "xcrun", "xcode-select", "pgrep", "PlistBuddy", "ditto", "codesign", "open", "mv"]:
            (self.bin / name).symlink_to(dispatcher)

    def tearDown(self):
        self.temporary.cleanup()

    def existing(self, identifier="local.gridlet.windowmanager"):
        (self.app / "Contents").mkdir(parents=True)
        (self.app / "Contents/Info.plist").write_bytes(plistlib.dumps({"CFBundleIdentifier": identifier}))
        (self.app / "version").write_text("old\n")

    def run_setup(self, mode=""):
        env = dict(os.environ, GRIDLET_TEST_MODE=mode, GRIDLET_TEST_APPLICATIONS=str(self.apps))
        env["PATH"] = str(self.bin) + os.pathsep + env["PATH"]
        result = subprocess.run(["/bin/bash", str(self.script)], env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=20)
        self.assertEqual(list(self.apps.glob(".WindowFlick-install.*")), [])
        return result

    def test_new_install(self):
        self.assertEqual(self.run_setup().returncode, 0)
        self.assertEqual((self.app / "version").read_text(), "new\n")

    def test_upgrade_keeps_backup(self):
        self.existing()
        self.assertEqual(self.run_setup().returncode, 0)
        self.assertEqual((self.app / "version").read_text(), "new\n")
        backups = list(self.apps.glob("Window-Flick-backup-*.app"))
        self.assertEqual(len(backups), 1)
        self.assertEqual((backups[0] / "version").read_text(), "old\n")

    def test_migrate_screen_shooter(self):
        self.existing()
        self.app.rename(self.legacy)
        self.assertEqual(self.run_setup().returncode, 0)
        self.assertFalse(self.legacy.exists())
        self.assertEqual((self.app / "version").read_text(), "new\n")
        backups = list(self.apps.glob("Screen-Shooter-backup-*.app"))
        self.assertEqual(len(backups), 1)
        self.assertEqual((backups[0] / "version").read_text(), "old\n")

    def test_migration_failure_restores_original_name(self):
        self.existing()
        self.app.rename(self.legacy)
        result = self.run_setup("commit_fail")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Previous installation restored", result.stdout)
        self.assertEqual((self.legacy / "version").read_text(), "old\n")
        self.assertFalse(self.app.exists())

    def test_running_legacy_app_blocks_migration(self):
        self.existing()
        self.app.rename(self.legacy)
        self.assertNotEqual(self.run_setup("running_ScreenShooter").returncode, 0)
        self.assertEqual((self.legacy / "version").read_text(), "old\n")
        self.assertFalse(self.app.exists())

    def test_foreign_legacy_app_untouched(self):
        self.existing("different.app")
        self.app.rename(self.legacy)
        self.assertNotEqual(self.run_setup().returncode, 0)
        self.assertEqual((self.legacy / "version").read_text(), "old\n")
        self.assertFalse(self.app.exists())

    def test_legacy_symlink_untouched(self):
        self.legacy.symlink_to(self.base / "missing")
        self.assertNotEqual(self.run_setup().returncode, 0)
        self.assertTrue(self.legacy.is_symlink())
        self.assertFalse(self.app.exists())

    def test_legacy_info_symlink_untouched(self):
        self.existing()
        self.app.rename(self.legacy)
        info = self.legacy / "Contents/Info.plist"
        info.rename(self.base / "foreign.plist")
        info.symlink_to(self.base / "foreign.plist")
        self.assertNotEqual(self.run_setup().returncode, 0)
        self.assertTrue(info.is_symlink())
        self.assertFalse(self.app.exists())

    def test_upgrade_does_not_touch_second_legacy_copy(self):
        self.existing()
        self.app.rename(self.legacy)
        self.existing()
        self.assertEqual(self.run_setup().returncode, 0)
        self.assertEqual((self.app / "version").read_text(), "new\n")
        self.assertEqual((self.legacy / "version").read_text(), "old\n")

    def test_build_failure_preserves_old(self):
        self.existing()
        self.assertNotEqual(self.run_setup("build_fail").returncode, 0)
        self.assertEqual((self.app / "version").read_text(), "old\n")

    def test_copy_failure_preserves_old(self):
        self.existing()
        self.assertNotEqual(self.run_setup("copy_fail").returncode, 0)
        self.assertEqual((self.app / "version").read_text(), "old\n")

    def test_signature_failure_preserves_old(self):
        self.existing()
        self.assertNotEqual(self.run_setup("verify_fail").returncode, 0)
        self.assertEqual((self.app / "version").read_text(), "old\n")

    def test_commit_failure_restores_old(self):
        self.existing()
        result = self.run_setup("commit_fail")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Previous installation restored", result.stdout)
        self.assertEqual((self.app / "version").read_text(), "old\n")

    def test_launch_failure_retains_successful_install(self):
        result = self.run_setup("launch_fail")
        self.assertEqual(result.returncode, 0)
        self.assertIn("Open Window Flick manually", result.stdout)
        self.assertEqual((self.app / "version").read_text(), "new\n")

    def test_foreign_app_untouched(self):
        self.existing("different.app")
        self.assertNotEqual(self.run_setup().returncode, 0)
        self.assertEqual((self.app / "version").read_text(), "old\n")

    def test_symlink_untouched(self):
        target = self.base / "other app"
        target.mkdir()
        (target / "marker").write_text("untouched")
        self.app.symlink_to(target)
        self.assertNotEqual(self.run_setup().returncode, 0)
        self.assertTrue(self.app.is_symlink())
        self.assertEqual((target / "marker").read_text(), "untouched")

    def test_running_app_blocks_update(self):
        self.existing()
        self.assertNotEqual(self.run_setup("running").returncode, 0)
        self.assertEqual((self.app / "version").read_text(), "old\n")

    def test_old_os(self):
        self.assertNotEqual(self.run_setup("old_os").returncode, 0)
        self.assertFalse(self.app.exists())

    def test_missing_tools(self):
        self.assertEqual(self.run_setup("no_tools").returncode, 2)
        self.assertFalse(self.app.exists())

    def test_plain_file_untouched(self):
        self.app.write_text("untouched")
        self.assertNotEqual(self.run_setup().returncode, 0)
        self.assertEqual(self.app.read_text(), "untouched")


if __name__ == "__main__":
    unittest.main(verbosity=2)
