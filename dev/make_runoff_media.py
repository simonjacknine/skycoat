"""Draw the exterior transport materials for Skycoat's local tangent frame.

Increasing x follows the transport direction. The bottom of each image touches
the supporting contour. All measurements below are in drawing coordinates.
"""
from pathlib import Path
import math
import random

import numpy as np
from PIL import Image, ImageDraw


MEDIA = Path(__file__).resolve().parents[1] / "Skycoat" / "Media"
AA = 4
LONG = (128, 32)
SQUARE = (64, 64)


def grid(size):
    w, h = size
    y, x = np.mgrid[:h * AA, :w * AA]
    return (x + .5) / AA, (y + .5) / AA


def cubic(start, *segments):
    points = [start]
    for x1, y1, x2, y2, x3, y3 in segments:
        x0, y0 = points[-1]
        for t in np.linspace(0, 1, 25)[1:]:
            u = 1 - t
            points.append((u**3*x0 + 3*u*u*t*x1 + 3*u*t*t*x2 + t**3*x3,
                           u**3*y0 + 3*u*u*t*y1 + 3*u*t*t*y2 + t**3*y3))
    return points


def screen_points(points):
    return [(round(AA * x), round(AA * y)) for x, y in points]


def polygon(size, points):
    mask = Image.new("L", (size[0] * AA, size[1] * AA))
    ImageDraw.Draw(mask).polygon(screen_points(points), fill=255)
    return np.asarray(mask) / 255.


def stroke(size, points, width):
    mask = Image.new("L", (size[0] * AA, size[1] * AA))
    ImageDraw.Draw(mask).line(screen_points(points), fill=255,
                              width=max(1, round(AA * width)), joint="curve")
    return np.asarray(mask) / 255.


def ramp(value):
    t = np.clip(value, 0, 1)
    return t * t * (3 - 2 * t)


def interval(x, left, right, fade):
    return ramp((x - left) / fade) * ramp((right - x) / fade)


def band(distance, radius):
    return np.exp(-np.square(distance / radius))


def mix(base, pigment, weight):
    t = np.clip(np.asarray(weight), 0, 1)[..., None]
    return (1 - t) * np.asarray(base) + t * np.asarray(pigment)


def texture_noise(size, spacing, rng):
    w, h = size
    dx, dy = spacing
    field = rng.normal(size=(math.ceil(h / dy) + 1, math.ceil(w / dx) + 1))
    image = Image.fromarray(field.astype("float32"))
    return np.asarray(image.resize((w * AA, h * AA), Image.Resampling.BICUBIC))


def spans(mask):
    covered = mask > 0
    top = np.argmax(covered, axis=0) / AA
    foot = (len(mask) - np.argmax(covered[::-1], axis=0)) / AA
    return top, foot


def rgba(rgb, alpha):
    rgb = np.broadcast_to(np.asarray(rgb), (*alpha.shape, 3))
    return Image.fromarray(np.uint8(np.clip(np.dstack((rgb, 255 * alpha)), 0, 255) + .5))


def save(name, image, size):
    # Keep one empty texel at the border and carry nearby RGB into clear texels.
    # Straight-alpha bilinear sampling then keeps the colour of the finest needles.
    pixels = np.array(image.resize(size, Image.Resampling.LANCZOS))
    pixels[[0, -1], :, 3] = 0
    pixels[:, [0, -1], 3] = 0
    solid = pixels[:, :, 3] > 0
    rgb = pixels[:, :, :3]
    for _ in range(3):
        counts = np.zeros(solid.shape, dtype=np.uint8)
        total = np.zeros(rgb.shape, dtype=np.float32)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            shifted = np.roll(solid, (dy, dx), axis=(0, 1))
            counts += shifted
            total += np.roll(rgb, (dy, dx), axis=(0, 1)) * shifted[..., None]
        extend = ~solid & (counts > 0)
        rgb[extend] = (total[extend] / counts[extend, None]).round()
        solid |= extend
    Image.fromarray(pixels).save(MEDIA / f"{name}.tga")


