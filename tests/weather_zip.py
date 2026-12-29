"""Regression tests for the release archive, independent of the BigWigs checkout."""

from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
from zipfile import BadZipFile, ZIP_DEFLATED, ZIP_STORED, ZipFile, ZipInfo
import zlib

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from dev.pipeline import compress_weather


class WeatherZip(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.path = Path(work.name) / "Skycoat.zip"

    def test_only_smaller_media_streams_replace_originals(self):
        snow = "Skycoat_Palettes/Media/Snow/Hügel.tga"
        fog = "Skycoat_Palettes/Media/Motion/Fog.blp"
        preview = "Skycoat/Media/Onboarding/Preview.blp"
        adapter_snow = "Skycoat_BetterBlizzFrames/Media/Snow/Bank.tga"
        adapter_rain = "Skycoat_BetterBlizzFrames/Media/Motion/Rain.blp"
        tiny = "Skycoat_Palettes/Media/Rain.tga"
        data = {
            "Skycoat/": b"",
            "Skycoat/Skycoat.toc": b"## Interface: 16001\r\n" * 100,
            "Skycoat/Media/License.txt": b"art" * 256,
            "Skycoat_Palettes/Snow.lua": b"-- test\n" * 512,
            snow: b"\x00\x01\xff\r\n" * 4096,
            fog: b"BLP2" * 16384,
            preview: b"BLP2" * 128,
            adapter_snow: b"\x00\x01\xff\r\n" * 4096,
            adapter_rain: b"BLP2" * 128,
            "Skycoat_BetterBlizzFrames_Test/Media/Bank.tga": b"test" * 512,
            tiny: b"\x01",
        }
        with ZipFile(self.path, "w") as archive:
            archive.comment = b"Skycoat build"
            for name, content in data.items():
                info = ZipInfo(name, (2026, 1, 2, 3, 4, 6))
                info.comment = b"per-entry"
                info.external_attr = 0o100644 << 16
                method = ZIP_DEFLATED if name == fog else ZIP_STORED
                archive.writestr(info, content, compress_type=method, compresslevel=1)
            original = {entry.filename: entry.compress_size for entry in archive.infolist()}

        before = self.path.stat().st_size
        compress_weather.optimize(self.path)
        self.assertLess(self.path.stat().st_size, before)
        with ZipFile(self.path) as archive:
            self.assertEqual(archive.namelist(), list(data))
            self.assertEqual(archive.comment, b"Skycoat build")
            for info in archive.infolist():
                name = info.filename
                self.assertEqual(archive.read(info), data[name])
                self.assertEqual(info.comment, b"per-entry")
                self.assertEqual(info.date_time, (2026, 1, 2, 3, 4, 6))
                self.assertEqual(info.external_attr, 0o100644 << 16)
                if name in (snow, fog, preview, adapter_snow, adapter_rain):
                    self.assertLess(info.compress_size, original[name])
                    self.assertEqual(info.compress_type, ZIP_DEFLATED)
                else:
                    self.assertEqual(info.compress_size, original[name])
                    self.assertEqual(info.compress_type, ZIP_STORED)

        optimized = self.path.read_bytes()
        compress_weather.optimize(self.path)
        self.assertEqual(self.path.read_bytes(), optimized)

    def test_corrupt_candidate_does_not_replace_the_original(self):
        with ZipFile(self.path, "w") as archive:
            archive.writestr("Skycoat_Palettes/Media/Sand.tga", b"x" * 1024)
        original = self.path.read_bytes()
        wrong = zlib.compress(b"y" * 1024, wbits=-15)
        with patch.object(compress_weather, "compress", return_value=wrong):
            with self.assertRaises(BadZipFile):
                compress_weather.optimize(self.path)
        self.assertEqual(self.path.read_bytes(), original)
        self.assertEqual(list(self.path.parent.iterdir()), [self.path])

    def test_unrelated_package_fails_closed(self):
        with ZipFile(self.path, "w") as archive:
            archive.writestr("Other/Media/Snow.tga", b"x" * 1024)
        with self.assertRaisesRegex(ValueError, "No Skycoat media"):
            compress_weather.optimize(self.path)

    def test_duplicate_entries_are_rejected(self):
        with ZipFile(self.path, "w") as archive:
            archive.writestr("Skycoat_Palettes/Media/Ice.tga", b"x" * 256)
            with self.assertWarns(UserWarning):
                archive.writestr("Skycoat_Palettes/Media/Ice.tga", b"y" * 512)
        with self.assertRaisesRegex(ValueError, "Duplicate ZIP entry"):
            compress_weather.optimize(self.path)


if __name__ == "__main__":
    unittest.main()
