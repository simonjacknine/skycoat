"""Static client UI for the offline preview. Source textures stay outside the addon.

draw_module returns an RGBA image and an independent 0/255 content mask. Rectangles
in data are local output pixels, in (left, top, right, bottom) order. For a player
or target, 'art' is the centered native FrameTexture rectangle. For an action bar,
'buttons', 'border', 'endcaps' (left, right) and 'pager' are measured rectangles.
A tracker can use 'header' to leave space below it for a list of (quest, objective)
pairs in 'quests'. The default draws just the header.

To populate a new reference directory, run python dev/previews/preview_art.py DIRECTORY.
Set SKYCOAT_ART and SKYCOAT_TERRAIN or pass 'art_dir' and 'terrain' in data.
"""

import os
from functools import lru_cache
from pathlib import Path
from urllib.request import urlopen

from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageOps


CACHE = Path(__file__).resolve().parents[2] / ".cache"
ART_DIR = Path(os.environ.get("SKYCOAT_ART", CACHE / "native"))
TERRAIN_PATH = Path(os.environ.get("SKYCOAT_TERRAIN", CACHE / "terrain.png"))
SOURCE = "https://raw.githubusercontent.com/Gethe/wow-ui-textures/04522546e468ac33a7685d5ee5a5f47a9404da76/"
RESAMPLE = Image.Resampling.LANCZOS
SPELLS = (
    "Spell_Frost_FrostBolt02", "Spell_Fire_FlameBolt", "Spell_Frost_FrostNova",
    "Spell_Fire_Fireball02", "Spell_Frost_IceStorm", "Spell_Nature_WispSplode",
    "Spell_Arcane_Blink", "Spell_Nature_Polymorph", "Spell_Frost_FrostArmor02",
    "Spell_Arcane_PortalStormWind", "INV_Potion_51", "INV_Drink_05",
)
ASSETS = {
    "map.png": "HUD/UIMinimap.PNG",
    "quest.png": "QUESTFRAME/QuestTracker.PNG",
    "unit2x.png": "HUD/UIUnitFrame2x.PNG",
    "pmask.png": "HUD/UIUnitFramePlayerPortraitMask.PNG",
    "classic-target.png": "TARGETINGFRAME/UI-TargetingFrame.PNG",
    "cap2x.png": "HUD/UIActionBar2xc60.PNG",
    "action.png": "HUD/UIActionBar.PNG",
    "bar_frame.png": "HUD/UIActionBarFrame2x.PNG",
    "player-face.png": "CHARACTERFRAME/TEMPORARYPORTRAIT-FEMALE-HUMAN.PNG",
    "male.png": "CHARACTERFRAME/TEMPORARYPORTRAIT-MALE-HUMAN.PNG",
    "wolf-face.png": "ICONS/Ability_Hunter_Pet_Wolf.PNG",
    "arrow.png": "MINIMAP/ROTATING-MINIMAPARROW.PNG",
    "quest-pin.png": "MINIMAP/MapQuestHub_Icon32.PNG",
    "inn.png": "MINIMAP/TRACKING/Innkeeper.PNG",
    **{f"spell{i:02}.png": f"ICONS/{name}.PNG" for i, name in enumerate(SPELLS, 1)},
}

