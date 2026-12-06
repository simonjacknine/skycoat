"""Draw condensing vapour and the polished, heated edge in local frame space.

Run with python dev/make_heat_media.py. Both materials meet the contour at
image bottom. The metal repeats along x. Each vapour sheet starts at x = 0.5.
"""
import numpy as np
from PIL import Image

if __package__:
    from .make_runoff_media import MEDIA, band, cubic, grid, mix, ramp, texture_noise
else:
    from make_runoff_media import MEDIA, band, cubic, grid, mix, ramp, texture_noise


VAPOR_SIZE = (64, 64)
RIM_SIZE = (128, 32)

# Paths run from a vent just below the image into clear air. In each pair the
# second path is the far fold of the sheet catching the light as it separates.
PLUMES = (
    (cubic((.503, 1.025),
           (.49,.93, .61,.86, .59,.756), (.567,.646, .30,.61, .325,.498),
           (.35,.39, .606,.391, .65,.272), (.697,.161, .55,.118, .584,.025)),
     cubic((.457,.655),
           (.377,.548, .515,.492, .651,.487), (.754,.484, .818,.409, .794,.340),
           (.778,.275, .653,.266, .666,.178))),
    (cubic((.5, 1.025),
           (.52,.92, .37,.872, .391,.765), (.412,.664, .564,.636, .531,.532),
           (.498,.435, .294,.449, .247,.34), (.188,.205, .334,.185, .253,.04)),
     cubic((.419,.714),
           (.444,.618, .662,.592, .714,.487), (.771,.379, .635,.349, .649,.27),
           (.658,.229, .702,.207, .744,.173))),
    (cubic((.499, 1.025),
           (.49,.924, .604,.856, .558,.751), (.519,.668, .409,.669, .434,.579),
           (.463,.476, .704,.508, .765,.393), (.831,.272, .656,.261, .714,.152),
           (.754,.079, .805,.075, .846,.027)),
     cubic((.543,.761),
           (.548,.667, .345,.625, .298,.536), (.261,.457, .365,.433, .344,.373),
           (.331,.344, .285,.328, .25,.302))),
)


def ribbon_coordinates(x, y, points):
    """Signed across-sheet distance and distance travelled from the source."""
    # Downsample the Bézier polyline. Its subpixel curvature is retained at
    # native resolution while closest-point projection gives a smooth normal.
    points = np.asarray(points)[::3]
    segments = np.diff(points, axis=0)
    lengths = np.linalg.norm(segments, axis=1)
    distance_sq = np.full(x.shape, np.inf)
    signed = np.zeros(x.shape)
    along = np.zeros(x.shape)
    travelled = 0.
    for (px, py), (dx, dy), length in zip(points, segments, lengths):
        ax, ay = x - px, y - py
        t = np.clip((ax*dx + ay*dy) / length**2, 0, 1)
        ex, ey = ax-t*dx, ay-t*dy
        d = ex*ex + ey*ey
        nearer = d < distance_sq
        signed[nearer] = (np.sign(dx*ey - dy*ex)*np.sqrt(d))[nearer]
        along[nearer] = (travelled + t*length)[nearer]
        distance_sq = np.minimum(distance_sq, d)
        travelled += length
    return signed, along / travelled


def vapor(index):
    w, h = VAPOR_SIZE
    x, y = grid(VAPOR_SIZE)
    x, y = x/w, y/h
    z = 1-y
    rng = np.random.default_rng(10843 + index)
    roll = np.clip(texture_noise(VAPOR_SIZE, (10,9), rng), -1.6, 1.6)
    grain = np.clip(texture_noise(VAPOR_SIZE, (3.4,4.7), rng), -2, 2)
    # Turbulence develops above the source. Its foot remains attached.
    displaced_x = x + (.015*roll + .004*grain)*ramp(z/.5)
    displaced_y = y + .009*roll*ramp(z/.6)
    main, rear = PLUMES[index-1]
    d, t = ribbon_coordinates(displaced_x, displaced_y, main)
    width = np.interp(t, (0,.12,.32,.52,.70,.87,1), (.029,.054,.084,.093,.106,.08,.034))
    width *= 1 + .13*np.sin(14*t + index) + .065*roll
    strength = np.interp(t, (0,.09,.28,.54,.75,.9,1), (.83,1,.95,.90,.70,.43,0))
    # The moving boundary is optically thicker than the sheet behind it. The
    # offset changes sign along the curve as the near face rolls over.
    turn = np.sin(12*t + index)
    body = .40*band(d+width*.16*turn, width*1.07)
    fold = .79*band(d-width*.32*turn, width*.50)
    hem = .27*band(d+width*.78*turn, width*.30)*(.4+.6*np.abs(turn))
    main_alpha = (1-(1-body)*(1-fold)*(1-hem))*strength
    rd, rt = ribbon_coordinates(displaced_x, displaced_y, rear)
    rw = np.interp(rt, (0,.23,.5,.75,1), (.039,.066,.070,.050,.022))
    back = band(rd, rw*.64) + .36*band(rd+rw*.63, rw*.95)
    back *= .57*ramp(rt/.17)*ramp((1-rt)/.34)
    air = 1 - (1-main_alpha)*(1-back)
    air *= np.clip(.97 + .075*roll + .049*grain, .75, 1.1)
    air *= ramp((x-.017)/.06)*ramp((.984-x)/.065)*ramp((y-.012)/.085)
    # Off-white condenser at the vent, silver-blue sheet in cooler air. The
    # dense fold stays brighter than its far-side veil under ordinary BLEND.
    light = .27 + .50*fold + .12*strength + .26*back + .035*roll
    rgb = mix((140,170,182), (242,247,239), light)
    rgb = mix(rgb, (239,226,199), .66*ramp((y-.68)/.31))
    return rgb, np.clip(air, 0, .90)


