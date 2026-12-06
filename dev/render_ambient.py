"""Capture the real live addon in a simulated jungle/desert client. Run at workspace root."""

import argparse
import os
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from lupa.lua51 import LuaRuntime
from PIL import Image, ImageDraw

from render_preview import Capture, KEYS, ROOT, route_crop
from render_climate import BODY, BRASS, CAPTION, CREAM, LABEL, MUTED, PAPER, RULE, SERIF, SMALL, SUBTITLE, VALUE, degree


FRAME_MS = 80
SECONDS = 104
COUNT = SECONDS * 1000 // FRAME_MS
PREROLL = 0
SIZE = (1280, 770)
MINT = (165, 217, 199)
SAND = (230, 181, 113)
STAGES = ((0, 'Schlingendorntal'), (28, "Un’Goro"), (48, 'Tanaris · klar'),
          (68, 'Sturm · leicht'), (76, 'Sturm · stark'), (88, 'Nach dem Sturm'))
SIGNALS = {350: ('travel', 1449), 600: ('travel', 1446), 850: ('storm', 1),
           950: ('storm', 3), 1100: ('storm', None)}
SAMPLE_SECONDS = (0, 10, 26, 28, 40, 47.76, 48, 55.04, 67.2, 68, 72, 76,
                  79.68, 81.92, 82.08, 82.24, 82.4, 82.56, 85.6, 87.6, 88, 91.2, 97.6, 103.2)


def index(second):
    return round(second * 1000 / FRAME_MS)


