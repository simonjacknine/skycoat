"""Check sheet extraction using temporary scaled layouts and flattened art."""
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "dev"))
import extract_deposit_sheets as sheets


def make_sheet(name, path):
    layout = sheets.LAYOUTS[name]
    height, width = 288, 512
    y, x = np.indices((height, width))
    # Neutral textured paper with a brightness/color gradient.
    light = 94 + y // 15 + x // 23 + np.random.default_rng(42).integers(-2, 3, (height, width))
    page = Image.fromarray(np.stack((light + 3, light, light - 4), axis=2).astype("uint8"))
    draw = ImageDraw.Draw(page)
    for row in range(len(layout.bands)):
        for col in range(layout.columns):
            left, top, right, bottom = (round(n / 4) for n in layout.box(row, col))
            center, base = (left + right) // 2, (top + bottom) // 2
            half = 1 + col
            draw.rectangle((center - half, base - half // 2, center + half, base),
                           fill=(60, 135, 211))
            draw.line((center - half, base, center + half, base), fill=(237, 247, 254), width=1)
    if name.startswith("states-"):
        # Bright text between artwork bands must stay out of both exports.
        draw.text((10, 55), "01 - 10", fill="white")
    page.save(path)


def alpha(path):
    with Image.open(path) as frame:
        return np.array(frame.getchannel("A"))


class SheetExtractionTest(unittest.TestCase):
    def test_extract_supplied_sheets_and_catalog(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            source = root / "sheets"
            source.mkdir()
            for name in sheets.LAYOUTS:
                filename = "photographed.jpg" if name == "mist" else name + ".png"
                make_sheet(name, source / filename)
            Image.new("RGB", (512, 288), "#888888").save(source / "overview.jpg")
            output = root / "active"
            catalog = root / "studies"
            cmd = [sys.executable, str(ROOT / "dev/extract_deposit_sheets.py"),
                   str(source), str(output), "--catalog", str(catalog),
                   "--sheet", "mist=" + str(source / "photographed.jpg")]
            subprocess.run(cmd, check=True, capture_output=True)
            sizes = {kind.name: len(list(kind.glob("*.png"))) for kind in output.iterdir()}
            self.assertEqual(sizes, {"snow": 10, "slide": 10, "arcSlide": 10, "fracture": 10,
                                     "thaw": 10, "drift": 10, "cold": 10, "rimFrost": 10,
                                     "glaze": 7, "icicle": 10, "heap": 8, "mist": 5,
                                     "wind": 10, "flake": 32})
            self.assertEqual(len(list(catalog.rglob("*.png"))), 632)
            self.assertEqual((catalog / "overview.jpg").read_bytes(),
                             (source / "overview.jpg").read_bytes())
            self.assertEqual((catalog / "states-51-100/02-hoarfrost/61.png").read_bytes(),
                             (output / "cold/01.png").read_bytes())
            self.assertEqual((catalog / "heaps/01-natural-mound/03.png").read_bytes(),
                             (output / "heap/01.png").read_bytes())
            self.assertTrue((catalog / "states-51-100/05-impact/100.png").exists())
            self.assertTrue((catalog / "wind-detail/59b-extended-blizzard-snowdrift-accumulation/05.png").exists())

            early, late = (alpha(output / f"snow/{index:02}.png") for index in (1, 10))
            self.assertEqual(early.shape, late.shape)
            self.assertGreater((late > 64).sum(), 12 * (early > 64).sum())
            self.assertEqual(int(early[0].max()), 0)
            for ink in (early, late):
                y, x = np.where(ink > 64)
                self.assertAlmostEqual(x.mean(), ink.shape[1] / 2, delta=1)
                self.assertAlmostEqual(y.max(), ink.shape[0] / 2, delta=1)
            with Image.open(output / "snow/10.png") as frame:
                r, g, b, a = frame.getpixel((frame.width // 2, frame.height // 2 - 2))
                self.assertLess(r, g)
                self.assertLess(g, b)
                self.assertGreater(a, 100)

            # A failed later sheet must leave an existing pack intact.
            before = (output / "snow/10.png").read_bytes()
            Image.new("RGB", (512, 288), "gray").save(source / "states-51-100.png")
            result = subprocess.run(cmd, capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("row 1, column 1", result.stderr)
            self.assertEqual(before, (output / "snow/10.png").read_bytes())

    def test_soft_edges_and_dark_blue(self):
        image = Image.new("RGB", (60, 30), (115, 113, 109))
        draw = ImageDraw.Draw(image)
        # Opaque dark blue lies below paper brightness in all three channels.
        draw.rectangle((12, 12, 19, 19), fill=(23, 54, 100))
        # A feathered white area composited on the paper.
        draw.rectangle((21, 12, 29, 19), fill=(149, 147, 145))
        rgba = sheets.lift_matte(image.convert("RGBA"))
        self.assertEqual(rgba.getpixel((0, 0))[3], 0)
        blue = rgba.getpixel((15, 15))
        self.assertGreater(blue[2], blue[0] + 60)
        self.assertGreater(blue[3], 128)
        edge = rgba.getpixel((25, 15))
        self.assertTrue(45 <= edge[3] <= 80)
        self.assertGreater(min(edge[:3]), 240)


if __name__ == "__main__":
    unittest.main()