# Windward ramps feed a rolled lip. Behind each lip the silhouette doubles back
# to expose the dark undercut. The third profile has a broken, twice-folded crown.
DRIFTS = (
    cubic((3, 29.8),
          (13, 27.1, 23, 28.7, 35, 24.7), (45, 21.3, 51, 22.1, 63, 14.8),
          (75, 7.4, 84, 3.9, 94.2, 3.7), (106, 3.1, 118.4, 5, 121.2, 11.6),
          (122, 13.4, 122.8, 15, 121.8, 16.3), (118.6, 12.5, 111.5, 11.6, 107, 13.1),
          (101.3, 15.1, 97.9, 19.7, 101.9, 23.3), (106, 27.7, 114, 28.4, 119.5, 29.7),
          (102, 30.3, 87.6, 29.4, 73, 30.2), (46, 31.3, 26, 29.2, 3, 29.8)),
    cubic((2.3, 29.8),
          (9.5, 28.7, 16.4, 24, 23.7, 20.7), (36.2, 14.8, 42, 16.8, 52.3, 17.7),
          (62.3, 18.5, 70, 10.1, 82.4, 8.6), (97.8, 6.6, 102, 11.6, 112.6, 12.2),
          (119.4, 12.4, 123.6, 14.1, 125, 17.3), (123.1, 16.5, 121.3, 16.3, 118, 16.8),
          (111.1, 17.7, 106.3, 16.3, 100.9, 16.1), (96.2, 16.1, 93.5, 18.8, 96.6, 21.1),
          (98.9, 23.2, 104.1, 22.6, 105.6, 24.2), (108.9, 27.4, 113, 28.8, 120.7, 29.8),
          (99, 30.6, 89.2, 29.2, 69.8, 29.8), (51, 31.3, 24.1, 29.3, 2.3, 29.8)),
    cubic((2.3, 29.4),
          (14.2, 28.2, 26.4, 22.1, 37.6, 18.9), (50.2, 15.4, 55.8, 7.8, 66.3, 5.4),
          (75.3, 3, 85.7, 4.7, 90.2, 8.7), (91.6, 10.1, 94.6, 12, 96.2, 13.6),
          (94.1, 13.4, 92.1, 12.8, 89.7, 13), (87.8, 13.2, 86.9, 14.5, 87.9, 15.3),
          (94.6, 17.3, 105.3, 14.7, 110.9, 15.8), (116.7, 16.7, 118, 20, 118.7, 23.5),
          (115.7, 21, 112.6, 20, 109.9, 20.5), (102.2, 22.3, 109.1, 27.3, 125.1, 29.6),
          (108, 30.4, 80.4, 29.9, 64, 30.4), (43, 30.8, 20.3, 29.2, 2.3, 29.4)),
)


def draw_drift(index, outline):
    x, y = grid(LONG)
    rng = np.random.default_rng(985 + 63 * index)
    mask = polygon(LONG, outline)
    top, foot = spans(mask)
    thickness = np.maximum(1, foot - top)
    depth = np.clip((y - top) / thickness, 0, 1)
    grain = texture_noise(LONG, (.85, .67), rng)
    packed = texture_noise(LONG, (5, 2.5), rng)
    cap_depth = ([.7, 1.8, 2.9, 6.1, 6.9, 5.1, 1.9],
                 [.7, 3.4, 3.1, 3.8, 5.2, 4.1, 1],
                 [.9, 2.1, 5.7, 6.7, 3.3, 4.2, 1])[index - 1]
    underside = top + np.interp(x, (2, 30, 52, 74, 91, 109, 124), cap_depth)
    underside += .36 * np.sin(.23*x + index) + .18 * packed
    face = mix((75, 110, 132), (171, 201, 212), .25 + .6*(1-depth) + .08*packed)
    face = mix(face, (46, 77, 99), .67*band(y-underside-1.55, 1.9)*interval(x, 35, 123, 13))
    face = mix(face, (53, 78, 91), .52*band(y-foot+.7, 1.65))
    cap = mix((177, 204, 218), (239, 246, 245),
              .61 + .22*np.sin(x*.038+index) + .14*packed - .08*depth)
    rgb = mix(face, cap, ramp((underside+.4-y)/1.15))
    lip = band(y-underside+.95, 1.12) * interval(x, 27, 122, 12)
    skyline = band(y-top-.62, 1.15) * (.5 + .4*np.sin(.048*x+index)**2)
    rgb = mix(rgb, (249, 251, 245), .82*np.maximum(lip, skyline))
    # Wind sorts the face into strata. Their narrow ends disappear in the toe.
    for fraction, start, end in ((.35, 12, 89), (.71, 37, 112)):
        seam = underside + (foot-underside)*fraction + .65*np.sin(x*.118+index)
        weight = interval(x, start, end, 16)
        rgb = mix(rgb, (83, 123, 146), .48*band(y-seam-.5, .82)*weight)
        rgb = mix(rgb, (205, 223, 229), .6*band(y-seam+.36, .64)*weight)
    rgb += (2.8*grain + 1.9*packed)[..., None]
    return rgba(rgb, mask)


