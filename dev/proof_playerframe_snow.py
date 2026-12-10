"""Verify the shipped snow palettes. Optionally render private proofs on the native reference.
Usage: python dev/proof_playerframe_snow.py [original-screenshot.jpg output-directory]
Requires Pillow. Run at the repository root.
"""
import json
import sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw

ART = Path("docs/art/PlayerFrame-S02")
MEDIA = Path("Skycoat_Palettes/Media/PlayerFrame")
RATIO = 198 * 1.8 / 256


def texture(stem):
    with Image.open(MEDIA / f"PlayerFrame{stem}.tga") as source:
        return source.convert("RGBA")


def mass(image):
    return sum(i * n for i, n in enumerate(image.getchannel("A").histogram()))


def overlay(photo, cover, fragment=None, offset=(0, 0)):
    canvas = photo.crop((1680, 788, 2120, 1008)).convert("RGBA")
    for layer, (x, y) in ((cover, (0, 0)), (fragment, offset)):
        if layer:
            size = tuple(round(v * RATIO) for v in layer.size)
            canvas.alpha_composite(layer.resize(size, Image.Resampling.BICUBIC),
                                   (round(38.4 + x * RATIO), round(45.75 + y * RATIO)))
    return canvas


def check(master_path, photo):
    spec = json.loads(master_path.read_text(encoding="utf-8-sig"))
    tag = spec["variant"]
    full = texture(f"S02{tag}Full")
    # From the crown across the joint to the far ledge, one connected body
    # of opaque snow must span the full template. A clear seam fails here.
    mask = full.getchannel("A").point(lambda a: 255 if a >= 80 else 0)
    crown = mask.crop((45, 0, 46, mask.height)).getbbox()
    ImageDraw.floodfill(mask, (45, crown[1]), 128)
    for x in range(45, 242):
        assert mask.crop((x, 0, x+1, mask.height)).histogram()[128], (tag, x, "disconnected cover")
    grow, thaw = [[texture(f"S02{tag}{state}{i:02}") for i in range(1, 12)] + [full]
                  for state in ("Grow", "Thaw")]
    for series in (grow, thaw):
        weights = list(map(mass, series))
        assert weights[0] > 0 and all(a < b for a, b in zip(weights, weights[1:])), (tag, weights)
    motion = spec["breaks"][0]["motion"]
    size = motion["cellPx"]
    offset = tuple(motion["canvasOffsetPx"])
    clip = []
    for phase in spec["breaks"][0]["eligibleGrowthPhases"]:
        stem = f"S04{tag}P1Stage{phase:02}"
        crack, rest, atlas = [texture(stem + state) for state in ("Crack", "Rest", "Motion")]
        assert crack.getchannel("A").tobytes() == grow[phase-1].getchannel("A").tobytes()
        assert crack.tobytes() != grow[phase-1].tobytes()
        for frame in range(motion["frames"]):
            x = frame % motion["columns"] * size
            y = frame // motion["columns"] * size
            tile = atlas.crop((x, y, x + size, y + size))
            assert mass(tile) > 0, (tag, phase, frame)
            visible = tile.getchannel("A").point(lambda a: 255 if a >= 16 else 0).getbbox()
            assert visible and min(visible[:2]) > 0 and max(visible[2:]) < size, (tag, phase, frame, "clipped")
            if frame < motion["crackHoldFrames"]:
                combined = rest.copy()
                combined.alpha_composite(tile, offset)
                assert combined.tobytes() == crack.tobytes(), (tag, phase, frame, "split")
            if photo and frame >= 7:
                # The native screenshot is chroma green outside the protected HUD.
                for ty in range(size):
                    for tx in range(size):
                        if tile.getpixel((tx, ty))[3] < 96:
                            continue
                        pixel = (int(1718.4 + (offset[0]+tx+.5)*RATIO),
                                 int(833.75 + (offset[1]+ty+.5)*RATIO))
                        r, g, b = photo.getpixel(pixel)[:3]
                        assert g >= 180 and max(r, b) <= 65, (tag, phase, frame, pixel)
            if photo and phase == 10:
                remaining = (motion["frames"] - frame - 1) * motion["seconds"] / motion["frames"]
                fade = min(1, remaining / motion["fadeSeconds"])
                tile.putalpha(tile.getchannel("A").point(lambda a: round(a * fade)))
                clip.append(overlay(photo, rest, tile, offset))
        after = [texture(stem + f"Thaw{i:02}") for i in range(1, phase)]
        assert all(ImageChops.subtract(im.getchannel("A"), rest.getchannel("A")).getbbox() is None
                   for im in after)
    states = master_path.parent / "states"
    rebuild = [Image.open(states / f"P1-10-rebuild-{i:02}.png").convert("RGBA") for i in range(5)]
    assert rebuild[0].tobytes() == texture(f"S04{tag}P1Stage10Thaw06").tobytes()
    assert rebuild[-1].tobytes() == full.tobytes()
    assert sorted(map(mass, rebuild)) == list(map(mass, rebuild))
    if photo:
        previews = [overlay(photo, im) for im in
                    (grow[2], grow[7], full, texture(f"S04{tag}P1Stage10Crack"), rebuild[0], rebuild[2])]
        return previews, clip
    return [], []


def main():
    photo = Image.open(sys.argv[1]) if len(sys.argv) > 2 else None
    masters = [ART / "master.json", *sorted(ART.glob("V??/master.json"))]
    rows = [check(path, photo) for path in masters]
    if photo:
        out = Path(sys.argv[2])
        out.mkdir(parents=True, exist_ok=True)
        board = Image.new("RGB", (6*440, len(rows)*212), "#253243")
        labels = ["Aufbau 3/12", "Aufbau 8/12", "Volle Decke", "Bruch 10/12", "Rest 6/12", "Wiederaufbau"]
        for i, (previews, _) in enumerate(rows):
            for col, preview in enumerate(previews):
                x, y = col*440, i*212
                board.paste(preview.crop((0, 24, 440, 210)), (x, y+22))
                ImageDraw.Draw(board).text((x+10, y+4), f"V{i+1:02}   {labels[col]}", fill="white")
        board.save(out / "PlayerFrame-S02-Fuenf-Varianten.png")
        frames = []
        for f in range(32):
            panel = Image.new("RGB", (3*440, 2*194), "#253243")
            for i, (_, clip) in enumerate(rows):
                panel.paste(clip[f].crop((0, 16, 440, 210)), (i%3*440, i//3*194))
            frames.append(panel)
        frames[0].save(out / "PlayerFrame-S02-Fuenf-Brueche.gif", save_all=True,
                       append_images=frames[1:], duration=[30 if i % 8 < 5 else 20 for i in range(32)], disposal=2)
    print(f"{len(rows)} palettes verified")


if __name__ == "__main__":
    main()
