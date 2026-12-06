"""Film three independent mouse gestures on an actual, simulated Skycoat HUD.

Run at workspace root, with the development UI art used by render_preview.py.
python dev/render_brush.py
"""

import argparse
import os
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from lupa.lua51 import LuaRuntime
from PIL import Image, ImageDraw, ImageFont

from render_preview import Capture, KEYS, ROOT
from render_climate import BODY, BRASS, CREAM, LABEL, MUTED, PAPER, RULE, SMALL, SUBTITLE


FPS = 20
SECONDS = 8
CLIP_FRAMES = FPS * SECONDS
SIZE = (1200, 665)
DETAIL = (112, 62)
ZOOM = 5
PANELS = ((32, 174), (608, 174))
NATIVE = (32, 521)
MEASURE = (633, 528)

TITLE = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf', 43)
NUMERAL = ImageFont.truetype('/usr/share/fonts/truetype/open-sans/OpenSans-Regular.ttf', 30)
COMMAND = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf', 15)
CAPTION = ImageFont.truetype('/usr/share/fonts/truetype/open-sans/OpenSans-Regular.ttf', 18)
SNOW = (187, 217, 226)
WATER = (142, 194, 211)
SAND = (230, 187, 129)

CHAPTERS = (
    ('snow', 'Schnee', 'Schnee abstreifen', 'Obere Kante', SNOW, (
        'Über der ersten Taste liegt eine Schneekappe auf der Fassung.',
        'Der Zeiger streift nach rechts über die Kappe. Kleine Schneestücke lösen sich.',
        'Die Schneekappe ist kleiner geworden. Der verzweigte Raureif haftet weiter am Metall.',
    )),
    ('water', 'Wasser', 'Die Pfütze wegwischen', 'Untere Kante', WATER, (
        'Unter der ersten Taste hat sich Regenwasser zu einer Pfütze gesammelt.',
        'Der Zeiger fährt nach links durch das Wasser. Einzelne Tropfen lösen sich von der Pfütze.',
        'Unter der ersten Taste ist die Pfütze geschrumpft. Rechts hängt noch Wasser an der Fassung.',
    )),
    ('sand', 'Sand', 'Sand wegstreichen', 'Obere Kante', SAND, (
        'Nach einem Sandsturm in Tanaris liegt ein Sandrücken über der ersten Taste.',
        'Der Zeiger streicht nach rechts über die Wehe. Feine Körner fliegen von der Kante.',
        'Die gewischte Ecke trägt weniger Sand. Auf der rechten Vergleichsaufnahme bleibt die Wehe stehen.',
    )),
)


class BrushCapture(Capture):
    def __init__(self, chapter, enabled):
        self.lua = LuaRuntime(unpack_returned_tuples=True)
        self.p = self.lua.execute('return dofile("dev/brush_preview.lua")')
        self.kind = 'brush'
        self.native = None
        self.tag = None
        self.outside = dict.fromkeys(KEYS, 0)
        cx, cy, self.normal = self.p.prepare(chapter, enabled)
        self.direction = -1 if chapter == 'water' else 1
        # A little more space outside the metal keeps the lifted particles in
        # frame. Both independent clients use the same camera and native scale.
        left, top = round(cx - DETAIL[0] / 2), round(cy - DETAIL[1] / 2 + self.normal * 3)
        self.closeup = (left, top, left + DETAIL[0], top + DETAIL[1])
        bounds, _ = self.p.art('actionbar')
        left = round((bounds[1] + bounds[3]) / 2) - 280
        top = round((bounds[2] + bounds[4]) / 2) - 42
        self.bar = (left, top, left + 560, top + 84)
        assert self.bar[0] <= bounds[1] < bounds[3] <= self.bar[2]

    def sample(self, index):
        if index:
            for _ in range(2):
                self.p.step(.5 / FPS)
        x, y, mass, particles = self.p.readout()
        return (x, y), mass, particles.split()


def cursor_polygon(point, direction, normal, factor):
    # Only the display glyph is authored here. Its pointed pixel is the exact
    # recorded GetCursorPosition. Turn its tail away from buttons and labels.
    x, y = point
    shape = ((0, 0), (3, 12), (5, 8), (9, 12), (11, 10), (7, 6), (12, 4))
    return [(round(x - direction * dx * factor), round(y + normal * dy * factor)) for dx, dy in shape]


