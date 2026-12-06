"""Film the addon's normal live driver travelling through three mocked client zones.

Run in the workspace with the same native art cache and Lua 5.1 as render_preview.py.
python dev/render_climate.py
"""

import argparse
import os
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from lupa.lua51 import LuaRuntime
from PIL import Image, ImageDraw, ImageFont

from render_preview import Capture, KEYS, ROOT, route_crop


FPS = 10
DURATION = 68
FORGE = 8
WINTER = 48
SNOW_PREROLL = 32
RAIN_PREROLL = 8
CLEAR_PREROLL = 9
SIZE = (1280, 664)
ZONE_TIMES = ((0, "Dun Morogh"), (FORGE, "Eisenschmiede"), (WINTER, "Winterquell"))
PROOF_TIMES = (0, FORGE, 12, 14, 17, 20, 29, 42, WINTER, WINTER + .5, 49, 56, DURATION - 1)
PROOF_FRAMES = {round(t * FPS) for t in PROOF_TIMES}
# (module, index of its 1× panel, native y, native x interval) on the real HUD.
METAL_ROWS = (('actionbar', 4, 301, 255, 708), ('player', 3, 113, 132, 268))

PAPER = (17, 26, 29)
RULE = (64, 78, 78)
CREAM = (242, 238, 222)
BODY = (213, 221, 213)
MUTED = (167, 182, 180)
BRASS = (218, 183, 128)
COLD = (171, 216, 227)
HOT = (243, 177, 115)


def face(path, size):
    return ImageFont.truetype('/usr/share/fonts/truetype/' + path, size)


SERIF = face('dejavu/DejaVuSerif.ttf', 48)
VALUE = face('open-sans/OpenSans-Regular.ttf', 33)
CAPTION = face('open-sans/OpenSans-Regular.ttf', 19)
SUBTITLE = face('open-sans/OpenSans-Semibold.ttf', 17)
SMALL = face('open-sans/OpenSans-Regular.ttf', 15)
LABEL = face('open-sans/OpenSans-Semibold.ttf', 14)


class ZoneCapture(Capture):
    def __init__(self):
        self.lua = LuaRuntime(unpack_returned_tuples=True)
        self.p = self.lua.execute('return dofile("dev/climate_preview.lua")')
        self.kind = 'climate'
        self.native = None
        self.tag = None
        self.outside = dict.fromkeys(KEYS, 0)
        self.p.prepare(SNOW_PREROLL, RAIN_PREROLL, CLEAR_PREROLL)
        corner = route_crop(self.p, 'actionbar', (138, 86))
        arc, _ = self.p.route('minimap', 1)
        # The static gold north marker falls just outside the filmed metal.
        shoulder_x, shoulder_y = round(arc[1][1]) - 47, round(arc[1][2]) - 26
        rail, _ = self.p.route('actionbar', 1)
        lip_x, lip_y = round(rail[len(rail)][1]) - 29, round(rail[len(rail)][2]) - 8
        hero_x, hero_y = round(rail[1][1]), round(rail[1][2])
        player, _ = self.p.art('player')
        player_x = round((player[1] + player[3]) / 2) - 152
        player_y = round((player[2] + player[4]) / 2) - 67
        bar_x, bar_y = hero_x - 61, hero_y - 37
        self.panels = (
            (corner, (32, 201), 4, 'Aktionsleiste', 'Linke Ecke'),
            ((shoulder_x, shoulder_y, shoulder_x + 76, shoulder_y + 41),
             (610, 201), 4, 'Minimap', 'Nordwestbogen'),
            ((lip_x, lip_y, lip_x + 52, lip_y + 27),
             (936, 201), 6, 'Unterkante', 'Unter Taste 1'),
            ((player_x, player_y, player_x + 304, player_y + 134),
             (610, 411), 1, 'Spielerrahmen', 'Spielgröße'),
            ((bar_x, bar_y, bar_x + 312, bar_y + 134),
             (936, 411), 1, 'Aktionsleiste', 'Spielgröße'),
        )

    def tick(self, i):
        if i:
            self.p.C.run(1 / FPS, 20)
        if i == FORGE * FPS:
            self.p.travel(1455)
        elif i == WINTER * FPS:
            self.p.travel(1452)
        return self.p.readout()


