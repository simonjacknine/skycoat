"""Verify PlayerFrame S02/S04 and the registered R05 thaw and repair sequences. Optionally render private proofs on the native reference.
Usage: python dev/proof_playerframe_snow.py [original-screenshot.jpg output-directory]
Requires Pillow and lupa.lua51. Run at the repository root.
"""
import json
import sys
from pathlib import Path
from lupa.lua51 import LuaRuntime
from PIL import Image, ImageChops, ImageDraw

ART = Path("docs/art/PlayerFrame-S02")
RATIO = 198 * 1.8 / 256


def snow_layers():
    # Resolve shared R05 remnants and the transition to each real S04 rest
    # through the same tables as the addon. File names alone are ambiguous.
    return LuaRuntime().execute("""
        local palette={}
        for _, name in ipairs({"PlayerFrameSnow","PlayerFrameSurfaceData","PlayerFrameSurface"}) do
            assert(loadfile("Skycoat_Palettes/Blizzard/"..name..".lua"))("Skycoat_Palettes",palette)
        end
        return palette.playerSnow
    """)


def texture(path):
    path = path.replace("\\", "/")
    assert path.startswith("Interface/AddOns/Skycoat_Palettes/Media/PlayerFrame/"), path
    with Image.open(path.removeprefix("Interface/AddOns/")) as source:
        return source.convert("RGBA")


def sequence(paths):
    return [texture(paths[i]) for i in range(1, len(paths)+1)]


def exported_color(pixel):
    # Match the color conversion in export_playerframe_snow.py. The source PNGs retain
    # their painted colors, while the shipped banks use diffuse winter light.
    r, g, b, a = pixel
    light = .32*r + .55*g + .13*b
    cold = min(1, max(0, (light - 60) / 130))
    return (round(r + (light*.965 - r)*cold),
            round(g + (min(255, light + 6) - g)*cold),
            round(b + (min(255, max(b, light + 22)) - b)*cold), a)


def export_pose(path):
    with Image.open(path) as source:
        pose = source.convert("RGBA")
    pixels = pose.get_flattened_data() if hasattr(pose, "get_flattened_data") else pose.getdata()
    pose.putdata([exported_color(pixel) for pixel in pixels])
    return pose


def mass(image):
    return sum(i * n for i, n in enumerate(image.getchannel("A").histogram()))


def check_growth(tag, series):
    weights = list(map(mass, series))
    assert weights[0] > 0 and all(a < b for a, b in zip(weights, weights[1:])), (tag, weights)


def overlay(photo, cover, fragment=None, offset=(0, 0)):
    canvas = photo.crop((1680, 788, 2120, 1008)).convert("RGBA")
    for layer, (x, y) in ((cover, (0, 0)), (fragment, offset)):
        if layer:
            size = tuple(round(v * RATIO) for v in layer.size)
            canvas.alpha_composite(layer.resize(size, Image.Resampling.BICUBIC),
                                   (round(38.4 + x * RATIO), round(45.75 + y * RATIO)))
    return canvas


def check(master_path, layer, photo):
    spec = json.loads(master_path.read_text(encoding="utf-8-sig"))
    tag = spec["variant"]
    grow, thaw = sequence(layer.phases), sequence(layer.thaw)
    assert len(grow) == spec["growth"]["count"] and len(thaw) == spec["thaw"]["count"]
    assert layer.phases[len(grow)].endswith(f"PlayerFrameS02{tag}Full.tga")
    full = grow[-1]
    assert layer.thaw[len(thaw)] == layer.phases[len(grow)]
    states = master_path.parent / "states"
    # From the crown across the joint to the far ledge, one connected body
    # of opaque snow must span the full template. A clear seam fails here.
    mask = full.getchannel("A").point(lambda a: 255 if a >= 80 else 0)
    crown = mask.crop((45, 0, 46, mask.height)).getbbox()
    ImageDraw.floodfill(mask, (45, crown[1]), 128)
    for x in range(45, 242):
        assert mask.crop((x, 0, x+1, mask.height)).histogram()[128], (tag, x, "disconnected cover")
    check_growth(tag, grow)
    check_growth(tag, thaw)
    motion = spec["breaks"][0]["motion"]
    size = motion["cellPx"]
    offset = tuple(motion["canvasOffsetPx"])
    clip = []
    stages = layer.fracture.stages
    phases = spec["breaks"][0]["eligibleGrowthPhases"]
    assert len(stages) == len(phases)
    example = stages[phases.index(10)+1]
    for index, phase in enumerate(phases, 1):
        stage = stages[index]
        assert stage.phase == phase
        crack, rest, atlas = map(texture, (stage.cracked, stage.rest, stage.texture))
        for name, image in (("crack", crack), ("rest", rest)):
            pose = export_pose(states / f"P1-{phase:02}-{name}.png")
            assert pose.tobytes() == image.tobytes(), (tag, phase, name)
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
        after = sequence(stage.after)
        assert len(after) == len(grow) and stage.after[phase] == stage.rest
        assert all(ImageChops.subtract(im.getchannel("A"), rest.getchannel("A")).getbbox() is None
                   for im in after[:phase-1])
        check_growth((tag, phase), after)

    # The painted PNG study and R05 share the same finished cover. Compare
    # intermediate repair poses with their respective starting remnants.
    study = [export_pose(states / f"P1-10-rebuild-{i:02}.png") for i in range(5)]
    assert study[-1].tobytes() == full.tobytes()
    assert ImageChops.subtract(study[0].getchannel("A"), texture(example.rest).getchannel("A")).getbbox() is None
    check_growth(tag, study)
    repair = [texture(stages[len(stages)].rest), *sequence(layer.fracture.rebuild), full]
    assert len(repair) == len(study)
    check_growth(tag, repair)
    if photo:
        poses = grow[2], grow[7], full, texture(example.cracked), texture(example.after[6]), repair[2]
        previews = [overlay(photo, im) for im in poses]
        return previews, clip
    return [], []


def main():
    photo = Image.open(sys.argv[1]) if len(sys.argv) > 2 else None
    masters = [ART / "master.json", *sorted(ART.glob("V??/master.json"))]
    layers = snow_layers()
    assert len(layers) == len(masters)
    rows = [check(path, layers[index], photo) for index, path in enumerate(masters, 1)]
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
