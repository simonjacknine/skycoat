"""Draw humidity on metal, wind-packed sand, and grains striking a frame.

Run with python dev/make_ambient_media.py. Film and drifts lie along x. The
strike travels from its faint left wake to the dense leading grains at right.
"""
import math

import numpy as np
from PIL import ImageDraw

if __package__:
    from . import make_runoff_media as art
else:
    import make_runoff_media as art


LONG = (128, 32)
STRIKE = (64, 32)


def condensate(index):
    x, y = art.grid(LONG)
    rng = np.random.default_rng(81462 + index)
    speck = art.texture_noise(LONG, (1.3, 1.0), rng)
    mottling = art.texture_noise(LONG, (6.2, 4.7), rng)
    film = np.zeros(x.shape)
    if index == 1:
        coves = ((20,20,16,8), (41,15,20,11), (63,20,16,10),
                 (85,18,23,9), (105,20,16,7))
        holes = ((26,12,5,4), (54,20,5,6), (74,13,7,5.5), (102,22,6,5))
        beads = ((16,23,2,2.1),(33,13,1.6,2.1),(37,21,3.3,3.5),(57,11.8,1.8,2),
                 (69,23,1.7,2.2),(87,16.4,3.1,3.2),(98,21,1.5,1.8),(114,17,1.8,2.2))
    else:
        coves = ((16,21,13,7), (36,18,21,9), (54,13,15,9),
                 (75,20,23,11), (94,18,15,8), (109,13,14,7))
        holes = ((19,18,4,4.7), (43,22,7,6), (64,13,5.5,4.3), (92,16,5.5,6))
        beads = ((14,17,1.6,1.9),(26,21,3.2,3.6),(50,13,2.2,2.4),(57,17,1.4,1.7),
                 (72,19,3.4,3.4),(81,23.5,1.7,2),(96,15,1.9,1.9),(111,12,1.5,1.8))
    for cx, cy, rx, ry in coves:
        oval = np.exp(-((x-cx)/rx)**2 - ((y-cy-.55*mottling)/ry)**2)
        film = 1 - (1-film)*(1-.89*oval)
    for cx, cy, rx, ry in holes:
        gap = np.exp(-((x-cx-.18*(y-cy))/rx)**2 - ((y-cy)/ry)**2)
        film *= 1-.96*gap
    mist = film * np.clip(.68+.19*mottling+.10*speck, .24, 1)
    mist *= art.interval(x, 2, 126, 8)*art.interval(y, 1, 31.7, 3.4)
    lighting = np.clip(.54+.16*mottling+.08*speck+.18*film, 0, 1)
    rgb = art.mix((133,159,165), (214,226,222), lighting)
    image = art.rgba(rgb, mist)
    # Most nuclei are subpixel. A few have coalesced enough to show refraction,
    # with a dark core, a narrow lower meniscus and one reflected point of light.
    drops = list(beads)
    for _ in range(38):
        cx, cy = rng.uniform(5, 122), rng.uniform(7, 27.5)
        if film[round(cy*art.AA), round(cx*art.AA)] < .28:
            continue
        radius = rng.uniform(.47, 1.45)
        drops.append((cx, cy, radius, radius*rng.uniform(.85,1.25)))
    for cx, cy, rx, ry in drops:
        # A local window keeps the small refracting inclusions cheap to redraw.
        l, r = max(0, math.floor((cx-1.42*rx)*art.AA)), min(x.shape[1], math.ceil((cx+1.42*rx)*art.AA))
        t, b = max(0, math.floor((cy-1.42*ry)*art.AA)), min(x.shape[0], math.ceil((cy+1.42*ry)*art.AA))
        dx, dy = (x[t:b,l:r]-cx)/rx, (y[t:b,l:r]-cy)/ry
        radius = np.hypot(dx+.028*dy*dy, dy)
        lower = art.band(radius-.81,.18)*art.ramp((dy+.24)/.78)
        glint = np.exp(-((dx+.36)/.39)**2-((dy+.45)/.30)**2)
        glass = art.mix((37,67,80), (154,187,190), .18+.78*lower)
        glass = art.mix(glass, (237,245,238), glint)
        cover = art.ramp((1.12-radius)/.24)*(.69+.19*lower+.22*glint)
        image.alpha_composite(art.rgba(glass, cover), (l,t))
    return image