def degree(value, precision):
    # Avoid a signed zero and use a decimal comma on the German plate.
    rounded = round(value, precision)
    sign = '−' if rounded < 0 else '+' if rounded > 0 else ''
    magnitude = f'{abs(rounded):.{precision}f}'.replace('.', ',')
    return sign + magnitude + ' °C'


def caption(t, s):
    if s.map == 1426:
        return f'Vor Beginn fielen {SNOW_PREROLL} s Schnee und {RAIN_PREROLL} s Regen. Nach {CLEAR_PREROLL} s klarem Himmel liegen Schnee und Eis am Rand.'
    if s.map == 1455:
        if t < FORGE + 3:
            return 'Eis und Schnee kommen mit in die Schmiede. Der Metallrand ist bei der Ankunft noch kalt.'
        if s.metal < 24 or s.steam < .025 and s.glow < .02:
            return 'Das Metall erwärmt sich. Schnee und Eis tauen an derselben Stelle zu Wasser.'
        if s.glow < .18:
            return 'Aus Schnee, Eis und Schmelzwasser steigt Dampf auf. Die Fahnen beginnen direkt am erhitzten Rand.'
        if s.retained > .12:
            return 'Die nassen Stellen dampfen. Am heißen Metallrand wird ein rotgoldenes Glühen sichtbar.'
        return 'Die Mulde ist fast trocken. Auf dem heißen Metall bleibt ein schmaler Glutsaum.'
    if t < WINTER + 4:
        return 'Die Luft wechselt sofort auf Winterkälte. Der warme Metallrand glüht kurz nach und kühlt ab.'
    if s.metal >= 0:
        return 'Die Glut ist erloschen. Das Metall gibt die übrige Wärme aus der Schmiede ab.'
    return 'Auf dem abgekühlten Metall wächst bei klarem Himmel wieder feiner Raureif.'


def phase_percentages(s):
    # Snow at the outlet, liquid in its basin and the basin's ice share one
    # mass scale. These shares exclude separate crystals on the surrounding rim.
    amounts = (s.crust, s.pool, s.glaze)
    total = sum(amounts)
    if not total:
        return (0, 0, 0)
    exact = [100 * value / total for value in amounts]
    whole = [int(value) for value in exact]
    remainder = sorted(range(3), key=lambda i: exact[i] - whole[i], reverse=True)
    for i in remainder[:100 - sum(whole)]:
        whole[i] += 1
    return whole


