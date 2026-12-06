"""Film the addon's 64-second /skycoat sandsturm study on the private UI fixture.

Run at workspace root, with the development art cache used by render_preview.py.
python dev/render_sandwind.py
"""

import argparse
import os
import subprocess
import tempfile
from collections import defaultdict
from dataclasses import dataclass
from pathlib import Path

import numpy as np
from lupa.lua51 import LuaRuntime
from PIL import Image, ImageDraw, ImageFont

from render_preview import Capture, H, KEYS, ROOT, W
from render_climate import BODY, BRASS, CREAM, LABEL, MUTED, PAPER, RULE, SMALL, SUBTITLE


SEED, FPS, SECONDS = 1701, 20, 64
COUNT = FPS * SECONDS
SIZE = (1280, 784)
TIMELINE_Y = SIZE[1] - 37
TITLE = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf', 40)
COPY = ImageFont.truetype('/usr/share/fonts/truetype/open-sans/OpenSans-Regular.ttf', 19)
MONO = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf', 15)
SAND = (229, 184, 116)
STAGES = (
    (0, 'Klar', 'Vor dem Sturm', 'Mittag in Tanaris. Auf den flachen Metallkanten\nliegt erst wenig Sand.'),
    (6, 'Leicht', 'Leichter Sandsturm', 'Die ersten Böen tragen feine Staubfahnen nach rechts.\nAm linken Leistenrand treffen einzelne Körner auf.'),
    (18, 'Mittel', 'Mittlerer Sandsturm', 'Staub zieht in längeren Bögen über die Fassung.\nHinter der rechten Schulter sammelt sich Sand.'),
    (30, 'Stark', 'Starker Sandsturm', 'Körner springen an der Kante. Über der Düne im Lee\nbildet sich gelegentlich ein kleiner Wirbel.'),
    (52, 'Klar', 'Nach dem Sturm', 'Die Böen klingen ab. Auf der rechten Leistenkante\nbleibt der aufgehäufte Sand liegen.'),
)
# These quiet callouts direct attention to the actual seeded camera observations.
# Their copy lives outside every captured HUD pixel.
CALLOUTS = (
    (26.4, 29.8, 'Bei 0:28 hüpfen Körner oberhalb von Taste 1 nach rechts.\nNach zwei flachen Sprüngen rollen sie am Rand weiter.'),
    (35.8, 39.2, 'Bei 0:37 erscheint rechts oben am Kartenring ein Wirbel.\nEr dreht sich kurz über derselben Stelle.'),
    (39.2, 42.8, 'Erst zieht eine Fahne von links über die Leiste.\nBei 0:41 dreht sich ein Wirbel rechts neben der Düne.'),
)

FAMILY = {'sandRibbon': 'ribbon', 'sandCurl': 'curl', 'sandEddy': 'eddy', 'sandHop': 'hop',
          'sandDrift': 'dune', 'sandCrest': 'dune'}


def stamp(sec):
    return f'{int(sec) // 60}:{int(sec) % 60:02}'


@dataclass(frozen=True)
class View:
    key: str
    title: str
    label: str
    crop: tuple
    at: tuple
    scale: int

    @property
    def box(self):
        x, y = self.at
        l, t, r, b = self.crop
        return x, y, x + (r - l) * self.scale, y + (b - t) * self.scale

    def pixels(self, hud):
        pic = hud.crop(self.crop)
        if self.scale > 1:
            pic = pic.resize((pic.width * self.scale, pic.height * self.scale), Image.Resampling.NEAREST)
        return pic

    def contains(self, x, y):
        l, t, r, b = self.crop
        return l + 2 <= x < r - 2 and t + 2 <= y < b - 2


@dataclass(frozen=True)
class Observation:
    key: str
    family: str
    slot: int
    flight: int
    x: float
    y: float
    width: float
    height: float
    alpha: float
    nx: float
    ny: float


