"""Record /skycoat material through the installed Lua 5.1 client fixture.

Run at the workspace root with the development art cache from render_preview.py.
python dev/render_material.py
Optional --keyframes DIRECTORY saves full-size stills from the verified GIF.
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

from render_brush import cursor_polygon
from render_climate import BODY, BRASS, CREAM, LABEL, MUTED, PAPER, RULE, SMALL, SUBTITLE
from render_preview import Capture, KEYS, ROOT
from render_sandwind import View, averaged_view, collect_probe, crop, ffmpeg, palette_image, stamp


FPS, SECONDS, SEED = 20, 128, 1701
COUNT = FPS * SECONDS
SIZE = (1280, 710)
TITLE = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf', 40)
COPY = ImageFont.truetype('/usr/share/fonts/truetype/open-sans/OpenSans-Regular.ttf', 19)
MONO = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf', 15)
SAND = (230, 185, 116)
CLAY = (222, 164, 114)
WATER = (151, 204, 219)
ICE = (187, 221, 228)
CHAPTERS = (
    (0, 'Kornlawinen', SAND),
    (24, 'Nasser Sand', CLAY),
    (40, 'Wischfurchen', SAND),
    (68, 'Tropfenringe', WATER),
    (91, 'Eiszapfen', ICE),
)
CAMERAS = ((0, 'west'), (31.5, 'wasch'), (40, 'ost'), (51, 'wischen'), (68, 'ablauf'), (91, 'eis'))
WEATHER = {
    ('sand', 3): 'Starker Sandsturm', ('rain', 1): 'Leichter Regen',
    ('rain', 2): 'Mäßiger Regen', ('rain', 3): 'Starker Regen', ('clear', 0): 'Klar',
}
CAPTIONS = (
    (0, 'Der Wind kommt von rechts. Links sammeln sich die ersten Körner auf der Leiste und am Kartenring.'),
    (6, 'Der Sandkamm wächst. Wenn seine Flanke nachgibt, rutscht ein Teil der Körner die Kante hinunter.'),
    (14, 'Bei 0:16 brechen Körner über Taste 1 ab. Bei 0:18 folgen sie am Kartenring dem Bogen nach unten.'),
    (24, 'Die ersten Tropfen treffen den Sand. Einzelne feuchte Stellen dunkeln nach.'),
    (27, 'In der Regenpause ziehen sich die dunklen Flecken zurück. Ein heller Saum bleibt auf dem Sand.'),
    (30, 'Der kräftige Schauer löst Sand aus der Düne. Ockerfarbene Schlieren folgen den Tropfen über die Kante.'),
    (35, 'Der Schauer zieht ab. Unter der ersten Taste und am unteren Kartenbogen sammelt sich der mitgeführte Sand.'),
    (40, 'Die nächste Böe trägt Sand von links heran. Über der letzten Taste baut sich wieder ein Rücken auf.'),
    (51, 'Beide Zeiger bewegen sich gleich. Links kann der Zeiger die Sandwehe über der letzten Taste berühren.'),
    (53.55, 'Links streicht der Zeiger eine Furche in den Sand. Am Ende der Bewegung schiebt sich ein kleiner Wall auf.'),
    (56.5, 'Links kommt der Sand von der Windseite zurück. Rechts trägt die unberührte Kante weiter ihren Kamm.'),
    (68, 'Regen läuft von den Schultern der Rahmen nach unten. An den tieferen Stellen sammelt sich Wasser.'),
    (75, 'Landet eine Perle in der Pfütze, läuft ein heller Ring nach außen. Am vollen Rand lösen sich Tropfen.'),
    (82.5, 'Bei 1:26 treffen an beiden Kanten fast gleichzeitig Perlen auf. Die Wellen laufen bis zum Pfützenrand.'),
    (91, 'In Dun Morogh kühlt das Metall ab. Unter der ersten Taste hängt ein Tropfen am Rand.'),
    (95.55, 'Das Wasser gefriert dort, wo es hängt. Mit jedem Zufluss wächst die Eisspitze nach unten.'),
    (107, 'Der Regen hört auf. Unter der Leiste und am Kartenring bleiben die Zapfen im Frost hängen.'),
    (114, 'In Eisenschmiede wird das Metall warm. An der Spitze sammelt sich eine helle Wasserperle.'),
    (116.6, 'Unter der ersten Taste löst sich die Perle vom Zapfen. An der kürzer werdenden Spitze wächst die nächste.'),
    (120.75, 'Links neben der schmelzenden Spitze steigt feiner Dampf auf. Am Kartenring ist die Fahne kleiner.'),
)


@dataclass(frozen=True)
class Draw:
    family: str
    asset: str
    slot: int
    flight: int
    route: int
    serial: int
    x: float
    y: float
    w: float
    h: float
    alpha: float
    nx: float
    ny: float


def chapter_at(t):
    return max(i for i, (start, _, _) in enumerate(CHAPTERS) if t >= start)


class MaterialCapture(Capture):
    def __init__(self, brush=True):
        self.lua = LuaRuntime(unpack_returned_tuples=True)
        self.p = self.lua.execute('return dofile("dev/material_preview.lua")')
        self.p.prepare(SEED, brush)
        self.kind, self.tag, self.native = 'material', None, None
        self.outside = dict.fromkeys(KEYS, 0)
        self.groups, self.plates, self.masks = {}, {}, {}
        self.setups = {name: self.views(name) for _, name in CAMERAS}
        self.unwiped = MaterialCapture(brush=False) if brush else None
        self.comparison_time, self.comparison_frame = None, None

    def tick(self, i):
        if i:
            self.p.step(1 / FPS)
        if self.unwiped and i < 68 * FPS:
            self.unwiped.tick(i)
            assert self.p.pointer() == self.unwiped.p.pointer(), 'the comparison requires identical passive input'
        return self.p.state(i / FPS)

    def views(self, name):
        side = 2 if name in ('ost', 'wischen') else 1
        lower = name in ('wasch', 'ablauf', 'eis')
        rail_route = self.p.route('actionbar', side)[0]
        rail = rail_route[65 if name in ('ablauf', 'eis') else 1]
        arc = self.p.route('minimap', side)[0][65 if lower else 1]
        player, _ = self.p.art('player')
        bar, _ = self.p.art('actionbar')
        map_art, _ = self.p.art('minimap')
        if lower:
            flat_label, round_label = 'Mulde unter Taste 1', 'Untere Rundung'
            offset_y = 16
        else:
            flat_label = 'Über Taste 1' if side == 1 else 'Über Taste 12'
            round_label = 'Nordwestbogen' if name == 'west' else 'Nordostbogen'
            offset_y = 31
        if name == 'eis':
            flat = View('actionbar', 'Aktionsleiste', 'Tropfkante unter Taste 1',
                        crop(rail[1] - 29, rail[2] - 5, 59, 27), (32, 180), 10)
        elif name == 'wasch':
            # The whole elbow stays in shot as the same ochre bead rounds the
            # upper lip, descends the wall, then reaches the lower reservoir.
            flat = View('actionbar', 'Aktionsleiste', 'Abfluss an der linken Ecke',
                        crop(rail_route[33][1] - 38, rail[2] - 10, 147, 67), (32, 180), 4)
        elif name == 'ablauf':
            flat = View('actionbar', 'Aktionsleiste', flat_label,
                        crop(rail[1] - 37, rail[2] - 10, 74, 34), (32, 180), 8)
        else:
            flat = View('actionbar', 'Wischmodus an' if name == 'wischen' else 'Aktionsleiste', flat_label,
                        crop(rail[1] - 49, rail[2] - offset_y, 98, 45), (32, 180), 6)
        # Both endpoints of the A/B comparison use the same Bayer grid phase.
        if name == 'wischen':
            detail = View('actionbar', 'Wischmodus aus', flat_label, flat.crop, (656, 180), 6)
        elif name == 'eis':
            detail = View('minimap', 'Kartenring', 'Tropfkante am unteren Bogen',
                          crop(arc[1] - 29, arc[2] - 5, 59, 27), (656, 180), 10)
        elif name == 'ablauf':
            detail = View('minimap', 'Kartenring', round_label,
                          crop(arc[1] - 37, arc[2] - 10, 74, 34), (656, 180), 8)
        else:
            detail = View('minimap', 'Kartenring', round_label,
                          crop(arc[1] - 49, arc[2] - (16 if lower else 21), 98, 45), (656, 180), 6)
        return (
            flat,
            detail,
            View('actionbar', 'Aktionsleiste', 'Alle zwölf Tasten',
                 crop((bar[1] + bar[3] - 584) / 2, (bar[2] + bar[4] - 138) / 2, 584, 138), (32, 498), 1),
            View('player', 'Spielerrahmen', 'Porträt und Leisten',
                 crop((player[1] + player[3] - 300) / 2, (player[2] + player[4] - 138) / 2, 300, 138),
                 (640, 498), 1),
            View('minimap', 'Kartenring', 'Unterer Bogen' if lower else 'Oberer Bogen',
                 crop((map_art[1] + map_art[3] - 284) / 2, map_art[4] - 118 if lower else map_art[2] - 16,
                      284, 138), (964, 498), 1),
        )

    def setup(self, t):
        return next(name for start, name in reversed(CAMERAS) if t >= start)

    def group(self, names):
        if names not in self.groups:
            self.groups[names] = self.lua.table_from(dict.fromkeys(names.split(), True))
        return self.groups[names]

    def draws(self, key, names):
        for line in self.p.observations(key, self.group(names)).splitlines():
            family, asset, slot, flight, route, serial, *coords = line.split()
            yield Draw(family, asset, int(slot), int(flight), int(route), int(serial), *map(float, coords))

    def without(self, t, names, parcel_serial=None):
        self.p.omit(self.group(names), parcel_serial)
        try:
            return self.frame(t)
        finally:
            self.p.omit(None)

    def comparison(self, t):
        if self.comparison_time != t:
            self.comparison_frame = self.unwiped.frame(t)
            self.comparison_time = t
        return self.comparison_frame

    def plate(self, t, state, caption):
        chapter = chapter_at(t)
        _, title, accent = CHAPTERS[chapter]
        where, weather, level, *_ = state
        setup = self.setup(t)
        key = chapter, where, weather, level, setup, caption
        if key in self.plates:
            return self.plates[key].copy()
        board = Image.new('RGB', SIZE, PAPER)
        d = ImageDraw.Draw(board)
        d.text((32, 13), 'SKYCOAT   /   MATERIALSPUREN', font=LABEL, fill=BRASS)
        d.text((1032, 13), f'{where}    ·    {WEATHER[weather, level]}    ·    12:00 Uhr',
               font=SMALL, fill=BODY, anchor='ra')
        d.line((32, 42, 1248, 42), fill=RULE)
        d.text((30, 48), title, font=TITLE, fill=CREAM)
        d.text((32, 104), caption, font=COPY, fill=BODY)
        for view in self.setups[setup]:
            x, y, right, bottom = view.box
            d.text((x, y - 28), view.title, font=SUBTITLE, fill=CREAM)
            label = f'{view.label}   ·   {view.scale}×' if view.scale > 1 else 'Spielgröße   ·   1×'
            d.text((right, y - 25), label, font=SMALL, fill=MUTED, anchor='ra')
            d.rectangle((x - 1, y - 1, right, bottom), outline=RULE)
        for j, (start, title, tint) in enumerate(CHAPTERS):
            end = CHAPTERS[j + 1][0] if j + 1 < len(CHAPTERS) else SECONDS
            x = 32 + round(1216 * start / SECONDS)
            right = 32 + round(1216 * end / SECONDS) - (5 if end < SECONDS else 0)
            d.line((x, 669, right, 669), fill=tint if j < chapter else RULE, width=3)
            d.text((x, 681), f'{stamp(start)}  {title}', font=LABEL, fill=CREAM if j == chapter else MUTED)
        self.plates[key] = board
        return board.copy()

    def picture(self, hud, view, point):
        pic = view.pixels(hud)
        if point is None or view.key != 'actionbar' or not view.contains(*point):
            return pic
        l, top, r, b = view.crop
        tip = ((point[0] - l) * view.scale, (point[1] - top) * view.scale)
        polygon = cursor_polygon(tip, 1, -1, .80 if view.scale == 1 else 1.65)
        cursor = Image.new('1', pic.size)
        ImageDraw.Draw(cursor).polygon(polygon, fill=1)
        local_mask = self.native.protected[top:b, l:r].repeat(view.scale, 0).repeat(view.scale, 1)
        assert not np.any(local_mask & np.asarray(cursor)), 'cursor obscures native controls'
        d = ImageDraw.Draw(pic)
        d.polygon(polygon, fill=(249, 246, 232))
        d.line(polygon + polygon[:1], fill=(24, 32, 34), width=1 if view.scale == 1 else 2, joint='curve')
        return pic

    def board(self, i, state, hud, native_only=False):
        t = i / FPS
        caption = next(line for start, line in reversed(CAPTIONS) if t >= start)
        frame = self.plate(t, state, caption)
        setup = self.setup(t)
        for j, view in enumerate(self.setups[setup]):
            source = self.comparison(t) if setup == 'wischen' and j == 1 and not native_only else hud
            frame.paste(self.picture(source, view, self.p.pointer()), view.at)
        d = ImageDraw.Draw(frame)
        d.text((1248, 13), f'{stamp(t)}  /  {stamp(SECONDS)}', font=MONO, fill=CREAM, anchor='ra')
        chapter = chapter_at(t)
        if chapter == 2:
            detail = '/skycoat wischen an'
        elif chapter >= 3:
            metal = round(state[-1])
            detail = f'Metall  {str(metal).replace("-", "−")} °C'
        else:
            detail = '/skycoat material'
        d.text((1248, 65), f'Simulierter WoW-Client    ·    {detail}', font=SMALL, fill=MUTED, anchor='ra')
        start, _, tint = CHAPTERS[chapter]
        x = 32 + round(1216 * start / SECONDS)
        d.line((x, 669, 32 + round(1216 * t / SECONDS), 669), fill=tint, width=3)
        return frame

    def protected(self, setup):
        if setup not in self.masks:
            mask = np.zeros(SIZE[::-1], dtype=bool)
            for view in self.setups[setup]:
                l, t, r, b = view.crop
                x, y, right, bottom = view.box
                part = self.native.protected[t:b, l:r].repeat(view.scale, 0).repeat(view.scale, 1)
                mask[y:bottom, x:right] = part
            assert mask.sum() > 35000
            self.masks[setup] = mask
        return self.masks[setup]


def source_stills(seconds, directory):
    directory.mkdir(parents=True, exist_ok=True)
    camera = MaterialCapture()
    indices = {round(t * FPS) for t in seconds}
    for i in range(max(indices) + 1):
        state = camera.tick(i)
        if i in indices:
            frame = camera.board(i, state, camera.frame(i / FPS))
            frame.save(directory / f'source-{i:04d}.png')


@dataclass(frozen=True)
class Sample:
    name: str
    seconds: float
    families: str | None
    view: int
    visible_pixels: int
    parcel_serial: int | None = None

    @property
    def index(self):
        return round(self.seconds * FPS)


# These are observations of the deterministic, uninterrupted run. Omitting one
# issued family produces its signed native RGB contribution at that instant.
SAMPLES = (
    Sample('Kornlawine auf Metall', 15.75, 'sandSlide', 0, 10),
    Sample('Kornlawine am Ring', 17.75, 'sandSlide', 1, 8),
    Sample('Kerbe im Kamm', 15.75, 'SandCrestCut1 SandCrestCut2', 0, 15),
    Sample('Sand am Fuß der Flanke', 20.25, 'sandToe', 0, 8),
    Sample('Erster nasser Fleck', 24.55, 'sandWet', 0, 15),
    Sample('Zwei nasse Flecken', 25.75, 'sandWet', 0, 35),
    Sample('Trocknungssaum', 28.7, 'sandDryRim', 0, 12),
    Sample('Ockerfarbener Abfluss', 33.55, 'sandWash', 0, 12),
    Sample('Sand in der Mulde', 37.05, 'sandWashPool', 1, 5),
    Sample('Wischfurche nach dem Abheben', 56.3, None, 0, 65),
    Sample('Wall am Ende der Furche', 56.3, 'sandBerm', 0, 15),
    Sample('Ankommende Perle', 85.95, 'runnel rill', 0, 12, 19),
    Sample('Frische Wellenfront', 86.20, 'poolRing poolRingNext', 0, 8, 19),
    Sample('Welle an der Leiste', 86.5, 'poolRing poolRingNext', 0, 18, 19),
    Sample('Welle am Kartenring', 86.6, 'poolRing poolRingNext', 1, 13, 23),
    Sample('Äußerer Wellenbogen', 86.75, 'poolRing poolRingNext', 0, 20, 19),
    Sample('Abgelöster Überlauf', 86.85, 'overflow', 0, 5),
    Sample('Wasser an der Tropfkante', 95.35, 'lipWater', 0, 4),
    Sample('Junger Eiszapfen', 96.5, 'icicle', 0, 5),
    Sample('Ausgewachsener Eiszapfen', 110.5, 'icicle', 0, 25),
    Sample('Eiszapfen am Kartenring', 110.5, 'icicle', 1, 15),
    Sample('Schmelzperle an der Spitze', 116.5, 'icicleTip', 0, 10),
    Sample('Tropfen von der Eisspitze', 117, 'overflow', 0, 6),
    Sample('Dampf an der Eisspitze', 123.5, 'icicleSteam', 0, 8),
    Sample('Dampf am Kartenring', 123.25, 'icicleSteam', 1, 3),
    Sample('Abgetauter Eiszapfen', 127, 'icicle', 0, 6),
)

STILLS = {
    '01-kornlawine': 15.75,
    '02-runder-kartenring': 17.75,
    '03-nasser-sand': 25.75,
    '04-trocknungssaum': 28.7,
    '05-ockerfarbener-abfluss': 33.55,
    '06-sand-in-der-mulde': 37.05,
    '07-wischbewegung': 55.2,
    '08-wischfurche-und-wall': 56.3,
    '09-auffuellung-von-links': 57.0,
    '10-perle-vor-dem-auftreffen': 85.95,
    '11-auftreffen': 86.20,
    '12-tropfenringe': 86.50,
    '13-ring-und-ueberlauf': 86.85,
    '14-wasser-an-der-tropfkante': 95.35,
    '15-erster-eisansatz': 96.5,
    '16-eiszapfen-im-frost': 110.5,
    '17-schmelzperle': 116.5,
    '18-tropfen-von-der-spitze': 117,
    '19-dampf-an-der-eisspitze': 123.5,
    '20-kuerzerer-zapfen': 127,
}


def record_motion(camera, i, history):
    t = i / FPS
    runoff = camera.p.A.runtime.sim.runoff
    if 14 <= t < 19:
        for key in ('actionbar', 'minimap'):
            corner = runoff[key][1]
            slide = next((d for d in camera.draws(key, 'sandSlide') if d.slot == 1), None)
            history[key].append((t, corner.sandToe, corner.slipMass, corner.slipP, slide))
    if t in (24.55, 25.75, 28.7):
        corner = runoff.actionbar[1]
        history['wet'].append((corner.sandWet[1], corner.sandWet[2], corner.sandRim[1], corner.sandRim[2]))
    if 31 <= t < 39:
        for key in ('actionbar', 'minimap'):
            corner = runoff[key][1]
            packet = next((p for _, p in corner.packets.items() if p.serial == 1), None)
            history['wash-' + key].append((corner.poolSediment, packet.p if packet else None,
                                          (packet.sediment or 0) if packet else 0))
    if t in (52, 56.3, 57, 57.6):
        primary = runoff.actionbar[2]
        twin = camera.unwiped.p.A.runtime.sim.runoff.actionbar[2]
        assert twin.furrow is None and abs(primary.drift - twin.drift) < .001
        assert not list(camera.draws('actionbar', 'brushSpray')), 'the groove comparison must exclude flying grains'
        bins = [j for j, mass in sorted(primary.furrow.cuts.items()) if mass > .001] if primary.furrow else []
        history['stroke'].append(bins)
    if 85.85 <= t <= 87.1:
        for key, serial in (('actionbar', 19), ('minimap', 23)):
            corner = runoff[key][1]
            bead = next((p for _, p in corner.packets.items() if p.serial == serial), None)
            waves = [d for d in camera.draws(key, 'poolRing poolRingNext') if d.route == 1 and d.serial == serial]
            drop = next((d for d in camera.draws(key, 'overflow') if d.slot == 1), None)
            history['water-' + key].append((t, corner.pool, bead.p if bead else None, waves, corner.dropP, drop))
    if 91 <= t:
        corner = runoff.actionbar[1]
        history['ice'].append((t, corner.outlet, corner.icicle, corner.tipWater, corner.tipSteam or 0))
        if 116.5 <= t <= 117.15 and corner.tipOrigin:
            drop = next((d for d in camera.draws('actionbar', 'overflow') if d.slot == 1), None)
            if drop:
                history['tip-drop'].append((t, corner.tipOrigin, drop.x, drop.y))


def verify_motion(history):
    for key in ('actionbar', 'minimap'):
        track, landed = [], False
        travel = 0
        for before, after in zip(history[key], history[key][1:]):
            _, old_toe, old_mass, old_p, previous = before
            _, new_toe, new_mass, p, current = after
            if old_mass > 0 and new_mass == 0 and new_toe > old_toe + old_mass * .8:
                landed = True
            if current is None or previous is None or p <= old_p:
                track = []
                continue
            if not track:
                track.append(previous)
            track.append(current)
            travel = max(travel, np.hypot(current.x - track[0].x, current.y - track[0].y))
        assert landed and travel > 6, ('missing real sand slide and landing', key, travel)
        print(f'{key} · Kornlawine legt {travel:.1f} native Pixel zurück und füllt den unteren Sandfuß.', flush=True)
        sandy = history['wash-' + key]
        positions = [progress for _, progress, load in sandy if progress is not None and load > .01]
        transfers = [(moving, after - before) for (before, p, moving), (after, now, _) in zip(sandy, sandy[1:])
                     if p is not None and p > .95 and now is None]
        assert len(positions) > FPS and positions[0] < .05 and positions[-1] > .95
        assert any(abs(moving - arrived) < .001 for moving, arrived in transfers)
        water = {t: (pool, bead, waves, dp, drop) for t, pool, bead, waves, dp, drop in history['water-' + key]}
        before, landing = water[86.15], water[86.2]
        assert before[0] > .3 and before[1] > .95 and not before[2]
        assert landing[0] > before[0] + .05 and landing[1] is None and landing[2]
        phases = {wave.asset[-1] for _, _, waves, _, _ in water.values() for wave in waves}
        assert phases == {'1', '2', '3', '4'} and not water[87.1][2], 'the same wave must expand and expire'
        falling = [drop.y for t, (_, _, _, _, drop) in water.items() if 86.5 <= t <= 86.9 and drop]
        assert len(falling) >= 5 and falling[-1] > falling[0] + 4, ('missing real detached overflow', key, falling)
    first, both, dried = history['wet']
    assert first[0] > .01 and first[1] == 0 and min(both[:2]) > .01 and min(dried[2:]) > .01
    before, swiped, refilling, after = history['stroke']
    assert not before and len(swiped) >= 3 and refilling and not after
    assert swiped[0] < refilling[0] <= swiped[-1] == refilling[-1]
    print(f'Nach dem Abheben bleiben die Fächer {swiped} offen, danach nur {refilling}.', flush=True)
    ice = history['ice']
    first = next(i for i, (_, _, body, _, _) in enumerate(ice) if body > 0)
    assert first > 0 and ice[first - 1][1] > 0, 'ice starts at a wet outlet'
    by_time = {t: (outlet, body, tip, steam) for t, outlet, body, tip, steam in ice}
    growth = [by_time[t][1] for t in (96.5, 100, 107, 114)]
    assert min(growth) > 0 and growth == sorted(growth) and growth[-1] > 5 * growth[0]
    melt = next(t for t, _, _, tip, _ in ice if tip > 0)
    vapor = next(t for t, _, _, _, steam in ice if steam > .001)
    flight = history['tip-drop']
    assert melt < flight[0][0] < flight[-1][0] < vapor
    assert len({origin for _, origin, _, _ in flight}) == 1 and len({x for _, _, x, _ in flight}) == 1
    assert len(flight) >= 8 and flight[-1][3] > flight[0][3] + 3, 'the same tip drop must fall'
    assert by_time[123.5][3] > .05 and by_time[127][1] < growth[-1] / 5
    print(f'Eisbildung ab {ice[first][0]:.2f} s, Schmelzperle ab {melt:.2f} s, '
          f'abgelöster Tropfen ab {flight[0][0]:.2f} s, Dampf ab {vapor:.2f} s.', flush=True)


def collect_controls(camera, samples, directory):
    schedule = defaultdict(list)
    for sample in samples:
        schedule[sample.index].append(sample)
    setups = {next(round(start * FPS) for start, name in CAMERAS if name == setup): setup
              for setup in camera.setups}
    training = {round(t * FPS) for t in (0, 4, 9.5, 15.75, 23, 24.9, 26.4, 30, 34, 39,
                                         45, 54.95, 57, 65, 77, 85, 94, 103, 113, 118, 122, 127)}
    rng = np.random.default_rng(SEED)
    full_colors, edge_colors, checks, base_frames, probes, references = [], [], [], {}, [], {}
    history = defaultdict(list)
    for i in range(COUNT):
        state = camera.tick(i)
        record_motion(camera, i, history)
        if i not in training and i not in setups and i not in schedule:
            continue
        t = i / FPS
        hud = camera.frame(t)
        board = camera.board(i, state, hud)
        if i in setups:
            # Every protected encoded pixel is compared with this independent
            # capture of the native UI on its own, in exactly the same camera.
            base_frames[setups[i]] = len(checks)
            checks.append(camera.board(i, state, Image.fromarray(camera.native.base), native_only=True))
        if i in training or i in schedule:
            flat = np.asarray(board).reshape(-1, 3)
            full_colors.append(flat[rng.choice(len(flat), 46000, replace=False)])
            raw = np.asarray(hud)
            delta = np.abs(raw.astype(np.int16) - camera.native.base).max(axis=2)
            material = raw[(delta > 4) & ~camera.native.protected]
            if len(material):
                edge_colors.append(material[rng.choice(len(material), min(4000, len(material)), replace=False)])
        if i in training:
            references[i] = np.asarray(board.resize((320, 178), Image.Resampling.BOX), dtype=np.int16)
        for sample in schedule[i]:
            bare = camera.without(t, sample.families, sample.parcel_serial) if sample.families else camera.comparison(t)
            view = camera.setups[camera.setup(t)][sample.view]
            probe = collect_probe(i, sample.name, view, hud, bare, camera.native)
            assert len(probe.xs) >= sample.visible_pixels, ('invisible source texture', sample, len(probe.xs))
            probes.append((sample, len(checks), probe))
            checks.append(camera.board(i, state, bare))
    verify_motion(history)
    palette = directory / 'palette.png'
    palette_image(palette, full_colors, edge_colors, directory)
    return palette, checks, base_frames, probes, references


def encode(frames, palette, destination, loop):
    args = ffmpeg() + [
        '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{SIZE[0]}x{SIZE[1]}',
        '-framerate', str(FPS), '-i', 'pipe:0', '-i', str(palette), '-filter_complex_threads', '1',
        '-lavfi', 'paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle',
        '-loop', str(loop), '-threads', '1', str(destination),
    ]
    with subprocess.Popen(args, stdin=subprocess.PIPE) as writer:
        try:
            for frame in frames:
                writer.stdin.write(frame.tobytes())
        except BaseException:
            writer.kill()
            raise
        finally:
            writer.stdin.close()
        if writer.wait():
            raise RuntimeError(f'Encoding {destination.name} failed')


def footage(camera):
    for i in range(COUNT):
        state = camera.tick(i)
        yield camera.board(i, state, camera.frame(i / FPS))


def verify(path, controls_path, camera, bare_frames, probes, references, still_dir):
    by_frame = defaultdict(list)
    for sample, ctrl, probe in probes:
        by_frame[sample.index].append((sample, ctrl, probe))
    saves = {round(seconds * FPS): name for name, seconds in STILLS.items()}
    if still_dir:
        still_dir.mkdir(parents=True, exist_ok=True)
    proofs, widths, heights = {}, {}, {}
    with Image.open(path) as gif, Image.open(controls_path) as controls:
        assert gif.n_frames == COUNT and gif.info['loop'] == 0 and gif.size == SIZE
        assert controls.n_frames == len(bare_frames) + len(probes)
        baseline = {}
        for setup, ctrl in bare_frames.items():
            controls.seek(ctrl)
            baseline[setup] = np.asarray(controls.convert('RGB'))[camera.protected(setup)]
        duration = 0
        for i in range(COUNT):
            gif.seek(i)
            assert gif.info['duration'] == 1000 // FPS, (i, gif.info['duration'])
            duration += gif.info['duration']
            decoded = gif.convert('RGB')
            setup = camera.setup(i / FPS)
            mask = camera.protected(setup)
            assert np.array_equal(np.asarray(decoded)[mask], baseline[setup]), ('protected GIF pixels', i)
            if i in references:
                thumb = np.asarray(decoded.resize((320, 178), Image.Resampling.BOX), dtype=np.int16)
                assert np.abs(thumb - references[i]).mean() < 7, ('palette fidelity', i)
            if i == 52 * FPS:
                flat, twin = camera.setups[setup][:2]
                assert np.array_equal(np.asarray(decoded.crop(flat.box)), np.asarray(decoded.crop(twin.box))), (
                    'the untouched sand and pointer must match pixel for pixel in the A/B film')
            for sample, ctrl, p in by_frame[i]:
                controls.seek(ctrl)
                actual = averaged_view(decoded, p.view)[p.ys, p.xs]
                bare = averaged_view(controls.convert('RGB'), p.view)[p.ys, p.xs]
                # Multiple GIF pixels can represent one physical UI pixel in
                # the magnifier. Count each physical position exactly once.
                signed = ((actual - bare) * p.delta).sum(axis=1)
                power = (p.delta.astype(float) ** 2).sum(axis=1)
                visible = (signed >= .32 * power) & (np.abs(actual - bare).max(axis=1) > 3)
                n = int(visible.sum())
                assert n >= sample.visible_pixels, (sample.name, i / FPS, n)
                if sample.name == 'Erster nasser Fleck':
                    assert ((actual - bare).mean(axis=1) < -5).sum() >= 15, 'the first wet patch did not darken'
                proofs[sample.name] = (i / FPS, n)
                widths[sample.name] = int(np.ptp(p.xs[visible])) + 1
                heights[sample.name] = int(np.ptp(p.ys[visible])) + 1
            if still_dir and i in saves:
                decoded.save(still_dir / f'{saves[i]}-{i:04d}.png')
        assert duration == SECONDS * 1000
    wave = [widths[name] for name in ('Frische Wellenfront', 'Welle an der Leiste', 'Äußerer Wellenbogen')]
    assert wave[0] + 3 < wave[1] < wave[2] - 3, ('the decoded wave must spread across the actual pool', wave)
    ice = [heights[name] for name in ('Junger Eiszapfen', 'Ausgewachsener Eiszapfen', 'Abgetauter Eiszapfen')]
    assert ice[1] >= max(ice[0], ice[2]) + 3, ('visible icicle must lengthen and shrink', ice)
    print('Dekodiertes GIF · nachgewiesene native Effektpixel', proofs, flush=True)
    print('Breite desselben Wellenbogens in nativen Pixeln', wave, flush=True)
    print('Höhe desselben Eiszapfens in nativen Pixeln', ice, flush=True)
    print('Geschützte Pixel pro Kamera', {name: int(camera.protected(name).sum()) for name in bare_frames}, flush=True)


def render(destination, still_dir=None):
    with tempfile.TemporaryDirectory(prefix='skycoat-material-', dir=destination.parent) as temp:
        temp = Path(temp)
        reference = MaterialCapture()
        palette, checks, bare_frames, probes, sources = collect_controls(reference, SAMPLES, temp)
        control = temp / 'controls.gif'
        encode(checks, palette, control, -1)
        camera = MaterialCapture()
        gif = temp / 'material.gif'
        encode(footage(camera), palette, gif, 0)
        assert min(camera.outside.values()) > 6, camera.outside
        verify(gif, control, reference, bare_frames, probes, sources, still_dir)
        os.replace(gif, destination)
    print(destination, COUNT, 'Bilder', SECONDS, 's', destination.stat().st_size, 'Bytes', flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, default=ROOT / 'Skycoat-Materialspuren.gif')
    parser.add_argument('--source-stills', type=float, nargs='+')
    parser.add_argument('--keyframes', type=Path)
    args = parser.parse_args()
    if args.source_stills:
        if args.keyframes is None:
            parser.error('--source-stills requires --keyframes DIRECTORY')
        source_stills(args.source_stills, args.keyframes)
    else:
        render(args.out, args.keyframes)