# UITextureAtlasElement coordinates from the Forever 1.60.1.71139 export.
# The two legacy preview bounds for the map and header follow the test fixture.
ATLAS = {
    "player": ("unit2x.png", (1, 171, 397, 313)),
    "target": ("unit2x.png", (1, 451, 385, 585)),
    "target-rare": ("unit2x.png", (1, 587, 385, 721)),
    "player-health": ("unit2x.png", (1651, 415, 1899, 455)),
    "player-mana": ("unit2x.png", (637, 547, 885, 567)),
    "target-health": ("unit2x.png", (889, 415, 1141, 455)),
    "target-mana": ("unit2x.png", (657, 503, 925, 523)),
    "reputation": ("unit2x.png", (887, 461, 1157, 497)),
    "corner": ("unit2x.png", (1953, 261, 1999, 307)),
    "medallion": ("classic-target.png", (186, 52, 216, 80)),
    "bar-border": ("bar_frame.png", (1, 1, 111, 111)),
    "slot": ("cap2x.png", (1, 565, 129, 689)),
    "button": ("cap2x.png", (1, 887, 93, 977)),
    "left-gryphon": ("cap2x.png", (1, 1, 481, 281)),
    "right-gryphon": ("cap2x.png", (483, 1, 963, 281)),
    "page-up": ("action.png", (200, 458, 217, 472)),
    "page-down": ("action.png", (234, 358, 251, 372)),
    "minimap": ("map.png", (2, 35, 432, 487)),
    "zoom-in": ("map.png", (485, 140, 502, 157)),
    "zoom-out": ("map.png", (1, 498, 18, 507)),
    "tracker": ("quest.png", (1, 123, 301, 163)),
    "collapse": ("quest.png", (480, 31, 498, 50)),
}


def fetch_assets(directory):
    directory = Path(directory)
    directory.mkdir(parents=True, exist_ok=True)
    for filename, remote in ASSETS.items():
        dest = directory / filename
        if dest.exists():
            continue
        with urlopen(SOURCE + remote, timeout=20) as response:
            data = response.read()
        if not data.startswith(bytes.fromhex("89504e470d0a1a0a")):
            raise ValueError(f"{remote} did not return a PNG")
        dest.write_bytes(data)


@lru_cache(maxsize=64)
def _read(path):
    with Image.open(path) as source:
        return source.convert("RGBA")


@lru_cache(maxsize=96)
def _art(directory, key):
    source, box = ATLAS.get(key, (key, None))
    sheet = _read(directory / source)
    return sheet.crop(box) if box is not None else sheet


@lru_cache(maxsize=100)
def _font(size, face):
    paths = {
        "game": ("/usr/share/fonts/opentype/urw-base35/P052-Bold.otf", "DejaVuSerif.ttf"),
        "text": ("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", "DejaVuSans.ttf"),
        "number": ("/usr/share/fonts/opentype/urw-base35/NimbusSansNarrow-Bold.otf", "DejaVuSans.ttf"),
    }
    preferred, fallback = paths[face]
    return ImageFont.truetype(preferred if Path(preferred).exists() else fallback, size)


def _text(im, protected, xy, value, size, tint, face="game", anchor="mm"):
    size = max(6, round(size))
    font = _font(size, face)
    stroke = max(1, round(size / 16))
    draw = ImageDraw.Draw(im)
    draw.text(xy, value, font=font, anchor=anchor, fill=tint, stroke_width=stroke, stroke_fill=(15, 13, 11, 240))
    bounds = draw.textbbox(xy, value, font=font, anchor=anchor, stroke_width=stroke)
    protected.paste(255, _pixels(bounds))


def _pixels(rect):
    return tuple(round(edge) for edge in rect)


def _over(dest, patch, rect, protected=None):
    left, top, right, bottom = _pixels(rect)
    if right <= left or bottom <= top:
        return
    scaled = patch.resize((right - left, bottom - top), RESAMPLE)
    dest.alpha_composite(scaled, (left, top))
    if protected is not None:
        alpha = scaled.getchannel("A").point(lambda p: 255 if p > 18 else 0)
        protected.paste(255, (left, top, right, bottom), alpha)


def _disc(source):
    source = source.copy()
    mask = Image.new("L", source.size)
    ImageDraw.Draw(mask).ellipse((0, 0, source.width - 1, source.height - 1), fill=255)
    source.putalpha(ImageChops.multiply(source.getchannel("A"), mask))
    return source


def _centered(x, y, width, height):
    return x - width / 2, y - height / 2, x + width / 2, y + height / 2


def _status(im, protected, directory, key, box, fraction):
    tex = _art(directory, key)
    backdrop = Image.new("RGBA", tex.size, (14, 17, 15, 255))
    backdrop.putalpha(tex.getchannel("A"))
    _over(im, backdrop, box, protected)
    end = round(tex.width * max(0, min(1, fraction)))
    if end:
        l, t, r, b = box
        _over(im, tex.crop((0, 0, end, tex.height)), (l, t, l + (r-l) * end / tex.width, b))


