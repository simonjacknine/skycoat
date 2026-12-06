"""Draw and check the local sand transport textures for Skycoat.

Run python dev/make_sand_media.py to regenerate. Run with --check to verify
the shipped TGAs and print their 8 by 8 alpha footprints for the brush.
"""
import argparse
import math

import numpy as np
from PIL import Image, ImageDraw

if __package__:
    from . import make_runoff_media as art
    from .make_heat_media import ribbon_coordinates
else:
    import make_runoff_media as art
    from make_heat_media import ribbon_coordinates


# Native size followed by a representative game-UI draw size.
SIZES = {
    "SandRibbon": ((128, 32), (48, 10)),
    "SandCurl": ((64, 64), (17, 15)),
    "SandGrains": ((32, 16), (12, 6)),
    "SandCrest": ((128, 32), (34, 12)),
    "SandCrestCut": ((128, 32), (34, 12)),
}


# Each strand has its own reach, width and relative load. The turbulent nose
# collects the leading fractions of several streams without closing a loop.
RIBBONS = (
    (
        (art.cubic((2, 22), (18, 22, 32, 24.9, 47, 21.3),
                   (65, 17.4, 67, 11.1, 84, 11.7), (101, 12, 111.4, 16.8, 125, 11.5)), 2.9, 1),
        (art.cubic((11, 15.7), (25, 14.8, 39, 18.1, 53.1, 15),
                   (68, 11.9, 74, 5.2, 91, 6.3), (105, 7.1, 110, 10.1, 118, 10.7)), 1.8, .78),
        (art.cubic((24, 28.1), (40, 27.4, 49.2, 28.1, 62, 24.7),
                   (79.5, 19.5, 83, 18.5, 100, 20), (111, 21.3, 119, 19.4, 124, 17.3)), 1.6, .72),
    ),
    (
        (art.cubic((1.5, 12.1), (23, 12.2, 35, 18.2, 50.3, 18.8),
                   (67.7, 19.2, 79, 10.1, 95, 10.2), (112.6, 10.8, 117, 15, 125, 17.1)), 3.1, 1),
        (art.cubic((17, 6.3), (29, 6.6, 35, 11.5, 48, 12.2),
                   (66, 13.6, 73.2, 6.7, 83, 5.8), (93, 4.9, 97.4, 6, 105, 7.8)), 1.65, .71),
        (art.cubic((6, 18.9), (19, 19.3, 30, 23.4, 44, 25.6),
                   (57.5, 27.4, 72.7, 23.2, 86.8, 20.5), (106, 16.1, 115.3, 22.6, 122, 23.2)), 1.8, .78),
    ),
)

CURLS = (
    (
        (art.cubic((2.3, 48.8), (14, 52.3, 23, 47.6, 33.2, 44.6),
                   (46.6, 41.3, 52, 33.1, 53.4, 27.5), (56.1, 18.2, 47.7, 14, 36.3, 20.4)), 3.3, 1),
        (art.cubic((12.6, 54.8), (22, 54.5, 31.7, 50.2, 39.9, 48.1),
                   (48, 45.4, 53.3, 39.3, 54.2, 35.4)), 1.8, .70),
        (art.cubic((49.7, 38.8), (48.5, 33.4, 53.1, 26.8, 49, 23),
                   (46.9, 20.6, 42.8, 23.1, 40, 25.7)), 1.2, .54),
    ),
    (
        (art.cubic((2.6, 19.4), (15.2, 16.2, 23.5, 20.4, 34.3, 21.6),
                   (45, 22.3, 52.4, 24, 54.7, 31.8), (58, 42.2, 48.7, 48, 41.8, 44.9),
                   (39.3, 44.1, 36.1, 40.1, 34.3, 39.2)), 3.4, 1),
        (art.cubic((13.8, 12.5), (24.8, 14.9, 34.6, 17, 42.6, 17.8),
                   (51, 18.8, 55.8, 22.8, 58.2, 28.7)), 1.6, .73),
        (art.cubic((51, 30.5), (54.1, 37.3, 49.2, 39.9, 43.1, 39.1),
                   (40.4, 38.6, 39.1, 36.2, 36.8, 34.3)), 1.3, .61),
    ),
)