# Planar pieces have a dislodged crust, a shaded bed, and a scuffed upwind trail.
# Each contour is listed from the tip of its trailing edge over its upper face.
SLIPS = (
    (((11,27),(18,24),(21,21),(27,20),(29,22),(25,25),(22,26),(18,26)),
     ((32,27),(38,23),(42,23),(47,18),(56,17),(61,14),(65,14),(72,9),
      (84,8),(89,5),(100,6),(104,10),(111,12),(112,18),(120,21),(119,24),
      (112,25),(108,28),(91,29),(76,27),(65,28),(60,27),(48,29))),
    (((10,27),(16,25),(21,24),(25,20),(31,20),(35,17),(45,18),(49,20),
      (55,20),(57,24),(64,25),(61,28),(51,29),(44,27),(29,28)),
     ((49,27),(59,23),(66,19),(70,12),(77,11),(82,5),(87,6),(91,5),
      (96,9),(104,10),(109,14),(113,14),(117,19),(123,21),(120,25),
      (113,25),(106,29),(96,28),(84,29),(75,26),(65,28))),
)


def draw_slip(index, pieces):
    x, y = grid(LONG)
    rng = np.random.default_rng(1950 + index)
    grain = texture_noise(LONG, (1.3, .9), rng)
    scuff = .58 * band(y-27.9-.6*np.sin(x*.16), 1.55) * interval(x, 3, 94, 13)
    scuff *= np.clip(.68 + .18*grain, 0, 1)
    image = rgba((158, 188, 201), scuff)
    for k, points in enumerate(pieces):
        shape = polygon(LONG, points)
        top, foot = spans(shape)
        depth = np.clip((y-top)/np.maximum(1, foot-top), 0, 1)
        cut = top + np.maximum(1., (foot-top)*(.38+.095*np.cos(x*.17+index)))
        rgb = mix((90,124,145), (180,207,216), .77-.55*depth+.10*grain)
        rgb = mix(rgb, (218,232,233), .88*ramp((cut+.7-y)/1.4))
        rgb = mix(rgb, (247,250,244), .88*band(y-top-.65, 1.4))
        rgb = mix(rgb, (53,87,104), .60*band(y-cut-1, 1.03))
        if k == 1:
            fissure = ([(90,6),(87.2,10.5),(87.5,13),(83.1,17.4),(82,20.5)]
                       if index == 1 else [(97,9),(93.8,13.2),(94.6,16.3),(90.3,20.2)])
            rgb = mix(rgb, (82,117,138), .77*stroke(LONG, fissure, 1.65))
            bevel = [(u+1, v+.5) for u, v in fissure]
            rgb = mix(rgb, (226,240,240), .86*stroke(LONG, bevel, .8))
        image.alpha_composite(rgba(rgb + 3.5*grain[...,None], shape))
    # Loose rind and grains follow the broken face, with long gaps in the wake.
    draw = ImageDraw.Draw(image)
    crumbs = ((7,26,1.8),(15,22,1.1),(28,27,1.6),(32,22,.95),(33,25.9,2.1),
              (40,19.8,1.8),(54,25.8,1.55),(99,28.8,1.7),(120,26.8,1.5))
    if index == 2:
        crumbs = ((4.8,27,1.4),(13.8,23,.9),(24,27.8,1.6),(33,25.5,1.5),
                  (45,25.6,2.),(60.2,21.5,1.3),(66,17.7,1.5),(117.6,27.2,1.65))
    for u, v, radius in crumbs:
        chip = [(u-radius,v+.4*radius), (u-.5*radius,v-.6*radius),
                (u+.4*radius,v-.8*radius), (u+radius,v+.16*radius),(u+.24*radius,v+.55*radius)]
        draw.polygon(screen_points(chip), fill=(200,219,225,222))
    return image


