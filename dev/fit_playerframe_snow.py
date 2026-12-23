"""Offline entry point for the current crown and legacy painted masters.
Use dev/fit_playerframe_crown.mjs directly for the current player profiles.
Then run export_playerframe_snow.ps1 to bake the game assets.
"""
import json
import math
import subprocess
from pathlib import Path
from PIL import Image, ImageFilter

ART = Path(__file__).resolve().parents[1] / "docs/art/PlayerFrame-S02"
SAMPLE = 8


def contact_y(x, fit):
    arc, ledge = fit["portrait"], fit["ledge"]
    cx, cy = arc["arcCenterPx"]
    radius = arc["radiusPx"]
    if x >= cx + radius:
        return ledge["contactYPx"]
    ring = cy - math.sqrt(max(0, radius**2 - (x-cx)**2))
    return min(ring, ledge["contactYPx"]) if x >= cx else ring


def fitted_material(source, fit, size):
    # Seat both paintings on the same measured contour before feathering the
    # join. Premultiplied blending preserves the painted fringe on transparency.
    layers = []
    for part in (fit["portrait"], fit["ledge"]):
        width, height = part["sizePx"]
        strip = source.crop(part["sourceCropPx"]).resize(
            (width*SAMPLE, height*SAMPLE), Image.Resampling.LANCZOS)
        opaque = strip.getchannel("A").point(lambda a: 255 if a >= 80 else 0)
        layer = Image.new("RGBA", (size[0]*SAMPLE, size[1]*SAMPLE))
        for col in range(strip.width):
            box = (col, 0, col+1, strip.height)
            occupied = opaque.crop(box).getbbox()
            if occupied:
                x = part["leftPx"]*SAMPLE + col
                y = round(contact_y((x+.5)/SAMPLE, fit)*SAMPLE) - occupied[3]
                layer.paste(strip.crop(box), (x, y))
        layers.append(layer.convert("RGBa"))
    left = fit["ledge"]["leftPx"]
    right = fit["portrait"]["leftPx"] + fit["portrait"]["sizePx"][0]
    assert right > left, "The two paintings must overlap on the contact edge"
    ramp = Image.new("L", (layers[0].width, 1))
    ramp.putdata([round(255*min(1, max(0, ((x+.5)/SAMPLE-left)/(right-left))))
                  for x in range(ramp.width)])
    merged = Image.composite(layers[1], layers[0], ramp.resize(layers[0].size))
    return merged.convert("RGBA").resize(size, Image.Resampling.LANCZOS)


def coverage_masks(material, fit):
    # A smoothed top edge and the continuous contact curve give adjacent columns
    # a shared growth front, including across very shallow powder deposits.
    alpha = material.getchannel("A")
    bounds = alpha.point(lambda a: 255 if a > 32 else 0)
    left, _, right, _ = bounds.getbbox()
    heights = Image.new("L", (right - left, 1))
    for x in range(left, right):
        box = bounds.crop((x, 0, x + 1, material.height)).getbbox()
        if box:
            heights.putpixel((x - left, 0), round(8 * max(0, contact_y(x+.5, fit) - box[1])))
    heights = heights.filter(ImageFilter.GaussianBlur(1.35))
    masks = [Image.new("RGBA", material.size) for _ in range(2)]
    for x in range(material.width):
        if not alpha.crop((x, 0, x+1, material.height)).getbbox():
            continue
        top_depth = max(1, heights.getpixel((max(0, min(right-left-1, x-left)), 0)) / 8)
        bottom = contact_y(x+.5, fit)
        for y in range(material.height):
            a = alpha.getpixel((x, y))
            if a:
                depth = (bottom - y - .5) / top_depth
                for mask, shift in zip(masks, (.025*math.cos(x*.055), .085*math.cos(x*.08))):
                    value = round(255 * min(1, max(0, .94 * depth + shift)))
                    mask.putpixel((x, y), (value, value, value, a))
    return masks


def main():
    if "crown" in json.loads((ART / "master.json").read_text(encoding="utf-8")):
        subprocess.run(["node", "dev/fit_playerframe_crown.mjs"], cwd=ART.parents[2], check=True)
        return
    for path in [ART / "master.json", *sorted(ART.glob("V??/master.json"))]:
        master = json.loads(path.read_text(encoding="utf-8"))
        fit = master["sourceFit"]
        size = master["canvas"]["widthPx"], master["canvas"]["heightPx"]
        with Image.open(path.parent / fit["source"]) as original:
            image = fitted_material(original.convert("RGBA"), fit, size)
        image.save(path.parent / master["material"])
        for mask, state in zip(coverage_masks(image, fit), ("growth", "thaw")):
            mask.save(path.parent / master[state]["mask"])


if __name__ == "__main__":
    main()