def _unit(im, protected, directory, key, data):
    player = key == "player"
    aw, ah = data.get("native_size", (198, 71) if player else (192, 67))
    art = data.get("art", (0, 0, im.width, im.height))
    sx, sy = (art[2] - art[0]) / aw, (art[3] - art[1]) / ah
    # PlayerFrame.xml and TargetFrame.xml center these regions in a 232×100 button.
    ox = art[0] - (232 - aw) / 2 * sx
    oy = art[1] - (100 - ah) / 2 * sy

    def rect(l, t, r, b):
        return ox + l*sx, oy + t*sy, ox + r*sx, oy + b*sy

    def point(x, y):
        return ox + x*sx, oy + y*sy

    portrait = data.get("portrait", "player-face.png" if player else "male.png")
    face = _art(directory, portrait).copy()
    if portrait == "wolf-face.png":
        face = face.crop((5, 5, 59, 59))
    if player:
        pbox = rect(24, 19, 84, 79)
        mask = _art(directory, "pmask.png").getchannel("A").resize(face.size, RESAMPLE)
        face.putalpha(ImageChops.multiply(face.getchannel("A"), mask))
    else:
        pbox = rect(148, 19, 206, 77)
        face = _disc(face)
        reputation = _art(directory, "reputation")
        redband = ImageOps.colorize(reputation.convert("L"), (20, 6, 5), (180, 51, 37)).convert("RGBA")
        redband.putalpha(reputation.getchannel("A"))
        _over(im, redband, rect(22, 25, 157, 43))
    _over(im, face, pbox, protected)
    bezel = _art(directory, data.get('frame_art', key))
    _over(im, bezel, art)
    # Opaque metal drawn over the portrait is an exposed coating surface.
    # Keep every visible portrait pixel guarded, including translucent edges.
    if player:
        left, top, right, bottom = _pixels(art)
        alpha = bezel.getchannel("A").resize((right-left, bottom-top), RESAMPLE)
        protected.paste(0, (left, top, right, bottom), alpha.point(lambda a: 255 if a == 255 else 0))

    # These bar fills use the geometry of the sampled shared sheets. The native
    # atlas silhouettes include their rounded corners and the target portrait arc.
    if player:
        hp, mp = rect(85, 40.5, 209, 60), rect(85, 61.5, 209, 71)
        name, hpct, mpct = "Aveline", .94, .81
        name_xy = point(147, 33.25)
        numeral_x, level_x = 146.5, 32.5
    else:
        hp, mp = rect(22, 40, 148, 59.5), rect(22, 61, 156, 70.5)
        name, hpct, mpct = "Defiasmagier", .73, .66
        if portrait == "wolf-face.png":
            name, mpct = "Waldwolf", 0
        name_xy = point(83.5, 32.5)
        numeral_x, level_x = 83.5, 199.5
    hpct, mpct = data.get("health", hpct), data.get("mana", mpct)
    _status(im, protected, directory, key + "-health", hp, hpct)
    _status(im, protected, directory, key + "-mana", mp, mpct)
    # The shared player atlas has a square lower right corner at the portrait.
    if player:
        _over(im, _art(directory, "corner"), rect(58.5, 53.5, 81.5, 76.5))
    if "name_box" in data:
        left, top, right, bottom = data["name_box"]
        name_xy = ((left+right)/2, (top+bottom)/2)
    _text(im, protected, name_xy, data.get("name", name), 11.6*sy, (255, 222, 147))
    _text(im, protected, point(numeral_x, 50.1), f"{round(hpct*100)} %", 10.6*sy, (250, 249, 235), "number")
    if mpct:
        _text(im, protected, point(numeral_x, 66), f"{round(mpct*100)} %", 8.5*sy, (234, 243, 255), "number")
    # The Forever XML puts the level at the outer lower corner of each portrait.
    # The pinned art mirror includes the classic target medallion used here.
    badge = _disc(_art(directory, "medallion"))
    _over(im, badge, rect(*_centered(level_x, 73.5, 27, 25.2)), protected)
    _text(im, protected, point(level_x, 73.5), str(data.get("level", 24 if player else 23)),
          12.5*sy, (245, 239, 211), "number")