def heated_rim():
    w, h = RIM_SIZE
    x, y = grid(RIM_SIZE)
    u, v = 2*np.pi*x/w, y/h
    # Each strip is a sample of the same continuous rail. Polish and patina
    # modulate the copper face; the narrow wire has the full width of the rail.
    polish = .48*np.sin(u+.72) + .27*np.cos(2*u-.61) + .18*np.sin(3*u+1.93)
    patina = .46*np.sin(2*u+8*v-.7) + .30*np.cos(5*u-10*v+.9) + .18*np.cos(9*u+15*v)
    wire = band(v-.918-.003*np.sin(3*u)-.002*np.cos(2*u), .097)
    bevel = band(v-.772-.008*polish, .166)
    reflection = band(v-.59-.011*patina, .211)
    contact = band(v-.980, .184)
    outer = reflection*(.25+.023*polish+.017*patina)
    brass = bevel*(.52+.028*polish+.015*patina)
    filament = wire*(.92+.016*polish)
    alpha = 1-(1-outer)*(1-brass)*(1-filament)*(1-.46*contact)
    alpha *= ramp((v-.075)/.21)
    copper = mix((163,75,47), (224,126,69), .47+.09*polish+.12*patina)
    copper = mix(copper, (242,153,87), .70*bevel+.19*contact)
    rgb = mix(copper, (254,204,142), .87*wire+.10*contact)
    return rgb, alpha


def heated_contact():
    # This strip sits directly on the native metal in BLEND mode. Its broad,
    # neutral centre accepts the copper vertex tint at just two UI pixels.
    # Clear transverse edges keep the original bevel visible on either side.
    _, y = grid(RIM_SIZE)
    v = y / RIM_SIZE[1]
    shoulder = ramp((np.minimum(v, 1-v)-.037)/.135)
    center = band(v-.50, .33)
    alpha = shoulder*(.81+.11*center)
    rgb = mix((243,243,239), (255,251,241), .24+.74*center)
    return rgb, alpha


def save(name, size, rgb, alpha, repeat=False):
    # Filter premultiplied colours. In fully clear texels keep the hue of the
    # nearby air or bronze for straight-alpha sampling at fractional UI scales.
    colors = np.uint8(np.clip(rgb, 0, 255) + .5)
    packed = np.dstack((colors, np.uint8(np.clip(alpha, 0, 1)*255 + .5)))
    small = np.array(Image.fromarray(packed).resize(size, Image.Resampling.LANCZOS))
    background = np.asarray(Image.fromarray(colors).resize(size, Image.Resampling.BILINEAR))
    faint = small[:, :, 3] < 8
    small[faint, :3] = background[faint]
    small[0, :, 3] = 0
    if repeat:
        small[:, -1] = small[:, 0]
    else:
        small[:, [0,-1], 3] = 0
    Image.fromarray(small).save(MEDIA / f"{name}.tga")


def main():
    MEDIA.mkdir(exist_ok=True)
    for index in range(1, len(PLUMES)+1):
        save(f"HeatVapor{index}", VAPOR_SIZE, *vapor(index))
    save("HeatRim", RIM_SIZE, *heated_rim(), repeat=True)
    save("HeatContact", RIM_SIZE, *heated_contact(), repeat=True)


if __name__ == "__main__":
    main()
