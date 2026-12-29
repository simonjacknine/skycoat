"""Exercise the release preparation against a real Addon Gazette checkout."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
LEDGER = Path(".gazette/Skycoat.json")
TOC = Path("Skycoat/Skycoat.toc")
PROVIDER = Path("Skycoat/GazetteProvider.lua")


@unittest.skipUnless(os.environ.get("SKYCOAT_GAZETTE_DIR"), "Set SKYCOAT_GAZETTE_DIR")
class GazetteWorkflow(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.root = Path(work.name)
        for path in (LEDGER, TOC, PROVIDER, Path("CHANGELOG.md"), Path("CHANGELOG.de.md")):
            (self.root / path.parent).mkdir(exist_ok=True)
            shutil.copyfile(ROOT / path, self.root / path)

    def generate(self, success=True):
        env = dict(os.environ, SKYCOAT_GAZETTE_DIR=str(Path(os.environ["SKYCOAT_GAZETTE_DIR"]).resolve()))
        result = subprocess.run([sys.executable, ROOT / "dev/release/gazette.py", "update"],
                                cwd=self.root, env=env, capture_output=True)
        self.assertEqual(result.returncode == 0, success, result.stderr)

    def notes(self, filename, text):
        path = self.root / filename
        section = "## [99.99.99] - 2099-01-01\n### Added\n- " + text + "\n\n"
        notes = path.read_text(encoding="utf-8")
        path.write_text(notes.replace("## [", section + "## [", 1), encoding="utf-8")

    def test_rebuild_is_identical(self):
        self.generate()
        for path in (PROVIDER, LEDGER):
            self.assertEqual((self.root / path).read_bytes(), (ROOT / path).read_bytes())

    def test_preview_history_is_only_in_the_ledger(self):
        entries = json.loads((self.root / LEDGER).read_text(encoding="utf-8"))["entries"]
        versions = ["0.16.0", "0.17.1", "0.17.10", "0.18.2", "0.18.4", "0.19.0"]
        provider = (self.root / PROVIDER).read_text(encoding="utf-8")
        for release_id, version in enumerate(versions, 1):
            entry = entries[release_id - 1]
            self.assertEqual((entry["id"], entry["version"]), (release_id, version))
            for locale in ("enUS", "deDE"):
                self.assertTrue(entry["notes"][locale]["headline"])
            self.assertNotIn(f'["version"] = "{version}"', provider)
        self.assertEqual((entries[6]["id"], entries[6]["version"]), (7, "1.0.0"))

    def test_next_release_requires_both_languages_and_keeps_history(self):
        original = json.loads((self.root / LEDGER).read_bytes())
        toc = self.root / TOC
        version = original["entries"][-1]["version"]
        content = toc.read_text(encoding="utf-8")
        toc.write_text(content.replace("## Version: " + version, "## Version: 99.99.99"), encoding="utf-8")
        self.notes("CHANGELOG.md", "Example update")
        self.generate(success=False)
        for path in (PROVIDER, LEDGER):
            self.assertEqual((self.root / path).read_bytes(), (ROOT / path).read_bytes())
        self.notes("CHANGELOG.de.md", "Beispieländerung")
        self.generate()
        current = json.loads((self.root / LEDGER).read_bytes())
        self.assertEqual(current["entries"][:-1], original["entries"])
        self.assertEqual(current["profiles"], original["profiles"])
        self.assertEqual(current["entries"][-1]["id"], original["entries"][-1]["id"] + 1)
        provider = (self.root / PROVIDER).read_text(encoding="utf-8")
        self.assertIn("Beispieländerung", provider)
        self.assertIn("Example update", provider)
        path = self.root / "CHANGELOG.md"
        notes = path.read_text(encoding="utf-8")
        path.write_text(notes.replace("Example update", "Rewritten"), encoding="utf-8")
        self.generate(success=False)


if __name__ == "__main__":
    unittest.main()