def draw_rill():
    size = (128, 16)
    x, y = grid(size)
    u = np.clip((x-2.4)/122, 0, 1)
    belly = band(x-98, 16)
    thick = np.sin(np.pi*u)**.58 * (2.8 + .35*np.sin(x*.13) + 2.6*belly)
    foot = 13.9 + .55*np.sin(.075*x) - .8*band(x-77, 15)
    top = foot - thick * 1.75
    across = (y-top)/np.maximum(1, foot-top)
    cover = ramp((y-top)*3) * ramp((foot-y)*3) * interval(x, 2.4, 124.4, 2)
    rgb = mix((33,56,70), (100,155,174), .28 + .54*band(across-.22,.19))
    core = band(across-.51, .16) * interval(x, 12, 122, 16)
    rgb = mix(rgb, (29,50,62), .73*core)
    rim = band(across-.78, .135)
    rgb = mix(rgb, (149,202,214), rim * (.55 + .40*belly))
    spec = .96 * interval(x, 52, 106, 11) + .74*interval(x, 12, 42, 7)
    rgb = mix(rgb, (235,247,247), spec*band(across-.18,.19))
    rgb = mix(rgb, (245,250,241), .94*band(x-108.3, 3.8)*band(across-.31,.23))
    return rgba(rgb, cover * (.76 + .20*np.maximum(spec*band(across-.18,.28), rim)))


POOLS = (
    cubic((2.7, 26.9),
          (12, 25.7, 16.7, 16.1, 27, 14.8), (35.7, 13.3, 40, 20.4, 50.7, 20.4),
          (64, 20.3, 75.6, 15.5, 85.4, 10.5), (94.7, 5.7, 102.3, 5.2, 107, 7.4),
          (111.8, 9.5, 109.2, 12.6, 114.2, 13.6), (118.1, 14.5, 123.2, 11.3, 124.3, 13.2),
          (125.1, 16.4, 115.1, 21.3, 109.1, 23.3), (95.3, 28.2, 82.4, 25.9, 70.7, 28.6),
          (57.7, 31.1, 46, 30.3, 36.3, 28.9), (23, 26.6, 12, 31.4, 2.7, 26.9)),
    cubic((3.1, 18.2),
          (3.3, 14, 11, 12.3, 17.7, 9), (27, 4.4, 34.1, 6.2, 38.8, 7.9),
          (45.3, 10.1, 50.2, 9.5, 55.6, 12.6), (61.3, 16, 63.1, 19.6, 73.7, 20.1),
          (88.3, 20.6, 95, 16.8, 102, 14.5), (111.7, 11.5, 121.4, 11.9, 125.2, 10.2),
          (121.3, 14.7, 114.4, 15.6, 110.2, 18.4), (104.7, 22.5, 98.8, 24.4, 89.1, 24.7),
          (76.8, 24.7, 69.8, 29.8, 54.6, 29.8), (42.9, 29.8, 36.3, 26.8, 28.6, 25.6),
          (18.6, 24, 8.3, 27, 7.6, 23.7), (9.3, 22, 16.5, 20.5, 14.6, 18.4),
          (13, 16.7, 6.1, 18.6, 3.1, 18.2)),
)