def panel_picture(hud, camera, crop, scale, point):
    x0, y0, x1, y1 = crop
    width, height = (x1 - x0) * scale, (y1 - y0) * scale
    pic = hud.crop(crop)
    if scale > 1:
        pic = pic.resize((width, height), Image.Resampling.NEAREST)
    tip = ((point[0] - x0) * scale, (point[1] - y0) * scale)
    poly = cursor_polygon(tip, camera.direction, camera.normal, .76 if scale == 1 else 1.65)
    protected = Image.fromarray(camera.native.protected[y0:y1, x0:x1]).resize(pic.size, Image.Resampling.NEAREST)
    pointer = Image.new('1', pic.size)
    ImageDraw.Draw(pointer).polygon(poly, fill=1)
    assert not np.any(np.asarray(protected) & np.asarray(pointer)), 'cursor covers a protected native control'
    d = ImageDraw.Draw(pic)
    d.polygon(poly, fill=(249, 246, 232))
    d.line(poly + poly[:1], fill=(24, 32, 34), width=1 if scale == 1 else 2, joint='curve')
    return pic


def title_row(d, x, y, title, size, tint=CREAM):
    d.text((x, y), title, font=SUBTITLE, fill=tint)
    d.text((x + 560, y + 2), size, font=SMALL, fill=MUTED, anchor='ra')


def draw_board(clients, huds, point, masses, chapter, local):
    _, _, title, location, tint, captions = CHAPTERS[chapter]
    total = SECONDS * len(CHAPTERS)
    time = chapter * SECONDS + local
    board = Image.new('RGB', SIZE, PAPER)
    d = ImageDraw.Draw(board)
    d.text((32, 15), 'SKYCOAT   /   WISCHMODUS', font=LABEL, fill=BRASS)
    d.text((1168, 14), f'Simulierter Client     ·     0:{int(time):02d} / 0:{total:02d}',
           font=SMALL, fill=MUTED, anchor='ra')
    d.line((32, 43, 1168, 43), fill=RULE)
    d.text((30, 50), title, font=TITLE, fill=CREAM)
    phase = 0 if local < 2.45 else 1 if local < 4.8 else 2
    d.text((32, 112), captions[phase], font=CAPTION, fill=BODY)

    for (x, y), client, hud, label in zip(PANELS, clients, huds, ('Wischmodus an', 'Wischmodus aus')):
        title_row(d, x, y - 28, label, f'{location}   ·   {ZOOM}×')
        pic = panel_picture(hud, client, client.closeup, ZOOM, point)
        board.paste(pic, (x, y))
        d.rectangle((x - 1, y - 1, x + pic.width, y + pic.height), outline=RULE)

    x, y = NATIVE
    title_row(d, x, y - 28, 'Aktionsleiste mit Wischmodus', 'Spielgröße   ·   1×')
    pic = panel_picture(huds[0], clients[0], clients[0].bar, 1, point)
    board.paste(pic, (x, y))
    d.rectangle((x - 1, y - 1, x + pic.width, y + pic.height), outline=RULE)

    x, y = MEASURE
    d.text((x, NATIVE[1] - 28), 'Material am gewischten Rand', font=SUBTITLE, fill=CREAM)
    share = masses[0] / masses[1]
    d.text((x - 1, y - 3), f'{round(100 * share)} %', font=NUMERAL, fill=tint)
    d.text((x + 117, y + 11), 'der Menge im Vergleich rechts', font=SMALL, fill=BODY)
    d.line((x, y + 44, 1167, y + 44), fill=RULE, width=4)
    d.line((x, y + 44, x + round((1167 - x) * min(1, share)), y + 44), fill=tint, width=4)
    d.text((x, y + 54), 'Beide Aufnahmen verwenden dieselbe Mausbewegung ohne Klick.', font=SMALL, fill=MUTED)

    d.line((32, 619, 1168, 619), fill=RULE)
    for index, (_, label, _, _, color, _) in enumerate(CHAPTERS):
        x = 32 + 132 * index
        pos = max(0, min(1, (time / SECONDS) - index))
        d.text((x, 631), label, font=LABEL, fill=CREAM if index == chapter else MUTED)
        d.line((x, 655, x + 110, 655), fill=RULE, width=2)
        if pos:
            d.line((x, 655, x + round(110 * pos), 655), fill=color, width=2)
    d.text((790, 635), 'Aktivieren', font=SMALL, fill=MUTED, anchor='ra')
    d.text((805, 632), '/skycoat wischen an', font=COMMAND, fill=BODY)
    d.text((1168, 635), 'Standardmäßig aus', font=SMALL, fill=MUTED, anchor='ra')
    return board


