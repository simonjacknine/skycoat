"""Pack ordered transparent PNG stamps as WoW BLP2/BC3 textures and brush masks."""
import argparse
from io import BytesIO
import math
from pathlib import Path
import struct
from tempfile import TemporaryDirectory

import numpy as np
from PIL import Image, ImageOps

CORE = ("cold", "snow", "thaw")
OPTIONAL = ("icicle", "slide", "arcSlide", "fracture", "drift", "mist", "wind",
            "flake", "heap", "rimFrost", "glaze")
ADDON = Path(__file__).resolve().parents[1] / "Skycoat"


def stamp(path):
    with Image.open(path) as source:
        image = ImageOps.exif_transpose(source).convert("RGBA")
    if image.getchannel("A").getextrema() in ((0, 0), (255, 255)):
        raise ValueError(f"{path} needs visible artwork on a transparent background")
    scale = min(1, 256 / max(image.size))
    size = tuple(2**max(2, round(math.log2(side*scale))) for side in image.size)
    return image.resize(size, Image.Resampling.LANCZOS)


def _index_bytes(indices, bits, length):
    """Pack a 4x4 block's palette indices, least significant pixel first."""
    shifts = np.arange(16, dtype=np.uint64) * bits
    words = np.bitwise_or.reduce(indices.astype(np.uint64) << shifts, axis=1)
    return (words[:, None] >> (8 * np.arange(length, dtype=np.uint64))).astype(np.uint8)