def crop(x, y, width, height):
    left, top = round(x), round(y)
    assert 0 <= left <= W - width and 0 <= top <= H - height
    return left, top, left + width, top + height


class SandCapture(Capture):
    def __init__(self):
        self.lua = LuaRuntime(unpack_returned_tuples=True)
        self.p = self.lua.execute('return dofile("dev/sand_preview.lua")')
        self.p.prepare(SEED)
        self.kind, self.tag, self.native = 'sandsturm', None, None
        self.outside = dict.fromkeys(KEYS, 0)
        bounds, _ = self.p.art('actionbar')
        left_rail, _ = self.p.route('actionbar', 1)
        right_rail, _ = self.p.route('actionbar', 2)
        map_art, _ = self.p.art('minimap')
        player_art, _ = self.p.art('player')
        tracker, _ = self.p.art('tracker')
        # Cameras remain locked throughout all five phases. The full bar and
        # both magnifications use the same rendered pixels of the same instant.
        self.views = (
            View('actionbar', 'Aktionsleiste', 'Spielgröße',
                 crop((bounds[1] + bounds[3] - 595) / 2, bounds[2] - 24, 595, 81), (653, 74), 1),
            View('actionbar', 'Linke Leistenkante', 'Windseite',
                 crop(left_rail[1][1] - 73, left_rail[1][2] - 31, 119, 52), (32, 203), 5),
            View('actionbar', 'Rechte Leistenkante', 'Windschatten',
                 crop(right_rail[1][1] - 46, right_rail[1][2] - 31, 119, 52), (653, 203), 5),
            View('minimap', 'Kartenring', 'Oberer Bogen',
                 crop((map_art[1] + map_art[3] - 196) / 2, map_art[2] - 13, 196, 100), (32, 499), 2),
            View('player', 'Spielerrahmen', 'Porträt',
                 crop(player_art[1] + 16, player_art[2] + 8, 196, 100), (444, 499), 2),
            View('tracker', 'Questverfolgung', 'Linker Rand',
                 crop(tracker[1] - 11, tracker[2] - 13, 196, 100), (856, 499), 2),
        )
        self.plates = {}

    def tick(self, i):
        if i:
            self.p.C.advance(1 / FPS)
        state = self.p.state(i / FPS)
        stage = sum(i >= start * FPS for start, *_ in STAGES) - 1
        assert state[0] == ('sand' if stage in (1, 2, 3) else 'clear') and state[1] == (0, 1, 2, 3, 0)[stage]
        if 10 * FPS <= i < 53 * FPS:
            assert state[2] > 0, 'the filmed right corner must actually be sheltered'
        return stage, state

    def observe(self):
        rows = []
        for line in self.p.observations().splitlines():
            key, family, slot, flight, *values = line.split()
            rows.append(Observation(key, family, int(slot), int(flight), *map(float, values)))
        return rows

    def without(self, t, group):
        self.p.omit(group)
        try:
            return self.frame(t)
        finally:
            self.p.omit(None)

    def plate(self, stage, t):
        _, _, title, caption = STAGES[stage]
        for start, end, detail in CALLOUTS:
            if start <= t < end:
                caption = detail
                break
        if (stage, caption) not in self.plates:
            im = Image.new('RGB', SIZE, PAPER)
            d = ImageDraw.Draw(im)
            d.text((32, 14), 'SKYCOAT   /   TANARIS', font=LABEL, fill=BRASS)
            d.text((1008, 14), 'Simulierter WoW-Client mit Lua 5.1    ·    12:00 Uhr', font=SMALL, fill=MUTED, anchor='ra')
            d.line((32, 42, 1248, 42), fill=RULE)
            d.text((30, 50), title, font=TITLE, fill=CREAM)
            d.multiline_text((32, 108), caption, font=COPY, fill=BODY, spacing=3)
            for view in self.views:
                x, y, end, bottom = view.box
                d.text((x, y - 28), view.title, font=SUBTITLE, fill=CREAM)
                d.text((end, y - 25), f'{view.label}   ·   {view.scale}×', font=SMALL, fill=MUTED, anchor='ra')
                d.rectangle((x - 1, y - 1, end, bottom), outline=RULE)
            d.text((32, TIMELINE_Y - 32), '/skycoat sandsturm', font=MONO, fill=BODY)
            for j, (start, tag, *_) in enumerate(STAGES):
                end = STAGES[j + 1][0] if j + 1 < len(STAGES) else SECONDS
                x = 32 + round(1216 * start / SECONDS)
                right = 32 + round(1216 * end / SECONDS) - (4 if end < SECONDS else 0)
                d.line((x, TIMELINE_Y, right, TIMELINE_Y), fill=RULE, width=3)
                d.text((x, TIMELINE_Y + 6), f'{stamp(start)}  {tag}', font=LABEL, fill=CREAM if stage == j else MUTED)
            self.plates[stage, caption] = im
        return self.plates[stage, caption].copy()

    def board(self, i, stage, hud):
        im = self.plate(stage, i / FPS)
        for view in self.views:
            im.paste(view.pixels(hud), view.at)
        t = i / FPS
        d = ImageDraw.Draw(im)
        d.text((1248, 14), f'{stamp(t)}  /  {stamp(SECONDS)}', font=MONO, fill=CREAM, anchor='ra')
        for j, (start, *_) in enumerate(STAGES[:stage + 1]):
            end = STAGES[j + 1][0] if j + 1 < len(STAGES) else SECONDS
            x = 32 + round(1216 * start / SECONDS)
            right = 32 + round(1216 * min(t, end) / SECONDS)
            if end <= t and end < SECONDS:
                right -= 4
            d.line((x, TIMELINE_Y, right, TIMELINE_Y), fill=SAND, width=3)
        return im

    def protected_mask(self):
        mask = np.zeros(SIZE[::-1], dtype=bool)
        for view in self.views:
            l, t, r, b = view.crop
            x, y, end, bottom = view.box
            local = self.native.protected[t:b, l:r]
            mask[y:bottom, x:end] = local.repeat(view.scale, 0).repeat(view.scale, 1)
        assert mask.sum() > 90000
        return mask


