"""Mutation tests for the Studio and Skycoat reference validation gate."""

import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "dev"))
import validate_references as checks


def read(name, filename="reference.json"):
    return json.loads((checks.ART / name / filename).read_text(encoding="utf-8-sig"))


class ReferenceSchemas(unittest.TestCase):
    def test_existing_reference_families_require_measurements(self):
        validator = checks.validator("reference")
        for family, field, invalid in (
            ("ActionBar-Mit-XP", "mainActionBar.slots.rows", 0),
            ("ActionBar-Gamepad", "layouts.focused.buttons.0.widthUI", -1),
            ("BetterBlizzFrames", "variants.0.player.referenceLTRBpx", [0, 0]),
            ("BetterBlizzFrames/Elite", "variants.0.sha256", "incomplete"),
            ("ChatFrame1-RightRail", "candidateLayoutIDs", []),
            ("Minimap-Standardring", "paletteConstraints.keepControlsClickable", False),
            ("QuestTracker-PrimaryHeader-C60", "measurements.native.studioExport", "../studio-export.json"),
            ("TargetFrame-PortraitOn-C60", "rendererAnchor.widthUI", "194"),
        ):
            with self.subTest(family=family, field=field):
                reference = read(family)
                validator.validate(reference)
                *parts, key = field.split(".")
                parent = reference
                for part in parts:
                    parent = parent[int(part) if isinstance(parent, list) else part]
                parent[key] = invalid
                self.assertFalse(validator.is_valid(reference))

    def test_public_capture_and_identical_original(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "reference.json"
            original = {"filename": "a.jpg", "sha256": hashlib.sha256(b"a").hexdigest()}
            twin = dict(original, filename="b.jpg")
            for capture in ({"original": original, "identicalOriginal": twin},
                            {"originals": [original, twin], "identicalOriginals": True}):
                source = path.parent / "a.jpg"
                source.write_bytes(b"a")
                checks.check_files(path, {"capture": capture})
                twin["sha256"] = "0"*64
                with self.assertRaisesRegex(ValueError, "identical"):
                    checks.check_files(path, {"capture": capture})
                twin["sha256"] = original["sha256"]
                source.write_bytes(b"b")
                with self.assertRaisesRegex(ValueError, "sha256"):
                    checks.check_files(path, {"capture": capture})
                source.unlink()
                with self.assertRaisesRegex(ValueError, "missing public"):
                    checks.check_files(path, {"capture": capture})

    def test_local_only_measurements_and_paths(self):
        data = read("Minimap-Standardring")
        schema = checks.validator("reference")
        schema.validate(data)
        data["capture"]["original"]["storage"] = "local-only"
        self.assertFalse(schema.is_valid(data))
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "reference.json"
            item = data["capture"]["measurement"]
            reference = {"capture": {"measurement": item}}
            checks.check_files(path, reference)
            (path.parent / item["filename"]).touch()
            with self.assertRaisesRegex(ValueError, "local-only"):
                checks.check_files(path, reference)
            for name in ("../escape", "C:\\path", "/absolute"):
                with self.assertRaisesRegex(ValueError, "unsafe"):
                    checks.check_files(path, {"screenshots": [dict(item, filename=name)]})

    def test_studio_identity_scale_and_anchor(self):
        validator = checks.validator("studio-export")
        studio = read("Minimap-Standardring", "studio-export.json")
        validator.validate(studio)
        for key, invalid in (("schemaVersion", 2), ("effectiveScale", 0), ("profileId", " "), ("regions", [])):
            with self.subTest(key=key):
                self.assertFalse(validator.is_valid({**studio, key: invalid}))
        del studio["regions"][0]["anchor"]["normalized"]["x"]
        self.assertFalse(validator.is_valid(studio))

    def test_studio_region_integrity(self):
        for violation in ("duplicate", "protection", "pixelRange"):
            with self.subTest(violation=violation):
                studio = read("TargetFrame-PortraitOn-C60", "studio-export.json")
                if violation == "duplicate":
                    studio["regions"].append(studio["regions"][0])
                elif violation == "protection":
                    studio["protection"][0]["region"] = "missing"
                else:
                    studio["regions"][0]["pixelRange"]["height"] += 1
                with self.assertRaisesRegex(ValueError, violation):
                    checks.check_export(Path("studio-export.json"), studio)

    def test_cli_fails_on_stale_link_and_malformed_input(self):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            reference = read("Minimap-Standardring")
            reference["studioProfileID"] = "wrong.profile"
            (folder / "reference.json").write_text(json.dumps(reference), encoding="utf-8")
            studio = read("Minimap-Standardring", "studio-export.json")
            for contents, error in (
                (json.dumps(studio), "profileId"),
                ('{"v":1,"v":2}', "duplicate JSON key"),
                ('{"scale":1e999}', "invalid JSON number"),
                ("{", "studio-export.json"),
            ):
                with self.subTest(error=error):
                    (folder / "studio-export.json").write_text(contents, encoding="utf-8")
                    result = subprocess.run(
                        [sys.executable, checks.__file__, directory], text=True, capture_output=True, cwd=folder
                    )
                    self.assertEqual(result.returncode, 1)
                    self.assertIn(error, result.stderr)
                    self.assertNotIn("Traceback", result.stderr)


if __name__ == "__main__":
    unittest.main()