def stamp(seconds, decimal=False):
    tenths = round(seconds * 10)
    minutes, s = divmod(tenths // 10, 60)
    return f'{minutes}:{s:02d}' + (f',{tenths % 10}' if decimal else '')


class Route(Capture):
    def __init__(self):
        self.lua = LuaRuntime(unpack_returned_tuples=True)
        self.p = self.lua.execute('return dofile("dev/ambient_preview.lua")')
        self.kind = 'ambient'
        self.native = None
        self.tag = None
        self.outside = dict.fromkeys(KEYS, 0)
        self.p.prepare(PREROLL)

    def tick(self, i):
        if i:
            self.p.C.run(FRAME_MS / 1000, 25)
        if i in SIGNALS:
            method, value = SIGNALS[i]
            self.p[method](value)
        return self.p.readout()

    def cameras(self, side):
        left = route_crop(self.p, 'actionbar', (148, 80))
        full, _ = self.p.art('actionbar')
        middle = round(full[1] + full[3])
        right = (middle - left[2], left[1], middle - left[0], left[3])
        rail, _ = self.p.route('actionbar', side)
        end = rail[len(rail)]
        lip_x, lip_y = round(end[1]) - 24, round(end[2]) - 3
        player, _ = self.p.art('player')
        px = round((player[1] + player[3]) / 2) - 145
        py = round((player[2] + player[4]) / 2) - 65
        bx = round((full[1] + full[3]) / 2) - 296
        by = round((full[2] + full[4]) / 2) - 63
        self.panels = (
            (left, (32, 192), 4, 'Linke Leistenkante'),
            (right, (656, 192), 4, 'Rechte Leistenkante'),
            ((lip_x, lip_y, lip_x + 48, lip_y + 22), (32, 555), 6,
             'Ablauf unter Taste 1' if side == 1 else 'Ablauf unter Taste 12'),
            ((px, py, px + 290, py + 132), (344, 555), 1, 'Spielerrahmen'),
            ((bx, by, bx + 592, by + 132), (656, 555), 1, 'Aktionsleiste'),
        )


def drop_episode():
    # Find a rendered liquid drop with several successive, screen-down positions.
    # This exploratory run only selects a fixed camera and a time annotation.
    route = Route()
    series = {1: [], 2: []}
    candidates = []
    for i in range(index(48)):
        s = route.tick(i)
        for side, field in ((1, 'leftDrop'), (2, 'rightDrop')):
            track = series[side]
            y = s[field]
            if track and (y is None or y < track[-1][1]):
                travel = track[-1][1] - track[0][1]
                if len(track) >= 4 and travel > 5:
                    candidates.append((side, track[0][0], track[-1][0], travel))
                track.clear()
            if y is not None:
                track.append((i, y))
    if not candidates:
        raise AssertionError('No rendered clear-weather drop travelled far enough during the jungle scenes')
    # Prefer the same first action button as the heat reel and a full journey.
    return max(candidates, key=lambda e: (e[0] == 1, e[3], -e[1]))


def caption(t, s, drop):
    side, first, last, _ = drop
    at = first * FRAME_MS / 1000
    if at - 2.8 <= t <= last * FRAME_MS / 1000 + 2.8:
        key = '1' if side == 1 else '12'
        return f'Bei {stamp(at, True)} löst sich unter Taste {key} ein Tropfen aus dem Kondenswasser. Der Himmel bleibt klar.'
    if s.map == 1434:
        return 'In der feuchten Dschungelluft beschlägt das Metall. Kleine Wasserperlen sammeln sich am Rand.'
    if s.map == 1449:
        return 'Auch im Krater bleibt die Luft feucht. Der Beschlag haftet auf der Fassung, Wasser sammelt sich in den Ecken.'
    if t < 57:
        return 'Die trockene Wüstenluft erreicht den Rahmen. Der mitgebrachte Feuchtefilm zieht sich allmählich zurück.'
    if t < 68:
        return 'Tanaris ist klar. An der geschützten Schulter bleiben feine Körner liegen und bilden einen kleinen Sandrücken.'
    if t < 76:
        return 'Ein leichter Sandsturm setzt ein. Die ersten Böen treiben Körner gegen die angeströmte Rahmenkante.'
    if t < 88:
        origin = 'links' if s.wind >= 0 else 'rechts'
        shelter = 'rechten' if s.wind >= 0 else 'linken'
        return f'Kräftige Böen schlagen von {origin} auf den Rand. An der geschützten {shelter} Ecke wächst die Sandwehe.'
    if t < 94:
        return 'Der Himmel ist wieder klar. Die letzten Körner prallen ab, während die Böen abklingen.'
    return 'Die Einschläge sind abgeklungen. Der abgelagerte Sand bleibt in den Ecken der ruhenden Leiste sichtbar.'


def board(hud, route, t, state, drop):
    im = Image.new('RGB', SIZE, PAPER)
    d = ImageDraw.Draw(im)
    d.text((32, 15), 'SKYCOAT   /   DSCHUNGEL UND WÜSTE   /   SIMULATION', font=LABEL, fill=BRASS)
    weather = state.weather + ((' · leicht' if state.level == 1 else ' · stark') if state.kind == 'sand' else '')
    d.text((1248, 15), f'Darstellung {state.effect}     |     Wetter {weather}     ·     12:00 Uhr',
           font=SMALL, fill=BODY, anchor='ra')
    d.line((32, 43, 1248, 43), fill=RULE)
    d.text((30, 55), state.place, font=SERIF, fill=CREAM)
    for x, name, value, color in ((660, 'Modellluft', degree(state.air, 0), CREAM),
                                  (805, 'Luftfeuchte', f'{round(100 * state.humidity)} %', MINT),
                                  (957, 'Beschlag', f'{round(100 * state.condensation)} %', MINT),
                                  (1110, 'Sandaufprall', f'{round(100 * state.impact)} %', SAND)):
        d.text((x, 56), name, font=LABEL, fill=MUTED)
        d.text((x - 1, 76), value, font=VALUE, fill=color)
    d.text((32, 126), caption(t, state, drop), font=CAPTION, fill=BODY)
    for j, (crop, (x, y), scale, name) in enumerate(route.panels):
        w, h = (crop[2] - crop[0]) * scale, (crop[3] - crop[1]) * scale
        qualifier = 'Spielgröße' if scale == 1 else 'Detail'
        if j < 2 and state.kind == 'sand' and abs(state.wind) > .02:
            upwind = 0 if state.wind > 0 else 1
            qualifier = 'Luv · Windseite' if j == upwind else 'Lee · Windschatten'
        d.text((x, y - 27), name, font=SUBTITLE, fill=CREAM)
        d.text((x + w, y - 25), f'{qualifier}   ·   {scale}×', font=SMALL, fill=MUTED, anchor='ra')
        patch = hud.crop(crop)
        if scale != 1:
            patch = patch.resize((w, h), Image.Resampling.NEAREST)
        im.paste(patch, (x, y))
        d.rectangle((x - 1, y - 1, x + w, y + h), outline=RULE)

    d.line((32, 701, 1248, 701), fill=RULE)
    d.text((32, 708), 'Sanddepot an der oberen Ecke', font=LABEL, fill=CREAM)
    d.text((276, 708), f'Links  {round(100 * state.left)} %', font=SMALL, fill=BODY)
    d.text((403, 708), f'Rechts  {round(100 * state.right)} %', font=SMALL, fill=BODY)
    d.text((1248, 707), f'{stamp(t, True)}  /  {stamp(SECONDS)}', font=SUBTITLE, fill=CREAM, anchor='ra')
    for j, (begin, text) in enumerate(STAGES):
        end = STAGES[j + 1][0] if j + 1 < len(STAGES) else SECONDS
        x = round(32 + 1216 * begin / SECONDS)
        x2 = round(32 + 1216 * end / SECONDS) - (4 if end < SECONDS else 0)
        d.line((x, 739, x2, 739), fill=RULE, width=3)
        if t >= begin:
            pos = round(x + (x2 - x) * min(1., (t - begin) / (end - begin)))
            d.line((x, 739, pos, 739), fill=MINT if j < 2 else SAND, width=3)
            if t < end:
                d.ellipse((pos - 3, 736, pos + 3, 742), fill=CREAM)
        d.text((x, 746), text, font=LABEL, fill=CREAM if begin <= t < end else MUTED)
    return im


FAMILIES = {'condensation': 'Condensate', 'drift': 'SandDrift', 'impact': 'SandStrike', 'drop': 'OverDrop'}


def without_family(route, t, family):
    read = route.p.regions
    prefix = FAMILIES[family]

    def without(key, layer):
        rows = read(key, layer).splitlines()
        return '\n'.join(r for r in rows if not r.startswith(prefix))

    route.p.regions = without
    try:
        return route.frame(t)
    finally:
        route.p.regions = read


def difference(hud, baseline):
    return np.max(abs(np.asarray(hud, dtype='i2') - np.asarray(baseline, dtype='i2')), axis=2)


def visible(route, delta):
    return tuple(int(np.count_nonzero(delta[y0:y1, x0:x1] > 7))
                 for (x0, y0, x1, y1), _, _, _ in route.panels)


def medium_hud():
    route = Route()
    route.p.C.command('effekt mittel')
    for i in range(index(40) + 1):
        state = route.tick(i)
    assert state.effect == 'Mittel'
    hud = route.frame(40)
    delta = difference(hud, without_family(route, 40, 'condensation'))
    native = np.asarray(route.native.fg, dtype='i2')
    for name, y, left, right in (('Aktionsleiste', 301, 255, 708), ('Spieler', 113, 132, 268)):
        region = native[y, left:right]
        silver = ((region[:, 3] >= 249) & (np.ptp(region[:, :3], axis=1) < 20)
                  & ~route.native.protected[y, left:right])
        changed = np.count_nonzero(delta[y, left:right][silver] > 5)
        print(f'Mittel · {name}: {changed}/{silver.sum()} native Silberpixel mit sichtbarem Beschlag', flush=True)
        assert changed > 6, (name, changed)


def verify(samples, pixels, drop):
    side, first, last, travel = drop
    field = 'leftDrop' if side == 1 else 'rightDrop'
    seen = [(samples[i][field], pixels[i]['drop'][2]) for i in range(first, last + 1)]
    assert all(y is not None for y, _ in seen) and max(y for y, _ in seen) - min(y for y, _ in seen) > 5
    assert sum(count > 3 for _, count in seen) >= 3, seen
    assert samples[index(40)]['condensation'] > .1 and max(pixels[index(40)]['condensation'][3:]) > 12
    calm = index(67.2)
    assert samples[calm]['kind'] == 'clear' and samples[calm]['impact'] == 0
    assert max(pixels[calm]['drift'][:2]) > 5 and not any(pixels[calm]['impact'])
    peaks = (index(79.68), index(82.4), index(85.6), index(87.6))
    peak = max(peaks, key=lambda i: sum(pixels[i]['impact'][:2]))
    upwind = 0 if samples[peak]['wind'] > 0 else 1
    assert pixels[peak]['impact'][upwind] > 15 and pixels[peak]['impact'][4] > 15, pixels[peak]
    assert pixels[peak]['impact'][upwind] > pixels[peak]['impact'][1 - upwind], pixels[peak]
    light = index(72)
    assert samples[light]['level'] == 1 and samples[peak]['level'] == 3
    assert samples[peak]['impact'] > 2 * samples[light]['impact']
    assert pixels[peak]['impact'][4] > pixels[light]['impact'][4] > 0
    finish = index(103.2)
    assert samples[finish]['condensation'] < .3 * samples[index(40)]['condensation']
    assert samples[finish]['impact'] < .08 and max(pixels[finish]['drift'][:2]) > 5
    assert not any(pixels[finish]['impact'])
    sheltered = ('right', 'left')[upwind]
    exposed = ('left', 'right')[upwind]
    assert samples[finish][sheltered] > 1.5 * samples[finish][exposed]
    print(f'Tropfen an Seite {side}: {first * FRAME_MS / 1000:.2f}–{last * FRAME_MS / 1000:.2f} s, '
          f'{last - first + 1} Bilder, {travel:.1f} native Pixel Fallweg. Starkes Luv bei {peak * FRAME_MS / 1000:.2f} s.', flush=True)


def effect_probes(route, i, drop, hud, baseline, family):
    # Keep raw samples on the same HUD pixels with/without this real draw
    # family. Quantization must still preserve the direction of their change.
    checks = ()
    if family == 'drop' and drop[1] <= i <= drop[2]:
        checks = (2,)
    elif family == 'condensation' and i == index(40):
        checks = (3, 4)
    elif family == 'drift' and i in (index(67.2), index(103.2)):
        checks = (4,)
    elif family == 'impact' and i in (index(82.08), index(82.24), index(82.4), index(82.56)):
        checks = (4,)
    probes = []
    for j in checks:
        rect, (x, y), scale, _ = route.panels[j]
        before = np.asarray(baseline.crop(rect), dtype=np.int16)
        after = np.asarray(hud.crop(rect), dtype=np.int16)
        rows, cols = np.nonzero(np.max(np.abs(after - before), axis=2) >= 12)
        assert len(rows) >= 3, ('source draw family', i, j, family)
        probes.append((family, y + rows * scale + scale // 2, x + cols * scale + scale // 2,
                       before[rows, cols], after[rows, cols]))
    return probes


def check_gif(path, route, references, probes):
    panel_boxes = []
    protected_mask = np.zeros((SIZE[1], SIZE[0]), dtype=bool)
    for (x0, y0, x1, y1), (x, y), k, _ in route.panels:
        mask = route.native.protected[y0:y1, x0:x1].repeat(k, axis=0).repeat(k, axis=1)
        right, bottom = x + mask.shape[1], y + mask.shape[0]
        protected_mask[y:bottom, x:right] |= mask
        panel_boxes.append((x, y, right, bottom))
    protected = None
    kept = {}
    with Image.open(path) as gif:
        assert gif.n_frames == COUNT and gif.info['loop'] == 0 and gif.size == SIZE
        for i in range(COUNT):
            gif.seek(i)
            gif.load()
            assert gif.info['duration'] == FRAME_MS
            image = gif.convert('RGB')
            rgb = np.asarray(image)
            current = rgb[protected_mask]
            if protected is None:
                protected = current
            else:
                assert np.array_equal(current, protected), ('protected GIF pixels', i)
            if i not in references:
                continue
            for family, rows, cols, before, after in probes[i]:
                observed = rgb[rows, cols].astype(np.int32)
                a = np.sum((observed - after) ** 2, axis=1)
                b = np.sum((observed - before) ** 2, axis=1)
                closer = np.count_nonzero(a < b)
                assert closer >= max(2, len(a) // 3), ('encoded family', i, family, closer, len(a))
                kept.setdefault(family, []).append((closer, len(a)))
            for box in panel_boxes:
                sample = np.asarray(image.crop(box))
                expected = np.asarray(references[i].crop(box))
                assert np.mean(np.abs(sample.astype(float) - expected)) < 9, (i, box)
    print('Dekodiertes GIF · native erhaltene Effektpixel', kept, flush=True)
    print(f'{protected_mask.sum()} geschützte Vorschaupixel in allen {COUNT} GIF-Bildern identisch.', flush=True)


def render(destination, sheet=None):
    drop = drop_episode()
    route = Route()
    route.cameras(drop[0])
    selected = {index(s) for s in SAMPLE_SECONDS} | set(range(drop[1], drop[2] + 1))
    references, samples, pixels, probes = {}, {}, {}, {}
    base = ['ffmpeg', '-v', 'error', '-nostdin', '-y', '-filter_threads', '1', '-threads', '2']
    with tempfile.TemporaryDirectory(prefix='skycoat-ambient-', dir=destination.parent) as tmp:
        tmp = Path(tmp)
        source, palette, gif = tmp / 'source.mkv', tmp / 'palette.png', tmp / 'result.gif'
        writer = None if sheet else subprocess.Popen(base + [
            '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{SIZE[0]}x{SIZE[1]}', '-framerate', '25/2',
            '-i', 'pipe:0', '-c:v', 'ffv1', '-level', '3', '-threads', '2', str(source)], stdin=subprocess.PIPE)
        try:
            for i in range(COUNT):
                state = route.tick(i)
                if sheet and i not in selected:
                    continue
                t = i * FRAME_MS / 1000
                hud = route.frame(t)
                image = board(hud, route, t, state, drop)
                if i in selected:
                    samples[i], references[i] = dict(state.items()), image.copy()
                    pixels[i], probes[i] = {}, []
                    for family in FAMILIES:
                        without = without_family(route, t, family)
                        pixels[i][family] = visible(route, difference(hud, without))
                        probes[i].extend(effect_probes(route, i, drop, hud, without, family))
                if writer:
                    writer.stdin.write(image.tobytes())
        finally:
            if writer:
                writer.stdin.close()
                if writer.wait():
                    raise RuntimeError('Capturing the unquantized HUD failed')
        for i in sorted(samples):
            if drop[1] < i < drop[2]:
                continue
            s = samples[i]
            print(f"{i * FRAME_MS / 1000:6.2f} {s['place']} {s['kind']}{s['level']} film {s['condensation']:.3f} "
                  f"impact {s['impact']:.3f} drifts {s['left']:.3f}/{s['right']:.3f} » {pixels[i]}", flush=True)
        verify(samples, pixels, drop)
        if sheet:
            times = (index(26), drop[1] + 2, index(67.2), index(72), index(82.4), index(103.2))
            proof = Image.new('RGB', (1280, 1155), PAPER)
            for j, i in enumerate(times):
                proof.paste(references[i].resize((640, 385), Image.Resampling.LANCZOS), (j % 2 * 640, j // 2 * 385))
            proof.save(sheet)
            return
        medium_hud()
        subprocess.run(base + ['-i', str(source), '-vf', 'palettegen=stats_mode=full:reserve_transparent=1',
                               '-frames:v', '1', '-threads', '1', str(palette)], check=True)
        subprocess.run(base + ['-i', str(source), '-i', str(palette), '-filter_complex_threads', '1', '-lavfi',
                               'paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle',
                               '-loop', '0', '-threads', '1', str(gif)], check=True)
        check_gif(gif, route, references, probes)
        os.replace(gif, destination)
        print(destination, COUNT, 'frames', COUNT * FRAME_MS, 'ms', destination.stat().st_size, 'bytes', flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, default=ROOT / 'Skycoat-Dschungel-und-Wueste.gif')
    parser.add_argument('--sheet', type=Path)
    args = parser.parse_args()
    render(args.out, args.sheet)
