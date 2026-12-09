"""Round-trip a curated palette through WoW's BLP2 format and the Lua manifest."""
from contextlib import chdir
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest

from lupa.lua51 import LuaRuntime
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
SCRIPT = ROOT / "dev/import_deposit_palette.py"


class PaletteImportTest(unittest.TestCase):
    def test_hidden_rgb_does_not_tint_opaque_ice(self):
        from dev.import_deposit_palette import blp2
        from io import BytesIO

        sprite = Image.new("RGBA", (8, 8), (255, 0, 0, 1))
        ImageDraw.Draw(sprite).rectangle((1, 1, 6, 6), fill=(164, 196, 220, 251))
        with Image.open(BytesIO(blp2(sprite))) as packed:
            for point in [(1, 1), (6, 1), (6, 6)]:
                color = packed.getpixel(point)
                self.assertGreaterEqual(color[3], 240)
                self.assertLess(max(abs(a-b) for a,b in zip(color[:3], (164,196,220))), 15)

    def test_import(self):
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp) / "source"
            addon = Path(temp) / "Skycoat"
            for kind in ("snow", "cold", "thaw"):
                directory = source / kind
                directory.mkdir(parents=True)
                for i in (2, 1):
                    image = Image.new("RGBA", (384, 120))
                    ImageDraw.Draw(image).rectangle((95, 29, 290, 90), fill=(40*i, 150, 210, 220))
                    image.save(directory / f"{i:02}.png")
            icicle = source/"icicle"
            icicle.mkdir()
            shutil.copy(source/"snow"/"01.png", icicle/"01.png")
            args = [sys.executable, str(SCRIPT), str(source), "--addon", str(addon)]
            subprocess.run(args, check=True, capture_output=True)
            texture = addon / "Media/Palette/Cold/Cold01.blp"
            data = texture.read_bytes()
            self.assertEqual(data[:12], b"BLP2\x01\0\0\0\x02\x08\x07\x01")
            with Image.open(texture) as read:
                w, h = read.size
                self.assertEqual((256, 64), (w, h))
                self.assertEqual(read.getpixel((0, 0))[3], 0)
                color = read.getpixel((w//2, h//2))
                # Pillow expands RGB565 by left shifts. Quantization plus that
                # expansion can differ by up to 11 in five-bit channels.
                self.assertTrue(all(abs(a-b) <= limit for a,b,limit in
                                    zip(color, (40,150,210,220), (11,6,11,1))))
            offsets = struct.unpack_from("<16I", data, 20)
            sizes = struct.unpack_from("<16I", data, 84)
            pos = 1172
            for index in range(max(w,h).bit_length()):
                self.assertEqual(offsets[index], pos)
                self.assertEqual(sizes[index], ((w+3)//4)*((h+3)//4)*16)
                pos += sizes[index]
                w, h = max(1,w//2), max(1,h//2)
            self.assertEqual(len(data), pos)
            self.assertLess(len(data), 256*64*4//2)
            lua = LuaRuntime(unpack_returned_tuples=True)
            stages = lua.execute('local f; local A={useDepositPalette=function(t) f=t end}; '
                                 'assert(loadfile(...))("Skycoat",A); return f', str(addon/"PaletteMedia.lua"))
            self.assertIsNotNone(stages.icicle, "the importer discarded the icicle sequence")
            self.assertTrue((addon/"Media/Palette/Icicle/Icicle01.blp").exists())
            for kind in ("cold","snow","thaw"):
                self.assertEqual(len(stages[kind]), 2)
                for i in (1, 2):
                    frame = stages[kind][i]
                    self.assertEqual(frame.id, f"{kind.title()}{i:02}")
                    self.assertTrue((addon/"Media"/frame.path.replace("\\","/")).is_file())
                    self.assertEqual(len(frame.coverage), 16)
                    self.assertEqual(frame.coverage[:2], "00")
                    self.assertNotEqual(frame.coverage[8:10], "00")
                    self.assertGreater(frame.ink[1], 0)
                    self.assertIsNotNone(frame.native, "masked surfaces need a centered stamp")
                    native_path = addon/"Media"/frame.native.path.replace("\\", "/")
                    with Image.open(native_path) as plate:
                        self.assertEqual(plate.width, plate.height)
                        top = frame.native.ink[1]
                        self.assertGreaterEqual(top, 10)
                        self.assertLessEqual(top + len(frame.native.ink) - 1, 23)
            # Load the generated manifest through the actual addon's TOC.
            for path in (ROOT/"Skycoat").glob("*.lua"):
                if path.name != "PaletteMedia.lua":
                    shutil.copy(path, addon)
            shutil.copy(ROOT/"Skycoat/Skycoat.toc", addon)
            (addon.parent/"tests").symlink_to(ROOT/"tests", target_is_directory=True)
            with chdir(addon.parent):
                path = lua.execute('''
                    local C=dofile("tests/client.lua")
                    local A=C.load()
                    local s=A.newState(93)
                    s.sites.snow[1].mass=.84
                    local light={}
                    A.mixLight(light,720,true)
                    local tracker=A.runtime.surfaces.tracker
                    tracker:draw(s,light,{effekt=2,reduced=true},0,false)
                    local stamp=tracker.snow[1]
                    assert(stamp.texture.shown and stamp.texture.path=="Snow02Native")
                    return A.materialTexture(stamp.asset)
                ''')
            with Image.open(addon/"Media"/path.replace("\\","/")) as displayed:
                self.assertAlmostEqual(displayed.getpixel((displayed.width//2,displayed.height//2))[0],80,delta=8)
            manifest = (addon/"PaletteMedia.lua").read_bytes()
            (source/"cold"/"01.png").unlink()
            result = subprocess.run(args, capture_output=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(manifest, (addon/"PaletteMedia.lua").read_bytes())
            self.assertEqual(data, texture.read_bytes())


if __name__ == "__main__":
    unittest.main()