def film_board(frame, cap, t, s):
    panel = Image.new('RGB', SIZE, PAPER)
    d = ImageDraw.Draw(panel)
    d.text((32, 15), 'SKYCOAT   /   SCHMIEDEHITZE   /   SIMULATION', font=LABEL, fill=BRASS)
    hour, minute = divmod(int(s.minute), 60)
    sky = f'{s.weather}    ·    {hour:02d}:{minute:02d} Uhr'
    d.text((1248, 15), sky, font=SMALL, fill=BODY, anchor='ra')
    d.line((32, 43, 1248, 43), fill=RULE)

    d.text((30, 55), s.place, font=SERIF, fill=CREAM)
    for x, name, value, precision in ((868, 'Luft im Zonenmodell', s.air, int(s.air != int(s.air))),
                                      (1084, 'Metalltemperatur', s.metal, 1)):
        d.text((x, 57), name, font=LABEL, fill=MUTED)
        d.text((x - 1, 76), degree(value, precision), font=VALUE, fill=COLD if value < 0 else HOT)
    d.text((32, 128), caption(t, s), font=CAPTION, fill=BODY)

    for crop, (x, y), scale, name, part in cap.panels:
        width, height = (crop[2] - crop[0]) * scale, (crop[3] - crop[1]) * scale
        d.text((x, y - 27), name, font=SUBTITLE, fill=CREAM)
        d.text((x + width, y - 25), f'{part}   ·   {scale}×', font=SMALL, fill=MUTED, anchor='ra')
        zoom = frame.crop(crop).resize((width, height), Image.Resampling.NEAREST)
        panel.paste(zoom, (x, y))
        d.rectangle((x - 1, y - 1, x + width, y + height), outline=RULE)

    d.line((32, 566, 1248, 566), fill=RULE)
    d.text((32, 579), 'In der Mulde unter Taste 1', font=LABEL, fill=BODY)
    for x, name, share in zip((269, 401, 530), ('Schnee', 'Wasser', 'Eis'), phase_percentages(s)):
        d.text((x, 579), name, font=SMALL, fill=MUTED)
        d.text((x + 102, 579), f'{share} %', font=LABEL, fill=CREAM, anchor='ra')
    remaining = '< 1 %' if 0 < 100 * s.retained < 1 else f'{round(100 * s.retained)} %'
    d.text((693, 579), 'Restmenge gegenüber Filmbeginn', font=SMALL, fill=MUTED)
    d.text((972, 579), remaining, font=LABEL, fill=CREAM, anchor='ra')
    stamp = f'{int(t) // 60}:{int(t) % 60:02d}  /  {DURATION // 60}:{DURATION % 60:02d}'
    d.text((1248, 578), stamp, font=SUBTITLE, fill=CREAM, anchor='ra')
    start, end, baseline = 32, 1248, 618
    for i, (begin, place) in enumerate(ZONE_TIMES):
        next_time = ZONE_TIMES[i + 1][0] if i + 1 < len(ZONE_TIMES) else DURATION
        x = round(start + (end - start) * begin / DURATION)
        x2 = round(start + (end - start) * next_time / DURATION) - (4 if next_time < DURATION else 0)
        elapsed = max(0, min(1, (t - begin) / (next_time - begin)))
        d.line((x, baseline, x2, baseline), fill=RULE, width=3)
        if elapsed or begin == t:
            tint = HOT if i == 1 else COLD
            edge = round(x + (x2 - x) * elapsed)
            d.line((x, baseline, edge, baseline), fill=tint, width=3)
            if t < next_time:
                d.ellipse((edge - 3, baseline - 3, edge + 3, baseline + 3), fill=CREAM)
        d.text((x, baseline + 9), place, font=LABEL, fill=CREAM if s.place == place else MUTED)
    return panel


def compare_gif(path, cap, references):
    masks = []
    for crop, (x, y), scale, _, _ in cap.panels:
        x0, y0, x1, y1 = crop
        mask = cap.native.protected[y0:y1, x0:x1].repeat(scale, 0).repeat(scale, 1)
        masks.append(((x, y, x + mask.shape[1], y + mask.shape[0]), mask))
    static = {}
    cold_lines = {}
    total = 0
    with Image.open(path) as movie:
        assert movie.size == SIZE and movie.n_frames == DURATION * FPS and movie.info['loop'] == 0
        for i in range(movie.n_frames):
            movie.seek(i)
            movie.load()
            assert movie.info['duration'] == 1000 // FPS
            total += movie.info['duration']
            if i not in references:
                continue
            decoded = movie.convert('RGB')
            for box, mask in masks:
                sample = np.asarray(decoded.crop(box))
                source = np.asarray(references[i].crop(box))
                assert np.mean(np.abs(sample.astype(float) - source)) < 9, (i, box)
                if box not in static:
                    static[box] = sample[mask].copy()
                else:
                    assert np.array_equal(sample[mask], static[box]), ('protected GIF pixels', i, box)
            if i in (0, 42 * FPS):
                for module, ix, y, left, right in METAL_ROWS:
                    (x0, y0, x1, _), (x, top), scale, _, _ = cap.panels[ix]
                    assert scale == 1
                    screen_x = x + max(left, x0) - x0
                    width = min(right, x1) - max(left, x0)
                    screen_y = top + y - y0
                    line = np.asarray(decoded.crop((screen_x, screen_y, screen_x + width, screen_y + 1)), dtype='i2')[0]
                    if not i:
                        cold_lines[module] = line.copy()
                    else:
                        difference = line - cold_lines[module]
                        copper = (difference[:, 0] > 12) & (difference[:, 0] > difference[:, 2] + 8)
                        assert copper.sum() > .85 * width, ('decoded metal', module, copper.sum(), width)
                        print(f'{module} GIF size 1×: {copper.sum()}/{width} native pixels redder than cold', flush=True)
    assert total == DURATION * 1000