CRACKS = (
    (((88,7),(84,11.3),(85.5,14.7),(76,18.3),(74.3,21.5),(62,25.4),(57.1,30.2)),
     ((85.5,14.7),(94.2,17.4),(98.2,22.2),(103,25.7)),
     ((76,18.3),(68,17.6),(66.1,15.6)),
     ((28.6,15),(31.1,19.3),(37.1,21.1),(35.2,24.5),(41,29.8)),
     ((35.2,24.5),(26.2,26.3),(23.4,28.2))),
    (((16,8.4),(22.5,12.4),(24.8,16.1),(33.8,17.2),(40.1,21.7),(45.3,22.2),(51.8,29.5)),
     ((33.8,17.2),(39,12.6),(39.7,9.5),(44.6,6.5)),
     ((40.1,21.7),(36.3,24.5),(34.6,28)),
     ((93.2,16.9),(92,20.1),(84,21.8),(82,25.2)),
     ((92,20.1),(96.8,21.4),(99.3,24.7))),
)


def draw_pool(index, outline):
    x, y = grid(LONG)
    shape = polygon(LONG, outline)
    top, foot = spans(shape)
    thickness = np.maximum(1, foot-top)
    depth = np.clip((y-top)/thickness, 0, 1)
    rim = np.maximum(band(depth-.11, .13), band(depth-.85, .14))
    # Both phases use this exact alpha, including the thin curved extremities.
    alpha = shape * (.74 + .20*rim + .05*band(depth-.34, .2))
    rgb = mix((36,62,74), (83,137,156), .33 + .36*np.cos(depth*3.3+.46))
    rgb = mix(rgb, (24,47,63), .82*band(depth-.48, .15))
    rgb = mix(rgb, (87,146,161), .60*rim)
    if index == 1:
        reflection = interval(x, 16, 40, 6)*.83 + interval(x, 74, 109, 8)
        front = interval(x, 36, 91, 14)
    else:
        reflection = interval(x, 11, 43, 8) + interval(x, 81, 117, 12)*.77
        front = interval(x, 19, 70, 13)
    sky = band(y-top-2.1-.53*np.sin(.139*x+index), 1.85)
    rgb = mix(rgb, (227,244,245), reflection*sky)
    bright = band(y-foot+2.2+.65*np.sin(.112*x+index), 1.55)
    rgb = mix(rgb, (153,207,216), front*bright)
    glint_x = 98.5 if index == 1 else 28.8
    spark = band(x-glint_x, 3.85) * band(y-top-2.45, 2.15)
    water = rgba(mix(rgb, (253,251,238), spark), alpha)

    rng = np.random.default_rng(468 + index)
    fine = texture_noise(LONG, (1.4, .9), rng)
    haze = texture_noise(LONG, (10, 4), rng)
    # The sheltered end clouds first. Facets break the long water reflections
    # into planes. Short fissures and a frosted fringe sit inside the meniscus.
    shelter = ramp((x-25)/79) if index == 1 else ramp((103-x)/78)
    edge = np.maximum(band(y-top-.8, 3.4), band(y-foot+.9, 3.1))
    ice = mix((70,111,138), (152,191,207), .28 + .46*(1-depth) + .13*haze)
    facets = (((66,18),(88,7),(85.5,14.7),(76,18.3),(74.3,21.5)),
              ((85.5,14.7),(107,6),(111,12),(98.2,22.2),(94.2,17.4)),
              ((38,21),(54,21),(62,25.4),(57.1,30.2),(41,29.8))) if index == 1 else (
              ((10,11),(19,7),(39,7),(39,12.6),(33.8,17.2),(24.8,16.1)),
              ((34,17),(40,12),(57,13),(61,18),(45.3,22.2),(40.1,21.7)),
              ((51.8,29.5),(61,19),(75,20),(82,25),(61,29.5)))
    for k, points in enumerate(facets):
        tint = (196,218,226) if k != 1 else (72,112,147)
        ice = mix(ice, tint, (.51 + .06*k)*polygon(LONG, points))
    frost = np.clip(edge*(.34+.42*shelter) + .105*fine + .09*haze, 0, 1)
    ice = mix(ice, (200,223,227), frost)
    for k, crack in enumerate(CRACKS[index-1]):
        if k == 0:
            # A broad fracture and the opposing silver face survive minification.
            # Their offset is perpendicular to the actual strike of each plate.
            dx, dy = (-1.35, -1.85) if index == 1 else (1.3, -1.95)
            aperture = stroke(LONG, crack, 4.1)
            bevel = stroke(LONG, [(u+dx, v+dy) for u, v in crack], 1.65)
            ice = mix(ice, (36,66,89), .94*aperture)
            ice = mix(ice, (239,248,241), bevel)
        else:
            aperture = stroke(LONG, crack, 1.55)
            bevel = stroke(LONG, [(u+.85, v-.65) for u, v in crack], .95)
            ice = mix(ice, (46,80,107), .84*aperture)
            ice = mix(ice, (236,247,243), .96*bevel)
    for u in rng.uniform(14, 112, 22):
        cy = top[math.floor(u*AA)]
        s = 1 if index == 1 else -1
        reach = rng.uniform(1.5, 4.8)
        needles = [(u-1.2*s,cy-.3),(u+s,cy+reach*.67),(u+3.4*s,cy+reach)]
        ice = mix(ice, (230,241,239), (.36+.41*shelter)*stroke(LONG, needles, .88))
    ice = mix(ice, (222,237,237), .7*band(y-foot+1.15, 1.1)*(.35+.65*shelter))
    ice += (2.8*fine)[..., None]
    return water, rgba(ice, alpha)