def grain(draw, cx, cy, radius, angle, pigment, opacity, stretch=1):
    outline = ((-1, -.04), (-.54, -.67), (.22, -.82), (.93, -.28), (.76, .52), (-.26, .64))
    co, si = math.cos(angle), math.sin(angle)
    points = [(cx + radius*(a*stretch*co - b*si), cy + radius*(a*stretch*si + b*co))
              for a, b in outline]
    draw.polygon(art.screen_points(points), fill=(*pigment, opacity))
    if radius >= 1.65:
        # Only the largest fraction has a face broad enough to catch light.
        upper = min(range(len(points)), key=lambda i: points[i][1] + .32*points[i][0])
        facet = [points[upper-1], points[upper], points[(upper+1) % len(points)], (cx, cy)]
        lit = tuple(round(v + (target-v)*.58) for v, target in zip(pigment, (240, 203, 141)))
        draw.polygon(art.screen_points(facet), fill=(*lit, opacity))


def air_load(t, strand):
    start = art.ramp(t / .17)
    end = art.ramp((1-t) / .16)
    broken = 1 - .92 * art.band(t-(.25 + .025*strand), .066)
    broken *= 1 - .85 * art.band(t-(.62 - .025*strand), .048)
    return start * end * broken * (.36 + .64*art.ramp(t/.72))


def airborne(family, index):
    size = SIZES[family][0]
    curl = family == "SandCurl"
    paths = (CURLS if curl else RIBBONS)[index - 1]
    rng = np.random.default_rng((8809 if curl else 45841) + index)
    x, y = art.grid(size)
    eddies = art.texture_noise(size, (5, 3.4), rng)
    grit = art.texture_noise(size, (1.05, .86), rng)
    palette = ((156, 108, 65), (185, 132, 78), (200, 150, 88), (219, 170, 105), (230, 187, 124))
    image = Image.new("RGBA", (size[0] * art.AA, size[1] * art.AA))
    loose = Image.new("RGBA", image.size)
    draw = ImageDraw.Draw(loose)
    for strand, (points, width, opacity) in enumerate(paths):
        distance, along = ribbon_coordinates(x, y, points)
        load = air_load(along, strand) * opacity
        width_at = width * (.60 + .54*art.ramp(along/.68)) * (1 + .11*np.sin(14*along + strand))
        distance = distance + .59*eddies + .14*grit
        fine = art.band(distance + .45*width_at, width_at*1.52)
        core = art.band(distance - .16*width_at, width_at*.68)
        strand_edge = art.band(distance - .66*width_at, width_at*.37)
        density = np.clip(.85 + .21*eddies + .19*grit, .22, 1.38)
        alpha = (.23*fine + .60*core + .27*strand_edge) * load * density
        pigment = art.mix((151, 105, 64), (225, 180, 118), .46 + .25*core + .09*eddies + .05*grit)
        image.alpha_composite(art.rgba(pigment, alpha))

        # Saltating grains follow local tangents. The finer spray spreads off
        # both banks of the stream while its heavier grains stay together.
        points = np.asarray(points)
        vectors = np.diff(points, axis=0)
        lengths = np.linalg.norm(vectors, axis=1)
        travelled = np.r_[0, np.cumsum(lengths)]
        count = round(travelled[-1] * width * 2.2 * opacity)
        for t in rng.uniform(.015, .995, count):
            if rng.random() > .11 + .85*air_load(t, strand):
                continue
            arc = t * travelled[-1]
            i = np.searchsorted(travelled, arc) - 1
            tangent = vectors[i] / lengths[i]
            center = points[i] + tangent*(arc - travelled[i])
            fraction = rng.random()
            radius = .19 + (.88 if curl else .73) * fraction**2.2
            cross = rng.normal(0, width * (.94 + .60*(1-fraction)))
            cx, cy = center + (-tangent[1]*cross, tangent[0]*cross)
            shade = palette[rng.integers(len(palette))]
            angle = math.atan2(tangent[1], tangent[0]) + rng.uniform(-.63, .63)
            elongation = rng.uniform(.86, 1.5) if curl else rng.uniform(1.25, 2.8)
            grain(draw, cx, cy, radius, angle, shade, int(rng.uniform(116, 244)), stretch=elongation)
    image.alpha_composite(loose)
    return image


def rolling_grains(index):
    size = SIZES["SandGrains"][0]
    image = Image.new("RGBA", (size[0] * art.AA, size[1] * art.AA))
    draw = ImageDraw.Draw(image)
    # Each packet contains a few resolved sand grains at different heights.
    # No dust film connects them; the clear intervals carry through filtering.
    packets = (
        ((2.8, 10.6, .91, -.32), (6.2, 8.2, 2.52, -.65), (11.4, 3.6, 1.1, .41),
         (15.6, 7.2, 2.1, .12), (21.9, 12, 1.4, -.22), (26.5, 8.7, 3.35, -.48)),
        ((3.9, 5.1, 1.54, -.56), (7.5, 10.3, .83, .67), (11.9, 8.6, 3.15, -.31),
         (17.9, 4, .94, .68), (22, 5.6, 2.37, .85), (28, 11.2, 1.74, -.51)),
    )
    shades = ((203, 151, 91), (187, 132, 80), (223, 175, 111),
              (203, 149, 90), (223, 174, 109), (186, 128, 74))
    for (cx, cy, radius, angle), pigment in zip(packets[index-1], shades):
        grain(draw, cx, cy, radius, angle, pigment, 247, stretch=1.08)
    return image