def layer_difference(cap, actual, instant, family):
    # This second read of the same captured HUD is a diagnostic only. Removing
    # one family from the already-emitted draw list leaves an exact baseline for
    # its visible contribution at native scale. The movie always uses `actual`.
    read = cap.p.regions

    def exclude(line, outer):
        asset = line.split(' ', 1)[0]
        if family == 'steam':
            return asset.startswith('HeatVapor')
        if family == 'contact':
            return asset == 'HeatContact'
        if asset in ('HeatRim', 'HeatContact'):
            return True
        if not outer and asset in ('LightNorth', 'LightSouth'):
            # The masked ring and header use the same light sheets as daylight.
            # Only the production heat layer applies this copper vertex tint.
            red, green, blue = map(float, line.split()[9:12])
            return red > 1.35 * green and green > 1.5 * blue
        return False

    cap.p.regions = lambda key, outer: '\n'.join(line for line in read(key, outer).splitlines()
                                                 if not exclude(line, outer))
    try:
        baseline = cap.frame(instant)
    finally:
        cap.p.regions = read
    return np.asarray(actual, dtype='i2') - np.asarray(baseline, dtype='i2')


def visible_heat_pixels(cap, actual, instant, family):
    delta = np.max(abs(layer_difference(cap, actual, instant, family)), axis=2)
    return tuple(int(np.count_nonzero(delta[y0:y1, x0:x1] > 10))
                 for (x0, y0, x1, y1), _, _, _, _ in cap.panels)


def verify_contact(cap, hud, instant):
    # These are the opaque silver rails in this fixed native layout. Measuring
    # only contact removes the exterior halo, level numbers and protected bars.
    delta = layer_difference(cap, hud, instant, 'contact')
    source = np.asarray(cap.native.fg, dtype='i2')
    hot = np.asarray(hud, dtype='i2')
    for label, _, y, left, right in METAL_ROWS:
        strip = source[y, left:right]
        metal = (strip[:, 3] >= 250) & (strip[:, :3].max(axis=1) - strip[:, :3].min(axis=1) < 20)
        metal &= ~cap.native.protected[y, left:right]
        change = delta[y, left:right][metal]
        copper = (change[:, 0] > 12) & (change[:, 0] > change[:, 2] + 8)
        print(f'{label} native y={y}: {copper.sum()}/{metal.sum()} silver pixels warmed by the real contact layer',
              f'· hot median {np.median(hot[y, left:right][metal], axis=0).astype(int).tolist()}', flush=True)
        assert copper.sum() > .6 * metal.sum() > 5, (label, y, copper.sum(), metal.sum())


