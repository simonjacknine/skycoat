"""Verify the visible snowfall cells selected by the packaged generic rig."""
import os
from pathlib import Path

from lupa.lua51 import LuaRuntime
from PIL import Image, ImageChops


def load_center():
    return LuaRuntime().execute("""
        local C = dofile("tests/client.lua")
        local A = C.load()
        local palette = C.loadAddon("Skycoat_Palettes")
        local preset = assert(palette.genericPreset("rect_3slice_pixelborder"))
        return function(width, effect)
            local profile = assert(A.selectGenericProfile(preset, width, 40))
            for _, layer in ipairs(profile.layers) do
                if layer.class == (effect or "snowfall") and layer.center then
                    return profile.clip, layer
                end
            end
            error("missing center effect at width "..width)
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


def check_shoulders():
    """Check the painted footprint and the overlap with the center at both ends."""
    profile = LuaRuntime().execute("""
        local C = dofile("tests/client.lua")
        C.load()
        return C.loadAddon("Skycoat_Palettes").genericPreset("rect_3slice_rounded")[1]
    """)

    def alpha(path):
        source = Path(path.replace("\\", "/")).relative_to("Interface/AddOns")
        with Image.open(source) as texture:
            return texture.getchannel("A")

    strip = alpha(profile.clip.shoulderMask).crop((0, 2, 512, 30))
    assert len(profile.clip.shoulders) == 6
    for _, cap in profile.clip.shoulders.items():
        # Both masks use the same symmetric lane. Read from the outside
        # toward the center in the original artwork's orientation.
        assert bool(cap.mirrorX) == (cap.relativePoint == "TOPLEFT")
        span = int(strip.width * cap.width / 47)
        lane = strip.crop((strip.width - span, 0, strip.width, strip.height))
        assert lane.crop((0, 0, span // 5, lane.height)).getextrema() == (255, 255)
        assert not lane.crop((span - 1, 0, span, lane.height)).getbbox()
        assert lane.getpixel((span * 3 // 4, 0)) < lane.getpixel((span * 3 // 4, 27))
        for paths in (cap.phases, cap.thaw):
            if paths:
                for _, path in paths.items():
                    art = alpha(path)
                    masked = ImageChops.multiply(art, lane.resize(art.size))
                    assert sum(masked.tobytes()) > .5 * sum(art.tobytes()), path


def check_flash(width, clip, layer):
    # The bright strike sits off-center in the original full bar. Verify
    # actual alpha in the opaque part of the mask at every bucket boundary.
    path = Path(layer.phases[1].replace("\\", "/")).relative_to("Interface/AddOns")
    with Image.open(path) as image:
        alpha = image.getchannel("A")
    pitch = alpha.width / layer.width
    mid = alpha.width / 2 - layer.x * pitch
    radius = (width - clip.left - clip.right) * pitch * .375
    frame = alpha.crop((mid - radius, 0, mid + radius, alpha.height // layer.loop.rows))
    assert frame.getextrema()[1] > 128, (width, path, "invisible flash")


if __name__ == "__main__":
    os.chdir(Path(__file__).resolve().parents[1])
    center = load_center()
    check_shoulders()
    # Cover the three reference windows and the two wider bands.
    for width, size in ((120, (152, 12)), (240, (269, 26)), (420, (419, 24)),
                        (560, (562, 44)), (900, (1020, 38))):
        check_center(width, size, *center(width))
    for width in (80, 120, 193, 240, 309, 461, 601):
        check_flash(width, *center(width, "lightning"))