# The low fetch and abrupt lee face differ between the two shoulders. Narrow
# weighted ridgelines project from both summits toward the foreground.
BANKS = (
    (art.cubic((2.6, 29.8), (18, 29.4, 28, 25.1, 40.9, 22.9),
               (53, 20.9, 62.3, 14.7, 71, 11.5), (79.8, 8.4, 85.6, 4.7, 91.4, 4.2),
               (95, 4.1, 98.4, 9.2, 101.5, 12.9), (106.8, 19.7, 111.2, 24.6, 117.7, 27.3),
               (121.3, 28.7, 123.2, 29.1, 125.7, 29.8)), (91.6, 4.2)),
    (art.cubic((2.2, 29.8), (12, 29.7, 20, 26.1, 30.1, 21.4),
               (39, 17.3, 45.3, 18.3, 51.3, 16), (59.6, 12.7, 67.7, 6.1, 75.6, 5.7),
               (79.6, 5.4, 83.2, 9.7, 86.2, 12.2), (89.5, 15, 94, 12.2, 97.8, 13.4),
               (103.4, 15.2, 107.5, 22.3, 112.6, 25.5), (117.5, 28.1, 122.6, 29.5, 125.2, 29.8)),
     (75.7, 5.7)),
)


def crest(index, cut=False):
    size = SIZES["SandCrest"][0]
    x, y = art.grid(size)
    rng = np.random.default_rng(9521 + index)
    outline, (peak_x, peak_y) = BANKS[index-1]
    points = np.asarray(outline)
    top = np.interp(x, points[:, 0], points[:, 1])
    bed = art.texture_noise(size, (6.4, 2.8), rng)
    fleck = art.texture_noise(size, (.76, .64), rng)
    top += .36*bed + .22*fleck
    if cut:
        # A scallop bites the lee side of the crown. The long windward
        # shoulder and the original seating line remain exactly in place.
        center = 91 if index == 1 else 81
        width = np.where(x < center, 18, 14 if index == 1 else 24)
        distance = np.abs((x-center)/width)
        hollow = np.maximum(0, 1-distance**1.55)
        top += np.minimum(hollow * (12.8 + .78*bed + .34*fleck), np.maximum(0, 23.5-top))
    foot = 30.2 + .20*np.sin(.087*x + index) + .09*bed
    depth = np.clip((y-top) / np.maximum(1, foot-top), 0, 1)
    edge = art.interval(x, 2.2, 125.9, 3.6)
    body = art.ramp((y-top+.34)/.67) * art.ramp((foot-y+.36)/.72) * edge
    ridge = peak_x - (y-peak_y)*(.89 if index == 1 else .58) + 1.4*np.sin((y-peak_y)*.17)
    lee = art.ramp((x-ridge+.55*bed+1)/2.5)
    sunny = art.mix((151, 101, 58), (226, 178, 107), .80 - .46*depth + .08*bed)
    shadow = art.mix((116, 77, 50), (205, 151, 91), .65 - .28*depth + .065*bed)
    color = art.mix(sunny, shadow, lee)

    # Each bed set runs down the lee at a slightly different dip. Its lower
    # boundary flattens at the toe and gradually buries the previous slip.
    for n, delta in enumerate((-11.5, -.8, 9.5, 19.8)):
        toe = peak_x + 19 + delta
        reach = np.maximum(0, toe-x)
        line = foot - (.28 + .016*n)*reach - .0125*reach**1.77 + .32*bed
        strength = lee * art.interval(x, peak_x-19+2*n, toe+1, 8.1) * art.ramp((foot-y)/2.5)
        strength *= np.clip(.79 + .24*np.sin(.098*x + 1.6*n) + .09*bed, .23, 1)
        color = art.mix(color, (120, 80, 48), .62*strength*art.band(y-line-.8, 1.03))
        color = art.mix(color, (229, 178, 105), .68*strength*art.band(y-line+.40, .79))
    for n, depth_fraction in enumerate((.33, .71)):
        line = top + (foot-top)*depth_fraction + 1.22*np.sin(.084*x + n + index)
        span = art.interval(x, 9 + 12*n, peak_x - 8 - 7*n, 13)
        strength = (1-lee)*span
        color = art.mix(color, (133, 87, 50), .58*strength*art.band(y-line-.50, .78))
        color = art.mix(color, (229, 182, 111), .56*strength*art.band(y-line+.66, .90))
    color = art.mix(color, (236, 191, 122), .59*art.band(x-ridge+.75, 1.8)*(1-.66*depth))
    crown = art.band(y-top-.69, 1.16) * np.clip(.72+.18*bed, .35, 1)
    color = art.mix(color, (242, 201, 140), crown)
    color = art.mix(color, (100, 73, 48), .55*art.band(y-foot+.50, 1.15))
    color += (7*fleck + 2.7*bed)[..., None]
    image = art.rgba(color, body)

    loose = Image.new("RGBA", image.size)
    draw = ImageDraw.Draw(loose)
    shades = ((218, 172, 103), (143, 99, 60), (234, 189, 121), (187, 137, 84))
    for _ in range(330):
        cx = rng.uniform(4.5, 123.5)
        cy = np.interp(cx, points[:, 0], points[:, 1])
        height = rng.random()
        if height < .20:
            cy += rng.uniform(-.82, .76)
        else:
            cy += (30.15-cy)*height
        radius = .17 + .53*rng.random()**1.5
        grain(draw, cx, cy, radius, rng.uniform(-.8, .7), shades[rng.integers(4)],
              int(rng.uniform(85, 193)))
    if cut:
        # Specks supported by the missing crown leave with the avalanche.
        alpha = np.asarray(loose.getchannel("A"))
        retained = np.where((hollow>0) & (y<25), body, 1)
        loose.putalpha(Image.fromarray(np.uint8(alpha * retained + .5)))
    image.alpha_composite(loose)
    return image