def freeze_stages(water, ice, index):
    water_rgb = np.asarray(water)[:, :, :3]
    ice_rgb = np.asarray(ice)[:, :, :3]
    alpha = water.getchannel("A")
    if ice.getchannel("A").tobytes() != alpha.tobytes():
        raise ValueError(f"Pool {index} changes footprint between water and ice")
    covered = np.asarray(alpha) > 0
    _, foot = spans(covered)
    x, y = grid(LONG)
    # Ice arrives from the upwind end and travels further along the contact line.
    # Staggered triangular teeth give the growing plates a persistent branched tip.
    phase = y + .09*x + 2.4*index
    teeth = 1 - 2*np.abs((phase/12.3) % 1 - .5)
    serration = 1 - 2*np.abs(((y-.06*x+index)/5.3) % 1 - .5)
    travel = x + .78*(foot-y) - 8.2*teeth - 2.6*serration
    for front in np.quantile(travel[covered], (.25, .50, .75)):
        distance = front - travel
        rgb = mix(water_rgb, ice_rgb, ramp((distance+.52)/1.04))
        # A wet fillet immediately ahead of the ice makes its bright face legible.
        wet_rim = band(distance+2.1, 1.35) * interval(distance, -6.5, .15, .95)
        rgb = mix(rgb, (33,69,87), .70*wet_rim)
        lip = band(distance-1.2, 1.95) * interval(distance, -.8, 6.6, .8)
        rgb = mix(rgb, (235,248,241), lip*(.84+.16*teeth))
        stage = Image.fromarray(np.uint8(np.clip(rgb, 0, 255) + .5))
        stage.putalpha(alpha)
        yield stage


def needle(draw, start, end, width, shade):
    a, b = np.array(start), np.array(end)
    dx, dy = b-a
    length = max(.01, math.hypot(dx, dy))
    normal = np.array([-dy, dx]) * width/(2*length)
    shoulder = a + .68*(b-a)
    left = (a-.63*normal, a+.18*(b-a)-normal, shoulder-.62*normal, b)
    right = (b, shoulder+.58*normal, a+.19*(b-a)+normal, a+.60*normal)
    shadow = np.array([.56, .64])
    draw.polygon(screen_points([p+shadow for p in (*left, *right[1:])]),
                 fill=(67,111,139,220))
    draw.polygon(screen_points((*left, *right[1:])), fill=shade)
    draw.polygon(screen_points((*left, a+.13*(b-a))),
                 fill=(222,238,238,shade[3]))
    if length > 14:
        draw.polygon(screen_points((shoulder-.47*normal, b, shoulder+.15*normal)),
                     fill=(246,250,242,shade[3]))