def spray_sample(camera, frame, t, point):
    # Read again with only the exact live spray regions removed. Count exterior
    # native pixels, then choose the strongest unoccluded samples for GIF QA.
    captured = camera.p.regions
    camera.p.regions = camera.p.withoutSpray
    try:
        clean = camera.frame(t)
    finally:
        camera.p.regions = captured
    x0, y0, x1, y1 = camera.closeup
    painted = np.asarray(frame.crop(camera.closeup), dtype='i2')
    background = np.asarray(clean.crop(camera.closeup), dtype='i2')
    delta = (abs(painted - background).max(axis=2) *
             camera.native.empty[y0:y1, x0:x1])
    yy, xx = np.where(delta > 7)
    if not len(xx):
        return 0, []
    tip = ((point[0] - x0) * ZOOM, (point[1] - y0) * ZOOM)
    pointer = Image.new('1', (DETAIL[0] * ZOOM, DETAIL[1] * ZOOM))
    poly = cursor_polygon(tip, camera.direction, camera.normal, 1.65)
    d = ImageDraw.Draw(pointer)
    d.polygon(poly, fill=1)
    d.line(poly + poly[:1], fill=1, width=5, joint='curve')
    covered = np.asarray(pointer)
    samples = []
    for j in np.argsort(delta[yy, xx])[::-1]:
        h, v = xx[j] * ZOOM + ZOOM // 2, yy[j] * ZOOM + ZOOM // 2
        if not covered[v, h] and delta[yy[j], xx[j]] > 12:
            samples.append((PANELS[0][0] + h, PANELS[0][1] + v,
                            painted[yy[j], xx[j]], background[yy[j], xx[j]]))
            if len(samples) >= 16:
                break
    return len(xx), samples


def verify_clip(name, active, baseline, particles, relative, deltas, projected):
    assert min(baseline) > .12, (name, min(baseline))
    assert max(abs(1 - value) for value in relative[:int(1.6 * FPS)]) < .00001
    assert min(relative) < .78 and relative[-1] < .85, (name, min(relative), relative[-1])
    assert not any(particles[:int(1.6 * FPS)]) and not any(particles[6 * FPS:])
    hit = [i for i, count in enumerate(particles) if count]
    assert len(hit) >= 4 and max(particles) >= 2, (name, hit, max(particles))
    assert max(deltas[5 * FPS:]) > 12, (name, 'invisible local removal', max(deltas))
    assert max(deltas) > 24, (name, 'no visible native pixels', max(deltas))
    assert max(projected) >= 4 and sum(n > 1 for n in projected) >= 3, (name, 'invisible spray', projected)
    print(f'{name}   Kontakt und Partikel {hit[0] / FPS:.2f}–{hit[-1] / FPS:.2f} s   '
          f'{max(particles)} Sprites   Start {active[0]:.3f}   '
          f'Ende {active[-1]:.3f} / {baseline[-1]:.3f} ({relative[-1]:.1%})   '
          f'max. {max(deltas)} unterschiedliche native Pixel   '
          f'{max(projected)} sichtbare Außenpixel allein durch Wischpartikel', flush=True)