def verify(family, index):
    name = f"{family}{index}"
    path = art.MEDIA / f"{name}.tga"
    size, draw_size = SIZES[family]
    header = path.read_bytes()[:18]
    if header[2] != 2 or header[16] != 32 or header[17] & 15 != 8:
        raise ValueError(f"{name} must be a true-colour TGA with eight alpha bits")
    with Image.open(path) as image:
        if image.mode != "RGBA" or image.size != size:
            raise ValueError(f"{name} must be RGBA at {size}")
        channel = image.getchannel("A")
        alpha = np.asarray(channel)
        small = np.asarray(channel.resize(draw_size, Image.Resampling.BOX))
    if alpha[[0, -1], :].any() or alpha[:, [0, -1]].any():
        raise ValueError(f"{name} needs a clear filtering gutter")
    if small.max() < 74 or np.count_nonzero(small >= 20) < 6:
        raise ValueError(f"{name} disappears at its UI draw size")
    if family == "SandRibbon":
        thirds = size[0] // 3
        if alpha[:, -thirds:].sum() < 1.22 * alpha[:, :thirds].sum():
            raise ValueError(f"{name} lost its leading right edge")
    elif family == "SandCurl":
        if small[draw_size[1] // 2, :draw_size[0] // 2].max() > 35:
            raise ValueError(f"{name} must open into clear air on the left")
    elif family == "SandGrains":
        # Even the coarser fractions have clear gaps at native resolution.
        if np.count_nonzero(alpha.max(axis=0)[3:-3] < 15) < 2:
            raise ValueError(f"{name} needs separated groups of grains")
    elif family in ("SandCrest", "SandCrestCut"):
        w, h = size
        if np.count_nonzero(alpha[h - 3] > 45) < .64 * w:
            raise ValueError(f"{name} lost its bottom contact with the frame")
        if family == "SandCrest" and np.argmax((alpha > 70).sum(axis=0)) < .55 * w:
            raise ValueError(f"{name} needs a longer left shoulder")
    cells = alpha.reshape(8, size[1] // 8, 8, size[0] // 8).mean(axis=(1, 3))
    return "".join(f"{sum(1 << x for x in range(8) if row[x] >= 11):02x}" for row in cells)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="inspect existing textures")
    args = parser.parse_args()
    for family in SIZES:
        for index in (1, 2):
            if not args.check:
                if family in ("SandRibbon", "SandCurl"):
                    image = airborne(family, index)
                elif family == "SandGrains":
                    image = rolling_grains(index)
                else:
                    image = crest(index, cut=family == "SandCrestCut")
                art.save(f"{family}{index}", image, SIZES[family][0])
            print(f"{family}{index} = {verify(family, index)}")


if __name__ == "__main__":
    main()
