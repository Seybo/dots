"""Exercise the cleanup executor only against an isolated test home."""

import os
from pathlib import Path
import subprocess
import tempfile
import unittest


EXECUTOR = Path(__file__).resolve().parents[1] / "scripts" / "clean-caches"


class DiskCleanupTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.home = Path(self.temp.name)
        self.bin = self.home / "bin"
        self.bin.mkdir()
        self.env = {
            **os.environ,
            "HOME": str(self.home),
            "PATH": str(self.bin) + os.pathsep + os.environ["PATH"],
        }
        self.write_executable(
            "df",
            "#!/bin/sh\n"
            "printf '%s\\n' 'Filesystem 1024-blocks Used Available Capacity Mounted on' "
            "'test 1000 100 900 10% /test'\n",
        )
        self.write_executable(
            "brew",
            "#!/bin/sh\n"
            "test \"$HOMEBREW_NO_AUTO_UPDATE\" = 1 || exit 1\n"
            "printf '%s\\n' \"$*\" > \"$HOME/brew-args\"\n",
        )
        self.caches = [
            "Library/Caches/Google/cache",
            "Library/Application Support/com.apple.wallpaper/aerials/video",
            ".npm/_cacache/cache",
            "Library/Logs/browser-monitor/diagnostic.log",
        ]
        self.preserved = [
            "Library/Caches/ms-playwright/browser",
            "Library/Caches/Cypress/browser",
            ".cache/codex-runtimes/runtime",
            ".config/xnviewmp/Thumb.db",
            "Library/Application Support/Google/Chrome Dev/Default/History",
        ]
        for relative in self.caches + self.preserved:
            path = self.home / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text("test data")

    def write_executable(self, name, content):
        path = self.bin / name
        path.write_text(content)
        path.chmod(0o755)

    def run_cleanup(self, confirmation):
        return subprocess.run(
            ["bash", str(EXECUTOR)],
            input=confirmation,
            text=True,
            capture_output=True,
            env=self.env,
            check=False,
        )

    def test_cleanup_preserves_browsers_and_user_data(self):
        result = self.run_cleanup("CLOSED\n")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        for relative in self.caches:
            self.assertFalse((self.home / relative).exists(), relative)
        for relative in self.preserved:
            self.assertEqual((self.home / relative).read_text(), "test data")
        self.assertEqual((self.home / "brew-args").read_text(), "cleanup -s\n")
        self.assertIn("Observed free-space change", result.stdout)
        self.assertIn("Snapshots, shared APFS extents", result.stdout)

    def test_cleanup_requires_closed_confirmation(self):
        result = self.run_cleanup("no\n")
        self.assertNotEqual(result.returncode, 0)
        for relative in self.caches + self.preserved:
            self.assertTrue((self.home / relative).exists(), relative)
        self.assertFalse((self.home / "brew-args").exists())

    def test_misc_helper_rejects_old_cleanup_command(self):
        helper = EXECUTOR.parents[2] / "misc-helper" / "scripts" / "misc-helper"
        result = subprocess.run(
            ["bash", str(helper), "cache-clean"],
            input="CLOSED\n",
            text=True,
            capture_output=True,
            env=self.env,
            check=False,
        )
        self.assertEqual(result.returncode, 2)
        self.assertIn("Unknown misc helper: cache-clean", result.stderr)
        for relative in self.caches + self.preserved:
            self.assertTrue((self.home / relative).exists(), relative)
        self.assertFalse((self.home / "brew-args").exists())

    def test_misc_helper_lists_only_small_helpers(self):
        helper = EXECUTOR.parents[2] / "misc-helper" / "scripts" / "misc-helper"
        result = subprocess.run(
            ["bash", str(helper), "--help"],
            text=True,
            capture_output=True,
            env=self.env,
            check=False,
        )
        self.assertEqual(result.returncode, 0)
        self.assertIn("davinci-kill", result.stdout)
        self.assertIn("tmux-bar-reset", result.stdout)
        self.assertNotIn("cache-clean", result.stdout)


if __name__ == "__main__":
    unittest.main()