def decoded_check(path, probes, spray):
    static = {}
    visible_frames = [0 for _ in CHAPTERS]
    with Image.open(path) as gif:
        assert gif.size == SIZE and gif.n_frames == len(CHAPTERS) * CLIP_FRAMES
        assert gif.info['loop'] == 0
        elapsed = 0
        for i in range(gif.n_frames):
            gif.seek(i)
            elapsed += gif.info['duration']
            assert gif.info['duration'] == 1000 // FPS
            if i not in probes and i not in spray:
                continue
            actual = gif.convert('RGB')
            # The final GIF must keep the actual chromatic/light increment of
            # a detached snow crumb, water bead or dust grain above the HUD.
            if i in spray:
                good = 0
                for x, y, painted, background in spray[i]:
                    vector = painted.astype(float) - background
                    decoded = np.asarray(actual.getpixel((x, y)), dtype=float) - background
                    if decoded @ vector > .34 * (vector @ vector):
                        good += 1
                if good >= 2:
                    visible_frames[i // CLIP_FRAMES] += 1
            if i not in probes:
                continue
            reference, protected = probes[i]
            for p, mask in protected:
                decoded, raw = np.asarray(actual.crop(p)), np.asarray(reference.crop(p))
                assert np.mean(np.abs(decoded.astype(float) - raw)) < 9
                key = (i // CLIP_FRAMES, p)
                if key not in static:
                    static[key] = decoded[mask].copy()
                else:
                    assert np.array_equal(decoded[mask], static[key]), ('protected GIF pixels', i, p)
            if i % CLIP_FRAMES >= 5 * FPS:
                w, h = DETAIL[0] * ZOOM, DETAIL[1] * ZOOM
                pair = [np.asarray(actual.crop((x, y, x + w, y + h)), dtype='i2') for x, y in PANELS]
                # The two cutouts begin at identical GIF dither coordinates.
                different = (np.abs(pair[0] - pair[1]).max(axis=2) > 12).sum()
                assert different > 100, ('material hidden by GIF palette', i, different)
        assert elapsed == len(CHAPTERS) * SECONDS * 1000
        assert min(visible_frames) >= 3, ('GIF spray frames verified outside the native UI', visible_frames)


def masks_for(clients):
    masks = []
    for camera, crop, (x, y), scale in (
            (clients[0], clients[0].closeup, PANELS[0], ZOOM),
            (clients[1], clients[1].closeup, PANELS[1], ZOOM),
            (clients[0], clients[0].bar, NATIVE, 1)):
        x0, y0, x1, y1 = crop
        mask = camera.native.protected[y0:y1, x0:x1].repeat(scale, 0).repeat(scale, 1)
        masks.append(((x, y, x + mask.shape[1], y + mask.shape[0]), mask))
    return masks


def render(destination, sheet=None):
    probes = {}
    spray = {}
    ffmpeg = ['ffmpeg', '-v', 'error', '-nostdin', '-y', '-filter_threads', '1', '-threads', '2']
    with tempfile.TemporaryDirectory(prefix='skycoat-brush-film-', dir=destination.parent) as temp:
        temp = Path(temp)
        source, palette, gif = temp / 'source.mkv', temp / 'palette.png', temp / 'result.gif'
        writer = None
        if sheet is None:
            writer = subprocess.Popen(ffmpeg + ['-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{SIZE[0]}x{SIZE[1]}',
                                      '-framerate', str(FPS), '-i', 'pipe:0', '-c:v', 'ffv1', '-level', '3',
                                      '-threads', '2', str(source)], stdin=subprocess.PIPE)
        try:
            for chapter, (name, *_) in enumerate(CHAPTERS):
                clients = [BrushCapture(name, mode) for mode in (True, False)]
                assert clients[0].closeup == clients[1].closeup and clients[0].bar == clients[1].bar
                active, baseline, particles, relative, deltas, projected = [], [], [], [], [], []
                times = {0, 46, 55, 60, 67, 74, 83, 106, 154}
                for i in range(CLIP_FRAMES):
                    states = [client.sample(i) for client in clients]
                    point = states[0][0]
                    assert point == states[1][0] and not states[1][2]
                    masses = (states[0][1], states[1][1])
                    active.append(masses[0])
                    baseline.append(masses[1])
                    relative.append(masses[0] / masses[1])
                    particles.append(len(states[0][2]))
                    if sheet and i not in times:
                        continue
                    local = i / FPS
                    huds = [client.frame(local) for client in clients]
                    if states[0][2]:
                        extent, points = spray_sample(clients[0], huds[0], local, point)
                        projected.append(extent)
                        if points:
                            spray[chapter * CLIP_FRAMES + i] = points
                    native = [np.asarray(hud.crop(client.closeup), dtype='i2') for hud, client in zip(huds, clients)]
                    deltas.append(int((np.abs(native[0] - native[1]).max(axis=2) > 8).sum()))
                    board = draw_board(clients, huds, point, masses, chapter, local)
                    if i in times:
                        probes[chapter * CLIP_FRAMES + i] = (board, masks_for(clients))
                    if writer:
                        writer.stdin.write(board.tobytes())
                if not sheet:
                    verify_clip(name, active, baseline, particles, relative, deltas, projected)
        finally:
            if writer:
                writer.stdin.close()
                if writer.wait():
                    raise RuntimeError('Capturing the native HUD failed')
        if sheet:
            moments = (0, 55, 67, 74, 106)
            contact = Image.new('RGB', (480 * len(moments), 266 * len(CHAPTERS)), PAPER)
            for chapter in range(len(CHAPTERS)):
                for column, moment in enumerate(moments):
                    frame = probes[chapter * CLIP_FRAMES + moment][0]
                    contact.paste(frame.resize((480, 266), Image.Resampling.LANCZOS), (480 * column, 266 * chapter))
            contact.save(sheet)
            return
        subprocess.run(ffmpeg + ['-i', str(source), '-vf', 'palettegen=stats_mode=full:reserve_transparent=1',
                                 '-frames:v', '1', '-threads', '1', str(palette)], check=True)
        subprocess.run(ffmpeg + ['-i', str(source), '-i', str(palette), '-filter_complex_threads', '1', '-lavfi',
                                 'paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle',
                                 '-loop', '0', '-threads', '1', str(gif)], check=True)
        decoded_check(gif, probes, spray)
        os.replace(gif, destination)
    print(f'{destination}   {len(CHAPTERS) * CLIP_FRAMES} Bilder   {len(CHAPTERS) * SECONDS} s   '
          f'{destination.stat().st_size} Bytes', flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, default=ROOT / 'Skycoat-Wischmodus.gif')
    parser.add_argument('--sheet', type=Path, help='inspect the capture at selected gesture times')
    args = parser.parse_args()
    render(args.out, args.sheet)