def fern(draw, start, end, width, count, rng, back=False):
    a, b = np.array(start), np.array(end)
    length = np.linalg.norm(b-a)
    direction = (b-a) / length
    angle = math.atan2(direction[1], direction[0])
    shade = (126,165,184,220) if back else (159,197,208,250)
    for i, t in enumerate(np.linspace(.25, .79, count)):
        for sign in (-1, 1):
            root = a + direction * length * (t + (.035 if sign > 0 else 0))
            arm_angle = angle + sign*rng.uniform(.77, 1.04)
            unit = np.array((math.cos(arm_angle), math.sin(arm_angle)))
            arm = length * (.33-.25*t) * rng.uniform(.72, 1.18)
            tip = root + arm*unit
            if arm > 7:
                twig = root + .53*arm*unit
                needle(draw, twig, twig + .38*arm*direction, width*.29, shade)
                if i < 2:
                    twig = root + .76*arm*unit
                    needle(draw, twig, twig + .25*arm*direction, width*.23, shade)
            needle(draw, root, tip, width*(.55-.21*t), shade)
    needle(draw, a, b, width, shade)


def draw_hoar(index):
    image = Image.new("RGBA", (SQUARE[0]*AA, SQUARE[1]*AA))
    draw = ImageDraw.Draw(image)
    rng = random.Random(19021 + index)
    if index == 1:
        stems = (((23,59),(12,26),3.7,3), ((23,59),(54,33),3.8,3),
                 ((21,59),(5.4,47),2.6,2), ((22,59),(38,4.5),5.4,4))
    else:
        stems = (((16,59),(9,34),3.6,2), ((18,59),(25,7),4.3,3),
                 ((19,59),(50,47),3.4,2), ((16,59),(58,17),5.1,4))
    u = stems[-1][0][0]
    root = [(u-10,60),(u-5,57.9),(u-4,56.9),(u-.7,57),(u+2.7,55.8),
            (u+4.4,57.1),(u+7.8,57.2),(u+11,59.7),(u+4,61),(u-5.3,60.9)]
    draw.polygon(screen_points(root), fill=(141,179,194,225))
    for k, (start, end, width, count) in enumerate(stems):
        fern(draw, start, end, width, count, rng, back=k < 2)
    for _ in range(12):
        cx, cy = u+rng.uniform(-7.3, 7.5), rng.uniform(57.7, 60.2)
        r = rng.uniform(.45, 1.2)
        draw.polygon(screen_points(((cx-r,cy+.2),(cx,cy-r),(cx+r*.85,cy),(cx,cy+r*.48))),
                     fill=(225,237,232,rng.randrange(155,242)))
    return image


def main():
    MEDIA.mkdir(exist_ok=True)
    for index, outline in enumerate(DRIFTS, 1):
        save(f"FlowDrift{index}", draw_drift(index, outline), LONG)
    for index, pieces in enumerate(SLIPS, 1):
        save(f"FlowSlip{index}", draw_slip(index, pieces), (64, 32))
    save("FlowRill", draw_rill(), (128, 16))
    for index, outline in enumerate(POOLS, 1):
        water, ice = draw_pool(index, outline)
        save(f"FlowPuddle{index}", water, LONG)
        save(f"FlowLens{index}", ice, LONG)
        for step, stage in enumerate(freeze_stages(water, ice, index), 1):
            save(f"FlowFreeze{index}{step}", stage, LONG)
        save(f"FlowHoar{index}", draw_hoar(index), SQUARE)


if __name__ == "__main__":
    main()