def _rgb565(rgb):
    r, g, b = ((rgb * (31, 63, 31) + 127) // 255).T
    return (r << 11) | (g << 5) | b


def _expand565(words):
    r, g, b = words >> 11, (words >> 5) & 63, words & 31
    return np.stack(((r<<3) | (r>>2), (g<<2) | (g>>4), (b<<3) | (b>>2)), axis=1)


def compress_level(image):
    """Encode BC3 using visible texels for color fitting and nearest alpha codes."""
    w, h = image.size
    padded = np.pad(np.asarray(image), ((0, -h % 4), (0, -w % 4), (0, 0)), mode="edge")
    tiles = padded.reshape((h+3)//4, 4, (w+3)//4, 4, 4).transpose(0, 2, 1, 3, 4)
    pixels = tiles.reshape(-1, 16, 4).astype(np.int32)
    rgb, alpha = pixels[:, :, :3], pixels[:, :, 3]
    block = np.arange(len(pixels))
    high, low = alpha.max(axis=1), alpha.min(axis=1)
    fades = [high, low] + [((7-i)*high + i*low)//7 for i in range(1,7)]
    alpha_codes = np.argmin(abs(alpha[:,:,None] - np.stack(fades, axis=1)[:,None,:]), axis=2)

    # Invisible RGB often contains black or saturated primaries. Letting it
    # select the two BC3 color endpoints tints otherwise opaque ice in a block.
    visible = alpha >= np.maximum(1, high[:,None] // 16)
    mean = (rgb * alpha[:,:,None]).sum(axis=1) // np.maximum(1, alpha.sum(axis=1)[:,None])

    def farthest(reference):
        distance = ((rgb - reference[:,None,:])**2).sum(axis=2)
        return rgb[block, np.where(visible, distance, -1).argmax(axis=1)]

    start = farthest(mean)
    a, b = _rgb565(start), _rgb565(farthest(start))
    c0, c1 = np.maximum(a,b), np.minimum(a,b)
    p0, p1 = _expand565(c0), _expand565(c1)
    colors = np.stack((p0, p1, (2*p0+p1)//3, (p0+2*p1)//3), axis=1)
    errors = ((rgb[:,:,None,:] - colors[:,None,:,:])**2).sum(axis=3)
    color_codes = errors.argmin(axis=2)
    return np.column_stack((high, low, _index_bytes(alpha_codes, 3, 6),
                            c0 & 255, c0 >> 8, c1 & 255, c1 >> 8,
                            _index_bytes(color_codes, 2, 4))).astype(np.uint8).tobytes()


def blp2(image):
    width, height = image.size
    levels = []
    while True:
        levels.append(compress_level(image))
        if image.size == (1, 1):
            break
        size = tuple(max(1, side//2) for side in image.size)
        image = image.resize(size, Image.Resampling.BOX)
    offsets, lengths = [0]*16, [0]*16
    position = 1172  # 148-byte BLP2 header and reserved 256-entry BGRA palette
    for i, level in enumerate(levels):
        offsets[i], lengths[i] = position, len(level)
        position += len(level)
    header = struct.pack("<4sI4B2I32I", b"BLP2", 1, 2, 8, 7, 1, width, height, *offsets, *lengths)
    return header + bytes(1024) + b"".join(levels)


def brush_masks(data):
    with Image.open(BytesIO(data)) as decoded:
        alpha = decoded.getchannel("A")
    outer = alpha.resize((8, 8), Image.Resampling.BOX)
    coverage = "".join(f"{sum(1 << x for x in range(8) if outer.getpixel((x,y)) >= 32):02x}"
                       for y in range(8))
    # A native surface accepts a cell only if its entire painted area has ink.
    width, height = alpha.size
    rows = []
    for y in range(32):
        bits = 0
        for x in range(32):
            cell = (x*width//32, y*height//32, ((x+1)*width+31)//32, ((y+1)*height+31)//32)
            if alpha.crop(cell).getextrema()[0] >= 32:
                bits |= 1 << x
        rows.append(bits)
    painted = [i for i,bits in enumerate(rows) if bits]
    if not painted:
        return coverage, "{}"
    first, last = painted[0], painted[-1]
    words = [str(first), *(f"0x{bits:08x}" for bits in rows[first:last+1])]
    return coverage, "{" + ",".join(words) + "}"


def sources(directory):
    paths = list(directory.glob("*.png"))
    if not paths or any(not p.stem.isascii() or not p.stem.isdigit() for p in paths):
        raise ValueError(f"{directory} needs consecutively numbered PNGs starting at 01")
    paths.sort(key=lambda p: int(p.stem))
    if [int(p.stem) for p in paths] != list(range(1, len(paths)+1)):
        raise ValueError(f"duplicate or missing stages in {directory}")
    return paths


def native_plate(image):
    # Masked map/tracker textures rotate in a square. Keep the same centered
    # ink band as the original Powder texture without distorting outer quads.
    plate = Image.new("RGBA", (64, 64))
    strip = image.resize((60, 18), Image.Resampling.LANCZOS)
    box = strip.getchannel("A").getbbox()
    if box:
        top = (plate.height - (box[3] - box[1])) // 2
        plate.alpha_composite(strip.crop(box), (2 + box[0], top))
    return plate


def write_frame(staging, kind, name, image):
    relative = Path("Palette", kind.title(), name + ".blp")
    target = staging / "Media" / relative
    target.parent.mkdir(parents=True, exist_ok=True)
    data = blp2(image)
    coverage, ink = brush_masks(data)
    target.write_bytes(data)
    wow_path = relative.as_posix().replace("/", "\\\\")
    return f'id="{name}",path="{wow_path}",coverage="{coverage}",ink={ink}'


def pack(source, addon):
    addon.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=addon) as temp:
        staging = Path(temp)
        manifest = ["-- Generated by dev/import_deposit_palette.py", "local _, A = ...", "A.useDepositPalette({"]
        for kind in (*CORE, *(name for name in OPTIONAL if (source/name).is_dir())):
            manifest.append(f"    {kind}={{")
            for i, path in enumerate(sources(source/kind), 1):
                name = f"{kind.title()}{i:02}"
                image = stamp(path)
                entry = write_frame(staging, kind, name, image)
                if kind in (*CORE, "glaze"):
                    native = write_frame(staging, kind, name + "Native", native_plate(image))
                    entry += ",native={" + native + "}"
                manifest.append("        {" + entry + "},")
            manifest.append("    },")
        (staging/"PaletteMedia.lua").write_text("\n".join([*manifest, "})", ""]), encoding="utf-8")
        files = sorted((staging/"Media").rglob("*.blp"))
        for path in files:
            dest = addon/path.relative_to(staging)
            dest.parent.mkdir(parents=True, exist_ok=True)
            path.replace(dest)
        (staging/"PaletteMedia.lua").replace(addon/"PaletteMedia.lua")
        # A shorter replacement pack must not ship obsolete numbered frames.
        installed = {addon/path.relative_to(staging) for path in files}
        for kind in (*CORE, *OPTIONAL):
            directory = addon/"Media"/"Palette"/kind.title()
            for old in directory.glob(f"{kind.title()}*.blp"):
                if old.stem.removeprefix(kind.title()).removesuffix("Native").isdigit() and old not in installed:
                    old.unlink()
        return len(files)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="directory with cold/, snow/ and thaw/")
    parser.add_argument("--addon", type=Path, default=ADDON)
    args = parser.parse_args()
    try:
        count = pack(args.source, args.addon)
    except (ValueError, OSError) as exc:
        parser.exit(1, f"{exc}\n")
    print(f"Installed {count} palette frames in {args.addon}")