# Wind has a long fetch on the left. The loose right-hand lee face settles
# at a steep angle, with a low toe and occasional grains beyond the crest.
DUNES = (
    art.cubic((2.3,29.8),
              (13,28.8, 24.4,27.7, 35,24.5), (46.6,21.5, 54,20.4, 66,14.8),
              (76.4,10.3, 84.9,6.5, 93.3,4.9), (96.5,4.3, 98.2,7.3, 100.6,10.4),
              (105.4,16.6, 108.7,21.6, 113.1,24.6), (116.9,27.2, 121,28.8, 125.3,29.8),
              (109.3,30.5, 85.4,29.7, 65.7,30.2), (42.3,30.7, 16.4,30.1, 2.3,29.8)),
    art.cubic((2.6,29.7),
              (12.8,28.5, 22.1,22.4, 33.4,19.5), (41.3,17.4, 47.8,19.1, 54.2,17.4),
              (63.8,14.7, 77.3,7.1, 84.8,6.1), (88.1,5.8, 90.9,10.9, 94.7,14),
              (98.8,17.4, 102.2,17.7, 106.3,18.2), (109.9,18.8, 112.9,23.6, 115.3,25.2),
              (119.4,27.8, 123.6,28.9, 125.1,29.6), (103.4,30.9, 85.1,29.8, 60.2,30.3),
              (40.4,30.6, 17.1,29.6, 2.6,29.7)),
)


def sand_drift(index):
    x, y = art.grid(LONG)
    rng = np.random.default_rng(8963 + index)
    body = art.polygon(LONG, DUNES[index-1])
    top, foot = art.spans(body)
    height = np.maximum(1, foot-top)
    depth = np.clip((y-top)/height, 0, 1)
    grit = art.texture_noise(LONG, (.85,.65), rng)
    pack = art.texture_noise(LONG, (5.8,2.4), rng)
    windward = art.mix((140,99,56), (228,184,111), .79-.34*depth+.10*pack+.035*grit)
    lee = art.mix((112,77,46), (195,145,86), .61-.32*depth+.07*pack+.04*grit)
    peak_x, peak_y = (94.5,4.7) if index==1 else (86.1,6.1)
    ridge = peak_x-.82*(y-peak_y)+1.2*np.sin((y-peak_y)*.17)
    plane = art.ramp((x-ridge+.8)/2.2)
    sand = art.mix(windward, lee, plane)
    # Curved transverse ripples form on the windward slope. Avalanching
    # grains erase them on its lee side, leaving short downslope streaks.
    phase = x*.096+.011*y+.0029*(y-17.4)**2+.24*np.sin(.052*x+index)
    wave = .5+.5*np.cos(2*np.pi*phase)
    ripple = (1-plane)*art.interval(x, 13, peak_x+1, 14)*art.ramp((foot-y)/4)
    sand = art.mix(sand, (138,96,55), .56*wave**4*ripple)
    bright = (.5+.5*np.cos(2*np.pi*(phase-.19)))**4.3
    sand = art.mix(sand, (240,201,125), .66*bright*ripple)
    shelf = foot-(3+.9*np.sin(x*.076+index))-.033*(peak_x-x)
    sand = art.mix(sand, (119,84,48), .59*art.band(y-shelf,.71)*art.interval(x, 23,117,14))
    sand = art.mix(sand, (237,193,111), .60*art.band(x-ridge+.8,1.55)*(1-.4*depth))
    sand = art.mix(sand, (243,204,134), .67*art.band(y-top-.69,1.02))
    sand = art.mix(sand, (84,64,43), .55*art.band(y-foot+.48,1.05))
    chute = (.5+.5*np.cos(x*.94-y*.54+.13*pack))**5
    sand = art.mix(sand, (208,161,96), .29*chute*plane)
    sand += (5.4*grit+2.7*pack)[...,None]
    image = art.rgba(sand, body)
    draw = ImageDraw.Draw(image)
    # Sparse grains roughen the ridge in silhouette. Small clusters around
    # the toe show the last fall, becoming one sandy edge when minified.
    for _ in range(108):
        cx = rng.uniform(4.4, 124.3)
        ix = math.floor(cx*art.AA)
        cy = top[ix] if rng.random()<.54 else foot[ix]-.55
        cy += rng.uniform(-.73,.65)
        grain = rng.uniform(.21,.89)
        if cy<3 or cy>30.3:
            continue
        chip = ((cx-grain,cy+.16*grain), (cx-.20*grain,cy-grain*.68),
                (cx+.87*grain,cy-.12*grain), (cx+.46*grain,cy+grain*.59))
        shade = rng.uniform(.80,1.02)
        draw.polygon(art.screen_points(chip), fill=(int(222*shade),int(177*shade),int(107*shade),rng.integers(147,247).item()))
    return image


