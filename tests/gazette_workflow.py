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
        result = subprocess.run([sys.executable, ROOT / "dev/gazette.py", "update"],
                                cwd=self.root, env=env, capture_output=True, text=True)
        self.assertEqual(result.returncode == 0, success, result.stderr)

    def notes(self, filename, text):
        path = self.root / filename
        section = "## [99.99.99] - 2099-01-01\n### Added\n- " + text + "\n\n"
        path.write_text(path.read_text().replace("## [", section + "## [", 1))

    def test_rebuild_is_identical(self):
        self.generate()
        for path in (PROVIDER, LEDGER):
            self.assertEqual((self.root / path).read_bytes(), (ROOT / path).read_bytes())

    def test_next_release_requires_both_languages_and_keeps_history(self):
        original = json.loads((self.root / LEDGER).read_text())
        toc = self.root / TOC
        toc.write_text(toc.read_text().replace("## Version: " + original["entries"][-1]["version"],
                                               "## Version: 99.99.99"))
        self.notes("CHANGELOG.md", "Example update")
        self.generate(success=False)
        for path in (PROVIDER, LEDGER):
            self.assertEqual((self.root / path).read_bytes(), (ROOT / path).read_bytes())
        self.notes("CHANGELOG.de.md", "Beispieländerung")
        self.generate()
        current = json.loads((self.root / LEDGER).read_text())
        self.assertEqual(current["entries"][:-1], original["entries"])
        self.assertEqual(current["profiles"], original["profiles"])
        self.assertEqual(current["entries"][-1]["id"], original["entries"][-1]["id"] + 1)
        self.assertIn("Beispieländerung", (self.root / PROVIDER).read_text())
        self.assertIn("Example update", (self.root / PROVIDER).read_text())
        path = self.root / "CHANGELOG.md"
        path.write_text(path.read_text().replace("Example update", "Rewritten"))
        self.generate(success=False)


if __name__ == "__main__":
    unittest.main()