def _bar_background(im, directory, rect, scale):
    source = _art(directory, "bar-border")
    l, t, r, b = rect
    edge = 12 * scale
    dx, dy = min(edge, (r-l)/2), min(edge, (b-t)/2)
    xs, ys = (l, l+dx, r-dx, r), (t, t+dy, b-dy, b)
    cuts = (0, 24, 86, 110)
    for row in range(3):
        for col in range(3):
            tile = source.crop((cuts[col], cuts[row], cuts[col+1], cuts[row+1]))
            _over(im, tile, (xs[col], ys[row], xs[col+1], ys[row+1]))


def native_trim_alpha(key, atlas, width, height, data):
    """The alpha of the recorded contact MaskTexture at its native geometry."""
    sheet = Image.new('RGBA', (width, height))
    directory = Path(data.get('art_dir', ART_DIR))
    if key in ('player', 'target'):
        art = data.get('frame_art', key)
        assert atlas == f'ui-hud-unitframe-{art}-portraiton', (key, atlas)
        _over(sheet, _art(directory, art), data['art'])
    else:
        assert key == 'actionbar' and atlas == 'ui-hud-actionbar-frame', (key, atlas)
        left, top, right, bottom = data['buttons'][0]
        scale = min((right - left) / 45, (bottom - top) / 45)
        # SetAtlas inherits the native slice guides. Use the same nine tiles as
        # the visible border, without buttons, key labels, or other child art.
        _bar_background(sheet, directory, data['border'], scale)
    return sheet.getchannel('A')


