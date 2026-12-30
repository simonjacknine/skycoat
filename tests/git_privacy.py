"""Exercise the installed hook interface without a network or developer identity."""

import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

HOOK = Path(__file__).resolve().parents[1] / "dev/git_privacy.py"
ZERO = "0"*40


class Privacy(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.cwd = tmp.name
        self.env = dict(os.environ, GIT_CONFIG_GLOBAL=os.devnull)
        for role in ("AUTHOR", "COMMITTER"):
            self.env[f"GIT_{role}_NAME"] = "tester"
            self.env[f"GIT_{role}_EMAIL"] = "1+tester@users.noreply.github.com"
        self.git("init", "-q")

    def git(self, *args, **identity):
        return subprocess.check_output(["git", *args], cwd=self.cwd, env=self.env | identity, text=True).strip()

    def push(self, ref, blocked=False):
        oid = self.git("rev-parse", ref) if ref else ZERO
        result = subprocess.run([sys.executable, HOOK, "origin", "unused"], text=True, cwd=self.cwd,
                                input=f"ref {oid} ref {ZERO}\n", capture_output=True)
        self.assertEqual(result.returncode, int(blocked), result.stderr)
        self.assertNotIn("@", result.stderr)
        self.assertNotIn("Private", result.stderr)
        return result.stderr

    def test_commits_and_existing_remote_history(self):
        self.git("commit", "--allow-empty", "-m", "old", GIT_AUTHOR_NAME="Private Name",
                 GIT_COMMITTER_EMAIL="personal@example.invalid")
        errors = self.push("HEAD", True)
        self.assertIn("author", errors)
        self.assertIn("committer", errors)
        self.git("update-ref", "refs/remotes/origin/main", "HEAD")
        self.git("commit", "--allow-empty", "-m", "safe")
        self.push("HEAD")
        self.push(None)

    def test_annotated_tag_on_existing_commit(self):
        self.git("commit", "--allow-empty", "-m", "safe")
        self.git("update-ref", "refs/remotes/origin/main", "HEAD")
        self.git("tag", "-a", "public", "-m", "public")
        self.git("tag", "-a", "private", "-m", "private", GIT_COMMITTER_NAME="Private Name")
        self.push("public")
        self.assertIn("tagger", self.push("private", True))


if __name__ == "__main__":
    unittest.main()
