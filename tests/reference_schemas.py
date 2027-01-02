"""Mutation tests for the Studio and Skycoat reference validation gate."""

from contextlib import chdir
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
    def test_flare_tracker_probe_pair(self):
        from lupa.lua51 import LuaRuntime

        # Use the actual command output to catch drift in either direction.
        with chdir(ROOT):
            reports = LuaRuntime().execute('return dofile("tests/integrations/flare_probe.lua")')
        with tempfile.TemporaryDirectory() as folder:
            paths = [Path(folder) / name for name in ("expanded.json", "collapsed.json")]
            for path, report in zip(paths, reports):
                path.write_text(report, encoding="utf-8")
            command = [sys.executable, ROOT / "dev/compare_flareui.py", *paths]
            result = subprocess.run(command, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("350 -> 215", result.stdout)
            self.assertIn("244 x 27", result.stdout)
            for path, report in zip(paths, reports):
                path.write_text(report.replace("7.4.11", "7.4.12"), encoding="utf-8")
            self.assertEqual(subprocess.run(command, capture_output=True).returncode, 0)
            paths[0].write_text(reports[0], encoding="utf-8")
            for key, value in (("version", "7.4.12"), ("sample", "expanded"), ("header", [8, 3, 244, 22, 1]),
                               ("zone", [40, 4, 14, 14, 1]), ("build", "42"),
                               ("uiScale", .75), ("root", [0, 0, 270, 215, 1]),
                               ("list", [0, 40, 260, 0, 1]), ("title", None),
                               ("list", [0, 40, 260, 296, 1]), ("root", [0, 0, 260, 260, 1])):
                with self.subTest(key=key):
                    data = json.loads(reports[1])
                    data[key] = value
                    paths[1].write_text(json.dumps(data), encoding="utf-8")
                    result = subprocess.run(command, capture_output=True, text=True)
                    self.assertNotEqual(result.returncode, 0)
                    self.assertNotIn("Traceback", result.stderr)

    def test_flare_capture_versions(self):
        import compare_flareui as tracker

        report = {"build": "71346", "gamepad": False, "padOpen": False, "uiScale": 1,
                  "root": [0, 0, 260, 350, 1], "list": [0, 40, 260, 296, 1],
                  "header": [8, 3, 244, 27, 1], "title": [14, 8.5, 72, 16, 1],
                  "minimize": [238, 9.5, 14, 14, 1]}

        def capture(sample, version):
            return tracker.validate({**report, "sample": sample, "version": version}, sample)

        for version in ("7.4.11", "v7.4.11+build.2", "7.4.12-rc_1", "7.4.100", "7.10.0",
                        "V8.0.0-beta.3", "10.0.0+build-1"):
            with self.subTest(version=version):
                tracker.compare(capture("expanded", version), capture("collapsed", version), verbose=False)
        for version in ("6.99.99", "7.4.9", "7.4.10+build", "7.4.11-alpha", "v7.4.11-1",
                        "7.4", "8.0.0.1", "8.0.0+", "8.0.0--", "8.0.0+_build", "8.0.0-a+b",
                        "release 8.0.0", "8.0.0 test", "8.0.0\n", "８.0.0", "8.0.0+é", None, 8):
            with self.subTest(version=version), self.assertRaisesRegex(ValueError, "metadata"):
                capture("expanded", version)
        with self.assertRaisesRegex(ValueError, "differ at version"):
            tracker.compare(capture("expanded", "8.0.0+one"), capture("collapsed", "8.0.0+two"))

    def test_flare_offline_provenance(self):
        import simulate_flareui as sim

        with tempfile.TemporaryDirectory() as folder:
            Path(folder, "FlareUI.toc").write_text("## Version: 7.4.11\n")
            with self.assertRaisesRegex(ValueError, "FlareUI.toc"):
                sim.sources(Path(folder))
        report = {"sample": "chat", "version": "7.4.11", "build": "0", "uiScale": .75,
                  "gamepad": False, "root": [0, 0, 420, 204, .6]}
        sim.validate(report, "chat", .75, "7.4.11")
        updated = {**report, "version": "7.4.12"}
        sim.validate(updated, "chat", .75, "7.4.12")
        with self.assertRaises(ValueError):
            sim.validate(updated, "chat", .75, "7.4.11")
        with self.assertRaises(ValueError):
            sim.validate({**report, "version": "8.0.0"}, "chat", .75, "8.0.0")
        for key, value in (("build", "71346"), ("uiScale", 1), ("sample", "xp"),
                           ("root", [0, 0, 1, 0, .6]), ("root", [0, 0, 1, 10, float("nan")])):
            with self.subTest(key=key):
                with self.assertRaises(ValueError):
                    sim.validate({**report, key: value}, "chat", .75, "7.4.11")

        reference = {"main": {"probe": {**report, "root": [0, 0, 420, 204, .8], "uiScale": 1}}}
        sim.check_scale(reference, {"main": {"probe": report}}, .75)
        with self.assertRaisesRegex(ValueError, "scaling"):
            sim.check_scale(reference, {"main": {"probe": {**report, "root": [0, 0, 420, 204, .8]}}}, .75)

    def test_flare_variant_validation(self):
        import simulate_flareui as sim

        ring = {"root": [0, 0, 200, 60, 1], "sample": "target", "shape": "round",
                "classification": "rareelite", "rankKind": "Rare", "boss": [151, -16, 110, 89, 1],
                "portrait": [175, -6, 72, 72, 1], "ring": [171, -10, 80, 80, 1]}
        params = {"style": "flareui", "classification": "rareelite", "rankKind": "Rare"}
        sim.check_unit(ring, params)
        for key, value in (("sample", "player"), ("classification", "elite"),
                           ("ring", [171, -10, 70, 70, 1]), ("dragonTop", [0, 0, 5, 5, 1])):
            with self.subTest(key=key):
                with self.assertRaises(ValueError):
                    sim.check_unit({**ring, key: value}, params)
        with self.assertRaises(ValueError):
            sim.check_unit({k: v for k, v in ring.items() if k != "boss"}, params)
        with self.assertRaises(ValueError):
            sim.check_unit(ring, {**params, "style": "addon"})
        self.assertRaises(ValueError, sim.check_variants, {})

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