def _actionbar(im, protected, directory, data):
    boxes = data.get("buttons")
    if boxes is None:
        sx, sy = im.width / 572, im.height / 56
        boxes = [((6+i*47)*sx, 6*sy, (51+i*47)*sx, 51*sy) for i in range(12)]
    if not boxes:
        return
    scale = min((boxes[0][2] - boxes[0][0]) / 45, (boxes[0][3] - boxes[0][1]) / 45)
    border = data.get("border", (
        min(b[0] for b in boxes) - 6*scale, min(b[1] for b in boxes) - 6*scale,
        max(b[2] for b in boxes) + 4*scale, max(b[3] for b in boxes) + 5*scale,
    ))
    _bar_background(im, directory, border, scale)
    keys = data.get("keys", ("1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "ß", "´"))
    for index, box in enumerate(boxes):
        left, top, right, bottom = box
        bw, bh = right - left, bottom - top
        _over(im, _art(directory, "slot"), box)
        inset = _pixels((left + .048*bw, top + .048*bh, right - .065*bw, bottom - .065*bh))
        icon = _art(directory, f"spell{index % len(SPELLS) + 1:02}.png").crop((4, 4, 60, 60))
        _over(im, icon, inset, protected)
        _over(im, _art(directory, "button"), (left, top, left + bw * 46/45, bottom))
        if index < len(keys):
            _text(im, protected, (right - bw*.105, top + bh*.105), str(keys[index]), 10.8*bh/45,
                  (244, 241, 220), "number", "rt")
        if index in (10, 11):
            _text(im, protected, (right - bw*.12, bottom - bh*.10), str((5, 12)[index-10]),
                  10.5*bh/45, (255, 250, 222), "number", "rb")
    caps = data.get("endcaps", ())
    for name, box in zip(("left-gryphon", "right-gryphon"), caps):
        if box:
            _over(im, _art(directory, name), box, protected)
    page = data.get("pager")
    if page:
        l, t, r, b = page
        h = (b-t) * 14/34
        _over(im, _art(directory, "page-up"), (l, t, r, t+h), protected)
        _over(im, _art(directory, "page-down"), (l, b-h, r, b), protected)
        _text(im, protected, ((l+r)/2, (t+b)/2), str(data.get("page", 1)), 10*scale,
              (255, 216, 110), "number")


def _minimap(im, protected, directory, data):
    w, h = im.size
    sx, sy = w / 215, h / 226
    cx, cy = w*.5, h*.512
    land = _disc(_read(Path(data.get("terrain", TERRAIN_PATH))))
    _over(im, land, _centered(cx, cy, w*.906, h*(215/226)*.906))
    # Inner aperture measured on the unclipped metal. The ring begins outside
    # this disk in all quadrants, including around the four compass points.
    aperture = _centered(cx, cy, w*.88, h*(215/226)*.88)
    ImageDraw.Draw(protected).ellipse(_pixels(aperture), fill=255)
    _over(im, _art(directory, "minimap"), (0, 0, w, h))
    for marker, x, y, size in (
        ("quest-pin.png", 33, -29, 11.5), ("inn.png", -45, 28, 12),
        ("arrow.png", 0, 0, 21),
    ):
        _over(im, _art(directory, marker), _centered(cx+x*sx, cy+y*sy, size*sx, size*sy), protected)
    # Unit coordinates relative to the map center for the two native controls.
    for key, x, y, bw, bh in (("zoom-in", 88, 68, 17, 17), ("zoom-out", 76, 83, 17, 9)):
        box = _centered(cx+x*sx, cy+y*sy, bw*sx, bh*sy)
        _over(im, _art(directory, key), box)
        protected.paste(255, _pixels(box))


QUESTS = (
    ("Wölfe an der Grenze", "3/8 Zähes Wolfsfleisch"),
    ("Die Tiefenschachtmine", "Erkundet die Tiefenschachtmine."),
)


def draw_tracker_body(width, height, data=None):
    data = data or {}
    im = Image.new("RGBA", (width, height))
    protected = Image.new("L", im.size)
    quests = data.get("quests", QUESTS)
    desired_scale = data.get("scale", width / 280)
    s = min(desired_scale, height / (max(1, len(quests)) * 41))
    y = 9*s
    for title, detail in quests:
        _text(im, protected, (9*s, y), title, 13*s, (255, 206, 104), anchor="lt")
        y += 18*s
        _text(im, protected, (15*s, y), "•  " + detail, 10.4*s, (232, 230, 209), "text", "lt")
        y += 23*s
    return im, protected


def _tracker(im, protected, directory, data):
    header = data.get("header", (0, 0, im.width, im.height))
    left, top, right, bottom = header
    sx, sy = (right - left)/300, (bottom - top)/40
    cy = (top+bottom)/2
    _over(im, _art(directory, "tracker"), header)
    _text(im, protected, (left + 27*sx, cy+.35*sy), data.get("name", "All Objectives"), 14*sy,
          (255, 217, 141), anchor="lm")
    control = _centered(right - 30*sx, cy, 18*sx, 19*sy)
    _over(im, _art(directory, "collapse"), control)
    protected.paste(255, _pixels(control))
    if "header" in data and bottom < im.height and data.get("quests", QUESTS):
        body, mask = draw_tracker_body(round(right-left), im.height-round(bottom),
                                       {"scale": sx, "quests": data.get("quests", QUESTS)})
        im.alpha_composite(body, (round(left), round(bottom)))
        protected.paste(mask, (round(left), round(bottom)))


def draw_module(key, width, height, data=None):
    data = data or {}
    directory = Path(data.get("art_dir", ART_DIR))
    im = Image.new("RGBA", (width, height))
    protected = Image.new("L", im.size)
    if key in ("player", "target"):
        _unit(im, protected, directory, key, data)
    else:
        {"actionbar": _actionbar, "minimap": _minimap, "tracker": _tracker}[key](im, protected, directory, data)
    return im, protected


def main():
    import argparse
    parser = argparse.ArgumentParser(description="Cache the pinned native art for the offline preview.")
    parser.add_argument("directory", type=Path)
    fetch_assets(parser.parse_args().directory)


if __name__ == "__main__":
    main()
