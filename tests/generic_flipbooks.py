"""Check generic material masks and the visible atmospheric FlipBook cells."""
import os
from pathlib import Path

from lupa.lua51 import LuaRuntime
from PIL import Image, ImageChops


def load_presets():
    return LuaRuntime().execute("""
        local C = dofile("tests/client.lua")
        local A = C.load()
        local palette = C.loadAddon("Skycoat_Palettes")
        local preset = assert(palette.genericPreset("rect_3slice_pixelborder"))
        local function atmosphere(width, effect)
            local profile = assert(A.selectGenericProfile(preset, width, 40))
            for _, layer in ipairs(profile.layers) do
                if layer.class == effect and layer.band == "atmosphere" then
                    assert(not layer.center and layer.point == "BOTTOM" and layer.relativePoint == "TOP")
                    return profile.air, layer
                end
            end
            error("missing airborne "..effect.." at width "..width)
        end
        return palette.genericPreset, atmosphere
    """)


def read_alpha(path):
    source = Path(path.replace("\\", "/")).relative_to("Interface/AddOns")
    with Image.open(source) as texture:
        return texture.getchannel("A")


def check_air(air):
    assert air and air.mask, "missing atmosphere mask"
    mask = read_alpha(air.mask)
    assert mask.size == (128, 64)
    assert air.overhang == .10
    # The host edges must already be strongly visible. Only the overhang
    # should fade out, even when the host is narrower than its source book.
    edge = round(mask.width * air.overhang / (1 + 2 * air.overhang) - .5)
    for y in range(mask.height):
        assert mask.getpixel((0, y)) == mask.getpixel((mask.width - 1, y)) == 0
    for y in (mask.height // 4, mask.height // 2, 3 * mask.height // 4):
        for side in (range(16), range(mask.width - 1, mask.width - 17, -1)):
            ramp = [mask.getpixel((x, y)) for x in side]
            assert ramp == sorted(ramp) and len(set(ramp)) >= 8, (air.mask, y, ramp)
            assert ramp[edge] >= 200 and ramp[-1] == 255, (air.mask, y, ramp)
        assert mask.getpixel((mask.width // 2, y)) == 255
    floor = [mask.getpixel((mask.width // 2, y)) for y in range(mask.height - 8, mask.height)]
    assert floor[0] == 255 and floor[-1] == 0 and len(set(floor)) >= 4
    assert floor == sorted(floor, reverse=True)


def check_center(width, clip):
    assert clip.left == clip.right == 21, (width, clip.left, clip.right)
    # The existing end mask holds sixteen duplicated feather lanes. Confirm
    # the whole viewport samples a single lane, with no opaque cut at either end.
    mask = read_alpha(clip.mask)
    pitch = (clip.maskTop - clip.maskBottom) / mask.height
    first = int(clip.maskTop / pitch)
    last = int((clip.maskTop + clip.top - clip.bottom) / pitch)
    assert 0 <= first <= last < mask.height and first // 2 == last // 2
    for y in range(first, last + 1):
        assert mask.getpixel((0, y)) == mask.getpixel((mask.width - 1, y)) == 0
        assert mask.getpixel((mask.width // 2, y)) == 255


def window(width, air, layer):
    span = width * (1 + 2 * air.overhang)
    draw = max(layer.width, span)
    return span, draw, layer.x * draw / layer.width


def check_snowfall(width, authored_size, air, layer):
    assert layer.x == layer.y == 0, width
    assert (layer.width, layer.height) == authored_size, (width, layer.width, layer.height)
    span, draw, _ = window(width, air, layer)
    book = layer.loop
    assert book.frames == 32 == book.columns * book.rows, (width, book.frames)
    path = Path(layer.phases[1].replace("\\", "/"))
    alpha = read_alpha(layer.phases[1])
    assert alpha.width % book.columns == alpha.height % book.rows == 0, path
    cell_w, cell_h = alpha.width // book.columns, alpha.height // book.rows
    # Keep every source texel touched by the centered clip, including
    # partially covered edge texels. Resampling would hide gutter defects.
    trim = int((draw - span) * cell_w / (2 * draw))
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
    print(f"{width}px: {book.frames} cells verified in the {span:g}px window of {path.name}")


def check_shoulders(profile):
    """Check the painted footprint and the overlap with the center at both ends."""
    strip = read_alpha(profile.clip.shoulderMask).crop((0, 2, 512, 30))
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
                    art = read_alpha(path)
                    masked = ImageChops.multiply(art, lane.resize(art.size))
                    assert sum(masked.tobytes()) > .5 * sum(art.tobytes()), path


def check_flash(width, air, layer):
    # The bright strike sits off-center in the original full bar. Verify
    # actual alpha in the opaque part of the mask at every bucket boundary.
    path = layer.phases[1]
    alpha = read_alpha(path)
    assert layer.y == -1, width
    span, draw, offset = window(width, air, layer)
    pitch = alpha.width / draw
    mid = alpha.width / 2 - offset * pitch
    radius = span * pitch * .375
    frame = alpha.crop((mid - radius, 0, mid + radius, alpha.height // layer.loop.rows))
    assert frame.getextrema()[1] > 128, (width, path, "invisible flash")


if __name__ == "__main__":
    os.chdir(Path(__file__).resolve().parents[1])
    preset, atmosphere = load_presets()
    check_shoulders(preset("rect_3slice_rounded")[1])
    for name in ("rect_3slice_pixelborder", "rect_3slice_rounded",
                 "grid_slot_square", "circle_ring_standard", "rail_vertical"):
        for _, profile in preset(name).items():
            check_air(profile.air)
            if name.startswith("rect_"):
                check_center(profile.width, profile.clip)
    # Include the narrowest and widest fit, where the book is cropped or expanded.
    for widths, size in (((80, 120, 192), (152, 12)), ((193, 240, 308), (269, 26)),
                         ((309, 320, 420, 460), (419, 24)), ((461, 560, 600), (562, 44)),
                         ((601, 900, 1060), (1020, 38))):
        for width in widths:
            check_snowfall(width, size, *atmosphere(width, "snowfall"))
            check_flash(width, *atmosphere(width, "lightning"))