def sand_strike(index):
    x, y = art.grid(STRIKE)
    rng = np.random.default_rng(55189 + index)
    grit = art.texture_noise(STRIKE, (2.1,1.45), rng)
    if index == 1:
        wake = 24.9 - .18*x + .45*np.sin(x*.16)
        slashes = ((5,24.2, 37,19.2,1.3), (19,17.5, 49.9,15.1,1.75),
                   (24,27.1, 46,20.4,1.52), (35.4,9.3, 47.8,11.4,1.12))
        fragments = ((23,21,2.8), (34.7,14.4,3.9), (43.8,22.4,3.1),
                     (48.2,10.5,2.5), (55.4,6.6,2.1), (57.5,23,2.9))
        head = ((43.4,17.4),(48,14),(50.5,10.4),(54.6,10.2),(57.0,12.2),
                (59.6,12.8),(61.4,15.1),(58.9,17.6),(55.1,18),(51.4,20.6),(47.2,19.6))
        lit = ((47.6,15),(50.5,10.4),(54.6,10.2),(57.0,12.2),(55.2,14.7),(51.4,14.3))
    else:
        wake = 8.6 + .158*x - .61*np.sin(x*.128)
        slashes = ((3.4,7.1, 32.5,12.8,1.25), (16.5,15, 47,17.1,1.62),
                   (25.5,5.4, 45.1,12.4,1.33), (33,22.2, 49.5,19.1,1.23))
        fragments = ((25.6,10.8,3.0), (33.4,18.3,3.5), (42.1,12.3,3.8),
                     (49.1,22.9,3.0), (55.1,8.0,2.35), (58,25.1,2.0))
        head = ((44.3,16.9),(49.2,13.7),(52.5,13.8),(55.8,11.4),(59.3,13.8),
                (61.4,17.1),(58.4,20.3),(53.3,20.1),(50.6,21.8),(47.1,20.1))
        lit = ((48.9,15.1),(52.5,13.8),(55.8,11.4),(59.3,13.8),(56.4,16.6),(52.1,16.5))
    # Coarse grains carry momentum. The suspended fine fraction trails off
    # to the left without making an opaque streak behind the head.
    run = art.ramp((x-2)/52)
    mist = art.band(y-wake, 1.6+3.1*run)*art.interval(x, 1.6,60.9,8)
    mist *= (.14+.36*run)*np.clip(.82+.21*grit,.37,1.13)
    image = art.rgba(art.mix((150,104,57),(207,153,86),run), mist)
    for x0,y0,x1,y1,radius in slashes:
        length = x1-x0
        t = np.clip((x-x0)/length,0,1)
        cy = y0+(y1-y0)*t
        width = radius*(.15+.85*t)
        cover = art.band(y-cy,width)*art.interval(x,x0,x1+1.5,2)*(.16+.48*t)
        pigment = art.mix((164,110,57), (221,175,102), t)
        image.alpha_composite(art.rgba(pigment, cover))
    draw = ImageDraw.Draw(image)
    for cx,cy,r in fragments:
        corners = ((cx-1.5*r,cy+.12*r),(cx-.20*r,cy-.77*r),(cx+.70*r,cy-.47*r),
                   (cx+.93*r,cy+.21*r),(cx+.14*r,cy+.56*r))
        draw.polygon(art.screen_points(corners), fill=(207,151,82,233))
        draw.polygon(art.screen_points(corners[:3]), fill=(240,193,113,242))
    center_y = 15 if index == 1 else 17
    head = [(u, center_y+1.53*(v-center_y)) for u,v in head]
    lit = [(u, center_y+1.53*(v-center_y)) for u,v in lit]
    draw.polygon(art.screen_points(head), fill=(197,144,76,250))
    draw.polygon(art.screen_points(lit), fill=(246,201,119,252))
    draw.line(art.screen_points(head[3:7]), fill=(235,179,98,246), width=art.AA)
    return image


def main():
    art.MEDIA.mkdir(exist_ok=True)
    for index in (1,2):
        art.save(f"Condensate{index}", condensate(index), LONG)
        art.save(f"SandDrift{index}", sand_drift(index), LONG)
        art.save(f"SandStrike{index}", sand_strike(index), STRIKE)


if __name__ == "__main__":
    main()