def render(destination, sheet=None):
    cap = ZoneCapture()
    samples = {}
    references = {}
    visual = {}
    ffmpeg = ['ffmpeg', '-v', 'error', '-nostdin', '-y', '-filter_threads', '1', '-threads', '2']
    with tempfile.TemporaryDirectory(prefix='skycoat-zone-film-', dir=destination.parent) as tmp:
        tmp = Path(tmp)
        source, palette, gif = tmp / 'source.mkv', tmp / 'palette.png', tmp / 'result.gif'
        encoder = None
        if sheet is None:
            encoder = subprocess.Popen(ffmpeg + [
                '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{SIZE[0]}x{SIZE[1]}', '-framerate', str(FPS),
                '-i', 'pipe:0', '-c:v', 'ffv1', '-level', '3', '-threads', '2', str(source),
            ], stdin=subprocess.PIPE)
        try:
            for i in range(FPS * DURATION):
                s = cap.tick(i)
                sample = i in PROOF_FRAMES
                if sheet and not sample:
                    continue
                instant = i / FPS
                hud = cap.frame(instant)
                frame = film_board(hud, cap, instant, s)
                if sample:
                    references[i] = frame.copy()
                    samples[instant] = dict(s.items())
                    visual[instant] = {
                        'steam': visible_heat_pixels(cap, hud, instant, 'steam'),
                        'glow': visible_heat_pixels(cap, hud, instant, 'glow'),
                    }
                    if instant == 42:
                        verify_contact(cap, hud, instant)
                if encoder:
                    encoder.stdin.write(frame.tobytes())
        finally:
            if encoder:
                encoder.stdin.close()
                if encoder.wait():
                    raise RuntimeError('Capturing the unquantized HUD failed')
        for t, s in samples.items():
            print(f"{t:4.1f} s  {s['place']:<15}  air {s['air']:+.1f}  metal {s['metal']:+.2f}  "
                  f"remaining {s['retained']:.3f}  steam {s['steam']:.3f}  glow {s['glow']:.3f}  "
                  f"native pixels steam {visual[t]['steam']} / glow {visual[t]['glow']}", flush=True)
        if sheet:
            thumb = (640, 332)
            contact = Image.new('RGB', (2 * thumb[0], ((len(references) + 1) // 2) * thumb[1]), PAPER)
            for j, frame in enumerate(references.values()):
                contact.paste(frame.resize(thumb, Image.Resampling.LANCZOS), (j % 2 * thumb[0], j // 2 * thumb[1]))
            contact.save(sheet)
            return
        assert min(cap.outside.values()) > 6, cap.outside
        assert samples[0]['crust'] > .1 and samples[0]['glaze'] > .1 and samples[0]['metal'] < 0
        assert samples[FORGE]['air'] >= 35 and samples[FORGE]['metal'] < 0
        assert samples[FORGE]['glow'] == 0 and not any(visual[FORGE]['glow'])
        assert not any(visual[FORGE]['steam']) and not any(visual[0]['steam'])
        assert samples[14]['steam'] > .1 and samples[14]['glow'] == 0 and not any(visual[14]['glow'])
        assert max(s['footSteam'] for s in samples.values()) > .05
        assert max(max(visual[t]['steam'][:3]) for t in (14, 17, 20, 29)) > 12
        assert visual[17]['steam'][2] > 12, 'vapor must be visible at the filmed receiving lip'
        assert max(max(visual[t]['steam'][3:]) for t in (14, 17, 20, 29)) > 12
        assert samples[42]['retained'] < .06 and samples[42]['glow'] > .5 and min(visual[42]['glow'][3:]) > 12
        assert samples[WINTER]['air'] < 0 < samples[WINTER]['metal'] and samples[WINTER]['glow'] > .5
        assert 0 < samples[WINTER + .5]['glow'] < samples[WINTER]['glow'] and samples[49]['glow'] == 0
        assert samples[DURATION - 1]['metal'] < 0 and samples[DURATION - 1]['frost'] > .08
        assert not any(visual[DURATION - 1]['glow']) and not any(visual[DURATION - 1]['steam'])
        subprocess.run(ffmpeg + ['-i', str(source), '-vf', 'palettegen=stats_mode=full:reserve_transparent=1',
                                 '-frames:v', '1', '-threads', '1', str(palette)], check=True)
        subprocess.run(ffmpeg + ['-i', str(source), '-i', str(palette), '-filter_complex_threads', '1', '-lavfi',
                                 'paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle',
                                 '-loop', '0', '-threads', '1', str(gif)], check=True)
        compare_gif(gif, cap, references)
        os.replace(gif, destination)
        print(f'{destination}  ·  {FPS * DURATION} Bilder  ·  {DURATION} s  ·  {destination.stat().st_size} Bytes', flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, default=ROOT / 'Skycoat-Zonenklima.gif')
    parser.add_argument('--sheet', type=Path, help='inspect material and native pixel changes without encoding a GIF')
    args = parser.parse_args()
    render(args.out, args.sheet)
