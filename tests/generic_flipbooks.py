"""Verify the visible snowfall cells selected by the packaged generic rig."""
import os
from pathlib import Path

from lupa.lua51 import LuaRuntime
from PIL import Image


def load_center():
    return LuaRuntime().execute("""
        local C = dofile("tests/client.lua")
        local A = C.load()
        local palette = C.loadAddon("Skycoat_Palettes")
        local preset = assert(palette.genericPreset("rect_3slice_pixelborder"))
        return function(width)
            local profile = assert(A.selectGenericProfile(preset, width, 40))
            for _, layer in ipairs(profile.layers) do
                if layer.class == "snowfall" and layer.center then
                    return profile.clip, layer
                end
            end
            error("missing center snowfall at width "..width)
        end
    """)


def check_center(width, authored_size, clip, layer):
    assert clip.left == clip.right == 21, (width, clip.left, clip.right)
    assert layer.point == layer.relativePoint == "BOTTOM" and layer.x == 0, width
    assert (layer.width, layer.height) == authored_size, (width, layer.width, layer.height)
    assert 0 <= layer.y <= clip.top - clip.bottom - layer.height, (width, "clipped vertically")
    span = width - clip.left - clip.right
    assert 0 < span <= layer.width, (width, span, layer.width)
    # The existing end mask holds sixteen duplicated feather lanes. Confirm
    # the whole viewport samples a single lane, with no opaque cut at either end.
    mask_path = Path(clip.mask.replace("\\", "/")).relative_to("Interface/AddOns")
    with Image.open(mask_path) as image:
        mask = image.getchannel("A")
    pitch = (clip.maskTop - clip.maskBottom) / mask.height
    first = int(clip.maskTop / pitch)
    last = int((clip.maskTop + clip.top - clip.bottom) / pitch)
    assert 0 <= first <= last < mask.height and first // 2 == last // 2
    for y in range(first, last + 1):
        assert mask.getpixel((0, y)) == mask.getpixel((mask.width - 1, y)) == 0
        assert mask.getpixel((mask.width // 2, y)) == 255
    book = layer.loop
    assert book.frames == 32 == book.columns * book.rows, (width, book.frames)
    path = Path(layer.phases[1].replace("\\", "/")).relative_to("Interface/AddOns")
    with Image.open(path) as sheet:
        alpha = sheet.getchannel("A")
    assert alpha.width % book.columns == alpha.height % book.rows == 0, path
    cell_w, cell_h = alpha.width // book.columns, alpha.height // book.rows
    # Keep every source texel touched by the centered clip, including
    # partially covered edge texels. Resampling would hide gutter defects.
    trim = int((layer.width - span) * cell_w / (2 * layer.width))
    for frame in range(book.frames):
        row, column = divmod(frame, book.columns)
        x, y = column * cell_w, row * cell_h
        visible = alpha.crop((x + trim, y, x + cell_w - trim, y + cell_h))
        bounds = visible.getbbox()
        assert bounds, (path, width, frame, "empty snowfall window")
        # A flake must survive in the opaque part of the window as well.
        pad = visible.width // 8
        assert visible.crop((pad, 0, visible.width - pad, cell_h)).getbbox(), (path, frame)
        assert bounds[1] > 0 and bounds[3] < cell_h, (path, width, frame, "nontransparent gutter")
    print(f"{width}px: {book.frames} cells verified in the {span}px window of {path.name}")


if __name__ == "__main__":
    os.chdir(Path(__file__).resolve().parents[1])
    center = load_center()
    # Cover the three reference windows and the two wider bands.
    for width, size in ((120, (152, 12)), (240, (269, 26)), (420, (419, 24)),
                        (560, (562, 44)), (900, (1020, 38))):
        check_center(width, size, *center(width))