def proof_sheet(destination):
    cap = SandCapture()
    moments = (1, 11, 24, 37, 46, 63)
    film = Image.new('RGB', (SIZE[0], SIZE[1] // 2 * 3), PAPER)
    for i in range(COUNT):
        stage, _ = cap.tick(i)
        if i in (t * FPS for t in moments):
            j = moments.index(i // FPS)
            board = cap.board(i, stage, cap.frame(i / FPS))
            film.paste(board.resize((640, SIZE[1] // 2), Image.Resampling.LANCZOS), (640 * (j % 2), SIZE[1] // 2 * (j // 2)))
    film.save(destination)


def scout():
    """Find visible episodes of the real, seeded gusts for palette and motion QA."""
    camera = SandCapture()
    intervals = ((9, 17), (21, 29), (32, 38), (39, 45), (46, 51))
    strongest, states = {}, []
    tracks, footings = defaultdict(list), defaultdict(list)
    eddy, moving, pressure = [], [], []
    for i in range(COUNT):
        _, state = camera.tick(i)
        states.append(state)
        rows = camera.observe()
        eddy.append(any(r.key == 'actionbar' and r.family == 'sandEddy' for r in rows))
        moving.append(any(FAMILY[r.family] != 'dune' for r in rows))
        pressure.append(sum(r.width * r.height * r.alpha for r in rows if FAMILY[r.family] != 'dune'))
        for r in rows:
            group = FAMILY[r.family]
            if i >= 54 * FPS and r.key == 'actionbar' and r.slot == 2 and group == 'dune':
                footings[r.family].append((r.x, r.y + r.height / 2))
            for k, view in enumerate(camera.views[1:], 1):
                if view.key != r.key or not view.contains(r.x, r.y):
                    continue
                if 30 * FPS <= i < 52 * FPS:
                    tracks[r.family, r.key, r.slot, r.flight, k].append((i, r.x, r.y, r.nx, r.ny))
                if group == 'dune' or (group == 'eddy' and k != 2):
                    continue
                # Favor large, clear samples actually inside one of the close-ups.
                weight = r.alpha ** 2 * r.width * r.height * view.scale ** 2
                for window, (start, end) in enumerate(intervals):
                    if start * FPS <= i < end * FPS:
                        mark = group, window
                        if mark not in strongest or weight > strongest[mark][0]:
                            strongest[mark] = weight, i, k
    strong = slice(31 * FPS, 52 * FPS)
    assert 0 < sum(eddy[strong]) < len(eddy[strong]), 'expected intermittent vortices at the lee corner'
    assert not any(moving[:6 * FPS]) and not any(moving[61 * FPS:]), 'actual wind must settle'
    loads = [round(float(np.mean(pressure[start * FPS:end * FPS])), 1) for start, end in ((10, 17), (22, 29), (39, 51))]
    assert 0 < loads[0] < loads[1] < loads[2], ('projected moving sand, light/medium/strong', loads)
    assert states[63 * FPS][5] > max(.25, states[63 * FPS][4] * 1.5)
    assert 0 <= states[5 * FPS][5] < states[25 * FPS][5] < states[50 * FPS][5]
    assert states[16 * FPS][3] < states[40 * FPS][3] and states[63 * FPS][3] < .01
    # Count travel only within an unbroken run of the same issued slot/flight.
    # A recycled sprite or an interval off-screen cannot constitute motion.
    spans = defaultdict(float)
    rotation, rebound = 0, 0
    for (family, key, slot, flight, view), positions in tracks.items():
        indices = np.array([p[0] for p in positions])
        for path in np.split(np.array(positions), np.flatnonzero(np.diff(indices) != 1) + 1):
            travel = np.hypot(path[:, 1] - path[0, 1], path[:, 2] - path[0, 2])
            spans[family] = max(spans[family], float(travel.max()))
            if family == 'sandEddy' and view == 2:
                angle = np.unwrap(np.arctan2(path[:, 4], path[:, 3]))
                rotation = max(rotation, np.ptp(angle))
            if family == 'sandHop' and key == 'actionbar':
                # In top-origin image space, a rising grain goes up to smaller y
                # then lands. Count the smaller side of the observed first arch.
                high = path[:, 2].min()
                rebound = max(rebound, min(path[0, 2] - high, path[-1, 2] - high))
    assert spans['sandRibbon'] > 5 and spans['sandCurl'] > 5 and spans['sandHop'] > 2, dict(spans)
    assert spans['sandEddy'] < .05 and rotation > np.pi and rebound > 2, (spans, rotation, rebound)
    assert set(footings) == {'sandDrift', 'sandCrest'}
    for points in footings.values():
        assert len(points) == 10 * FPS and np.max(np.ptp(points, axis=0)) < .01, 'the lee dune slid after the storm'
    assert all((group, window) in strongest for window in (2, 3, 4) for group in ('ribbon', 'curl', 'hop'))
    assert any(('eddy', window) in strongest for window in (2, 3, 4))
    shots = [(i, group, k) for (group, _), (_, i, k) in strongest.items()]
    shots.extend((i, 'dune', 2) for i in (25 * FPS, 50 * FPS, 59 * FPS, 63 * FPS))
    print(f'Seed {SEED}, right lee. Emitted moving area at the three levels {loads}. '
          f'Action-bar eddy active on {sum(eddy[strong])}/{len(eddy[strong])} strong frames. '
          f'Maximum continuous travel in native pixels {dict((k, round(v, 1)) for k, v in spans.items())}. '
          f'Anchored eddy rotation {np.rad2deg(rotation):.0f}°, measured grain rebound {rebound:.1f} px.', flush=True)
    return sorted(set(shots))


def ffmpeg():
    return ['ffmpeg', '-v', 'error', '-nostdin', '-y', '-filter_threads', '1', '-threads', '2']


def encode_gif(args, palette, destination, loop):
    subprocess.run(ffmpeg() + args + ['-i', str(palette), '-filter_complex_threads', '1', '-lavfi',
                   'paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle',
                   '-loop', str(loop), '-threads', '1', str(destination)], check=True)


def palette_image(palette, reference, material, temp):
    # Sample both the complete film plates and the actual changing exterior
    # pixels. The single global palette keeps native controls stable while also
    # giving soft dust and the small warm highlights a fair share of the colors.
    training = np.concatenate(reference + material)
    padding = (-len(training)) % 1024
    if padding:
        training = np.concatenate((training, training[:padding]))
    path = temp / 'palette-samples.png'
    Image.fromarray(training.reshape(-1, 1024, 3)).save(path)
    subprocess.run(ffmpeg() + ['-i', str(path), '-vf', 'palettegen=stats_mode=full:reserve_transparent=1',
                   '-frames:v', '1', '-threads', '1', str(palette)], check=True)


@dataclass
class Probe:
    index: int
    group: str
    view: View
    ys: np.ndarray
    xs: np.ndarray
    delta: np.ndarray


def collect_probe(i, group, view, hud, clean, native):
    l, t, r, b = view.crop
    actual = np.asarray(hud.crop(view.crop), dtype=np.int16)
    bare = np.asarray(clean.crop(view.crop), dtype=np.int16)
    change = actual - bare
    ys, xs = np.nonzero((np.max(np.abs(change), axis=2) >= 6) & ~native.protected[t:b, l:r])
    return Probe(i, group, view, ys, xs, change[ys, xs])


def averaged_view(frame, view):
    l, t, r, b = view.crop
    return np.asarray(frame.crop(view.box)).reshape(b - t, view.scale, r - l, view.scale, 3).mean(axis=(1, 3))


def verify_gif(path, control, probes, mask, reference):
    # Quantize the identical scene with the selected real Lua family omitted,
    # using the identical palette and Bayer coordinates. Verify the signed RGB
    # increment survives GIF quantization at the source's native pixel locations.
    by_frame = defaultdict(list)
    for j, probe in enumerate(probes):
        by_frame[probe.index].append((j, probe))
    visible = defaultdict(list)
    native_sizes = {}
    with Image.open(path) as gif, Image.open(control) as checks:
        assert gif.size == SIZE and gif.n_frames == COUNT and gif.info['loop'] == 0
        assert checks.n_frames == len(probes)
        duration, original = 0, None
        for i in range(COUNT):
            gif.seek(i)
            assert gif.info['duration'] == 1000 // FPS
            duration += gif.info['duration']
            decoded = gif.convert('RGB')
            protected = np.asarray(decoded)[mask]
            if original is None:
                original = protected.copy()
            else:
                assert np.array_equal(protected, original), ('a protected control changed in the GIF', i)
            if i in reference:
                error = np.mean(np.abs(np.asarray(decoded, dtype=np.int16) - reference[i]))
                assert error < 7, ('palette error', i, error)
            for j, p in by_frame[i]:
                checks.seek(j)
                actual = averaged_view(decoded, p.view)[p.ys, p.xs]
                bare = averaged_view(checks.convert('RGB'), p.view)[p.ys, p.xs]
                signed = np.sum((actual - bare) * p.delta, axis=1)
                power = np.sum(p.delta.astype(float) ** 2, axis=1)
                good = (signed >= .32 * power) & ((np.abs(actual - bare)).max(axis=1) > 3)
                count = int(good.sum())
                visible[p.group].append((i / FPS, count))
                if p.group == 'dune' and np.any(good):
                    native_sizes[i] = (int(np.ptp(p.xs[good])) + 1, int(np.ptp(p.ys[good])) + 1)
        assert duration == SECONDS * 1000
    for group, floor in (('ribbon', 12), ('curl', 6), ('eddy', 4), ('hop', 1)):
        strong = [(t, n) for t, n in visible[group] if 30 < t < 52]
        assert any(n >= floor for _, n in strong), ('hidden by GIF quantization', group, strong)
    for t in (50, 59, 63):
        w, h = native_sizes[t * FPS]
        assert w >= 28 and h >= 7 and dict(visible['dune'])[t] >= 55, ('retained sheltered dune', t, w, h)
    print(f'GIF {duration / 1000:g} s. All {int(mask.sum())} protected film pixels remained identical '
          f'on {COUNT} frames. Visible native pixels by group {dict(visible)}. '
          f'Lee deposits at 50/59/63 s {[native_sizes[t * FPS] for t in (50, 59, 63)]}.', flush=True)


def render(destination):
    shots = scout()
    planned = defaultdict(list)
    for i, group, k in shots:
        planned[i].append((group, k))
    camera = SandCapture()
    checks, reference, training, material = [], {}, [], []
    rng = np.random.default_rng(SEED)
    with tempfile.TemporaryDirectory(prefix='skycoat-sand-film-', dir=destination.parent) as tmp:
        temp = Path(tmp)
        source, palette, gif = temp / 'footage.mkv', temp / 'palette.png', temp / 'film.gif'
        control = temp / 'controls.gif'
        writer = subprocess.Popen(ffmpeg() + ['-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{SIZE[0]}x{SIZE[1]}',
                                  '-framerate', str(FPS), '-i', 'pipe:0', '-c:v', 'ffv1', '-level', '3',
                                  '-threads', '2', str(source)], stdin=subprocess.PIPE)
        try:
            for i in range(COUNT):
                stage, _ = camera.tick(i)
                t = i / FPS
                hud = camera.frame(t)
                frame = camera.board(i, stage, hud)
                writer.stdin.write(frame.tobytes())
                if i in (0, 12 * FPS, 28 * FPS, 44 * FPS, 63 * FPS):
                    whole = np.asarray(frame)
                    reference[i] = whole
                    flat = whole.reshape(-1, 3)
                    training.append(flat[rng.choice(len(flat), 100000, replace=False)])
                if i % FPS == 0:
                    # Learn the actual atmospheric/deposition colors on the
                    # exterior, as well as native HUD art in the full samples.
                    raw = np.asarray(hud)
                    changed = np.max(np.abs(raw.astype(np.int16) - camera.native.base), axis=2) > 3
                    colors = raw[changed & camera.native.empty]
                    if len(colors):
                        material.append(colors[rng.choice(len(colors), min(3000, len(colors)), replace=False)])
                for group, k in planned[i]:
                    clean = camera.without(t, group)
                    saved = camera.board(i, stage, clean)
                    saved.save(temp / f'control-{len(checks):03}.png', compress_level=1)
                    checks.append(collect_probe(i, group, camera.views[k], hud, clean, camera.native))
        finally:
            writer.stdin.close()
            if writer.wait():
                raise RuntimeError('Capturing the native HUD failed')
        palette_image(palette, training, material, temp)
        encode_gif(['-i', str(source)], palette, gif, 0)
        encode_gif(['-framerate', str(FPS), '-i', str(temp / 'control-%03d.png')], palette, control, -1)
        verify_gif(gif, control, checks, camera.protected_mask(), reference)
        os.replace(gif, destination)
    print(f'{destination}   {COUNT} Bilder   {SECONDS} s   {destination.stat().st_size} Bytes', flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, default=ROOT / 'Skycoat-Sandsturm.gif')
    parser.add_argument('--sheet', type=Path, help='inspect six moments of the original Lua capture')
    args = parser.parse_args()
    if args.sheet:
        proof_sheet(args.sheet)
    else:
        render(args.out)
