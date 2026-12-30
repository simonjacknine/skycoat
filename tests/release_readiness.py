"""Release decisions must be backed by evidence for this exact build."""
from copy import deepcopy
from pathlib import Path
from contextlib import chdir
import hashlib
import json
import os
import subprocess
import tempfile
from unittest.mock import patch
from zipfile import ZipFile
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "dev/release"))
import readiness
from readiness import check_candidate, check_source, new_review, pending, tag_record


class Readiness(unittest.TestCase):
    def setUp(self):
        self.commit = "d" * 40
        self.digest = "a" * 64
        self.review = new_review(self.commit, self.digest)

    def remaining(self):
        return pending(self.review, self.commit, self.digest)

    def approve(self):
        for key in ("code", "visual", "ingame"):
            self.review[key].update(passed=True, reviewer="QA", evidence=f"{key} run 42")

    def test_public_tag_keeps_review_details_private(self):
        self.review["run_id"] = 42
        with self.assertRaises(SystemExit):
            tag_record(self.review, self.commit, self.digest)
        self.approve()
        record = tag_record(self.review, self.commit, self.digest)
        self.assertNotIn("QA", json.dumps(record))
        self.assertNotIn("run 42", json.dumps(record))
        self.assertEqual(self.review["code"]["reviewer"], "QA")
        self.assertNotEqual(record["visual"]["evidence"], record["ingame"]["evidence"])
        for key in ("run_id", "package", "commit", "sha256"):
            with self.subTest(key=key), self.assertRaises(SystemExit):
                tag_record({**self.review, key: None}, self.commit, self.digest)

    def test_main_build_identity(self):
        run = dict(id=42, head_sha=self.commit, head_branch="main", event="push",
                   path=".github/workflows/provider-generate.yml", conclusion="success",
                   status="completed", repository={"full_name": "example/project"})
        def verify(data):
            check_source(data, {"run_id": 42}, self.commit, "example/project")
        verify(run)
        for key, value in (("id", 43), ("head_sha", "a" * 40), ("head_branch", "other"),
                           ("path", "other"), ("event", "workflow_dispatch"), ("status", "queued"),
                           ("conclusion", "failure"), ("repository", {"full_name": "other/project"})):
            with self.subTest(key=key), self.assertRaises(SystemExit):
                verify({**run, key: value})

    def test_promotion_rejects_mismatched_download_or_approval(self):
        self.approve()
        self.review["run_id"] = 42
        record = tag_record(self.review, self.commit, self.digest)
        source = new_review(self.commit, self.digest, 42)
        check_candidate(record, source, self.commit, self.digest)
        for key in ("sha256", "commit", "run_id", "package", "ingame", "visual", "code"):
            with self.subTest(key=key), self.assertRaises(SystemExit):
                check_candidate({**record, key: None}, source, self.commit, self.digest)
            with self.subTest(key=key), self.assertRaises(SystemExit):
                check_candidate(record, {**source, key: None}, self.commit, self.digest)
        with self.assertRaises(SystemExit):
            check_candidate(record, source, self.commit, "c"*64)
        with self.assertRaises(SystemExit):
            check_candidate(self.review, source, self.commit, self.digest)

    def test_promote_downloads_original_bytes_from_annotated_tag(self):
        with tempfile.TemporaryDirectory() as folder, chdir(folder):
            def git(*args):
                return subprocess.check_output(["git", "-c", "user.name=Test", "-c",
                    "user.email=test@example.invalid", *args], text=True).strip()
            git("init", "-q")
            git("commit", "--allow-empty", "-qm", "test")
            commit = git("rev-parse", "HEAD")
            with ZipFile("package.zip", "w") as archive:
                for folder in readiness.curseforge.ADDONS:
                    archive.writestr(f"{folder}/{folder}.toc", "## Interface: 16001\n## Version: 1.2.3\n")
            data = Path("package.zip").read_bytes()
            digest = hashlib.sha256(data).hexdigest()
            source = new_review(commit, digest, 42)
            self.review = deepcopy(source)
            self.approve()
            record = tag_record(self.review, commit, digest)
            git("tag", "-a", "v1.2.3", "-m", json.dumps(record))
            response = dict(id=42, head_sha=commit, head_branch="main", event="push",
                            path=".github/workflows/provider-generate.yml", conclusion="success",
                            status="completed", repository={"full_name": "example/project"})
            real_output = subprocess.check_output
            def output(args, **kwargs):
                if args[0] == "git":
                    return real_output(args, **kwargs)
                self.assertEqual(args, ["gh", "api", "repos/example/project/actions/runs/42"])
                return json.dumps(response)
            real_run = subprocess.run
            def download(args, **kwargs):
                if args[0] == "git":
                    return real_run(args, **kwargs)
                self.assertEqual(args, ["gh", "run", "download", "42", "--repo", "example/project",
                                        "--name", "Skycoat-1.2.3", "--dir", ".release"])
                Path(".release").mkdir()
                readiness.REVIEW.write_text(json.dumps(source))
                readiness.curseforge.ZIP.write_bytes(data)
            with patch.dict(os.environ, GITHUB_REF_NAME="v1.2.3", GITHUB_REPOSITORY="example/project"), \
                    patch.object(subprocess, "check_output", output), patch.object(subprocess, "run", download), \
                    patch.object(readiness, "smoke") as smoke:
                with self.assertRaises(SystemExit):
                    readiness.promote("f"*40)
                readiness.promote(commit)
                smoke.assert_called_once()
            self.assertEqual(readiness.curseforge.ZIP.read_bytes(), data)
            self.assertEqual(json.loads(readiness.REVIEW.read_text()), record)

    def test_package_alone_is_not_a_release(self):
        self.assertEqual(self.remaining(), ["Code Verified", "Visual Verified", "Ingame Verified"])

    def test_each_gate_requires_a_pass_and_evidence(self):
        self.approve()
        self.assertEqual(self.remaining(), [])
        approved = deepcopy(self.review)
        for key in ("code", "visual", "ingame"):
            for field, value in (("passed", False), ("passed", "true"), ("reviewer", " "), ("evidence", "")):
                self.review = deepcopy(approved)
                self.review[key][field] = value
                self.assertEqual(self.remaining(), [key.title() + " Verified"])

    def test_reject_stale_build_or_package(self):
        self.approve()
        for key in ("commit", "sha256", "package"):
            with self.subTest(key=key):
                previous = self.review.pop(key)
                self.assertIn("Package Verified", self.remaining())
                self.review[key] = previous
        self.assertIn("Package Verified", pending(self.review, "e" * 40, self.digest))
        self.assertIn("Package Verified", pending(self.review, self.commit, "b" * 64))

    def test_missing_or_malformed_confirmation_is_pending(self):
        self.approve()
        self.review["visual"] = True
        del self.review["ingame"]
        self.assertEqual(self.remaining(), ["Visual Verified", "Ingame Verified"])


if __name__ == "__main__":
    unittest.main()
