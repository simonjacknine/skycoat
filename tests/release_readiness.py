"""Release decisions must be backed by evidence for this exact build."""
from copy import deepcopy
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "dev/release"))
from readiness import new_review, pending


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
