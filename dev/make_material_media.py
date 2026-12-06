"""Rebuild the local surface-material textures and their brush footprints."""
import numpy as np
from PIL import Image

if __package__:
    from . import make_runoff_media as art
    from .make_ambient_media import DUNES
else:
    import make_runoff_media as art
    from make_ambient_media import DUNES


def wet_patch(shape, site):
    size = art.LONG
    x, y = art.grid(size)
    body = art.polygon(size, DUNES[shape-1])
    top, foot = art.spans(body)
    rng = np.random.default_rng(311 + 29*shape + 13*site)
    grit = art.texture_noise(size, (1.0, .8), rng)
    grain = art.texture_noise(size, (4.4, 1.7), rng)
    if site == 1:
        cx, rx, ry = (56, 20, 5.5) if shape == 1 else (43, 19, 6.1)
        fraction = .64
    else:
        cx, rx, ry = (92, 17.4, 8.6) if shape == 1 else (86.5, 20.5, 7.9)
        fraction = .61
    # Capillary fronts follow the stratified face and run farther along its foot.
    cy = top + (foot-top)*fraction
    v = (y-cy)/ry
    u = (x-cx-2.0*np.sin(.39*y)+1.4*v)/(rx*(1+.11*np.clip(v,-1,1)))
    front = np.hypot(u,v)+.077*grain+.025*grit
    inside = art.ramp((1.06-front)/.22)*body
    pore = art.mix((66, 45, 37), (126, 87, 55),
                   .36 + .20*(1-v) + .13*grain+.075*grit)
    pore = art.mix(pore, (158, 123, 80), .45*art.band(front-.76,.16)*art.ramp(v+.12))
    pore = art.mix(pore, (219, 194, 143),
                   .74*art.band(v+.47-.11*np.sin(.31*x),.16)*art.interval(u,-.84,.30,.32))
    wet = art.rgba(pore, (.89+.08*art.band(front-.7,.27))*inside)
    # Fine mineral grains make an interrupted tide mark on the receding front.
    line = art.band(front-.90,.155)*body
    line *= np.clip(.55+.35*v+.26*np.sin(.12*x+shape)+.18*grain,.16,1)
    rim = art.mix((136,91,57), (233,190,115), .55+.24*v+.14*grit)
    return wet, art.rgba(rim, line)


def wash():
    size = (128,16)
    x,y = art.grid(size)
    rng=np.random.default_rng(7741)
    grit=art.texture_noise(size,(1.6,.65),rng)
    center=9.8+.90*np.sin(.077*x)-1.4*art.band(x-94,17)
    reach=art.interval(x,2,126,8)
    belly=art.band(x-97,19)
    width=.52+.015*x+1.6*belly
    v=(y-center)/width
    dense=art.band(v,.82)*(.22+.0056*x+.39*belly)
    lip=art.band(v-.83,.26)*(.25+.55*belly)
    color=art.mix((125,76,45),(219,169,96),.48+.18*v+.14*grit)
    color=art.mix(color,(249,211,143),.88*lip)
    return art.rgba(color,np.clip(dense+lip,0,1)*reach), size


def settled_fan(shape):
    size=art.LONG
    x,y=art.grid(size)
    body=art.polygon(size,art.POOLS[shape-1])
    top,foot=art.spans(body)
    v=(y-top)/np.maximum(1,foot-top)
    rng=np.random.default_rng(96311+shape)
    turns=art.texture_noise(size,(6.4,1.9),rng)
    grit=art.texture_noise(size,(.85,.64),rng)
    u=(x-90)/39 if shape==1 else (34-x)/37
    # The fine fraction spreads beneath the clear water, coarser grains settle
    # beside the impact and expose the existing silver meniscus at the ends.
    radial=np.sqrt(u*u+((v-.69)/.39)**2)+.09*turns
    fan=art.ramp((1.09-radial)/.46)*body*art.ramp((1-v)/.13)
    ripple=art.band(radial-.71+.035*turns,.14)
    color=art.mix((109,77,51),(201,151,87),.43+.20*v+.11*grit+.18*ripple)
    return art.rgba(color,fan*np.clip(.75+.16*grit,0,1))


def pool_ring(shape, phase):
    size = art.LONG
    x, y = art.grid(size)
    body = art.polygon(size, art.POOLS[shape-1])
    # At the measured outlet the incoming bead is centered on the route and
    # sits a few UI units above the metal. Its wave starts in the same water.
    cx, cy = 64., (24.6 if shape == 1 else 24.0)
    rx, ry = ((7.6, 2.5), (18.7, 4.1), (32.6, 6.4), (54.4, 9.3))[phase-1]
    dx, dy = x-cx, y-cy
    angle = np.arctan2(dy/ry, dx/rx)
    # Signed screen-space distance keeps the fine silver lip a nearly
    # constant thickness as the circumference grows into the two lobes.
    d = (np.hypot(dx/rx, dy/ry)-1)
    d /= np.maximum(.016, np.hypot(np.cos(angle)/rx, np.sin(angle)/ry))
    d -= .28*np.sin(3*angle+shape)+.17*np.sin(5*angle+.3*phase)
    lit = np.clip(.62-.33*np.sin(angle)-.18*np.cos(angle+shape),.2,1)
    back = art.band(d-.60, 1.37)
    front = art.band(d+.86, 1.12)
    # A short afterwave separates from the crest as the first ring spreads.
    echo = art.band(d+2.55+.48*phase, .77)*art.ramp((phase-1)/2)
    echo *= art.ramp((-np.cos(angle)+.35)/.8)
    cover = np.clip(.82*back+.98*front+.55*echo,0,1)*body
    rgb = art.mix((26,59,76), (105,166,181), .22+.46*back)
    rgb = art.mix(rgb,(234,246,241),np.clip(lit*1.35*front+.72*echo,0,1))
    return art.rgba(rgb,cover)


def icicle(shape):
    size = (32, 64)
    x, y = art.grid(size)
    rng = np.random.default_rng(8156+shape)
    grit = art.texture_noise(size, (1.3, 3.8), rng)
    if shape == 1:
        outline = [(16,2.1),(17.4,6),(19.8,19),(21.2,29),(24.8,41),
                   (25,49),(28.2,55),(29,60),(24,61),(19,59.7),(12,61.1),
                   (4.1,59.8),(5.4,55),(8.2,51),(9.7,36),(12.3,27),(13.6,14)]
        spine = 16-.070*y+1.6*np.sin(y*.086)
    else:
        outline = [(16,2.1),(18.3,8.5),(19.4,16),(19.1,24),(22.1,31),
                   (22.5,40),(26.2,49),(28.8,56.5),(28.1,60.9),(21.5,59.5),
                   (15.5,61),(3.8,60),(4.5,55),(7.7,47.5),(8.3,40),(10.8,30),
                   (12.6,23),(14.6,15.2)]
        spine = 16+.041*y-1.6*np.sin(y*.115)
    mask = art.polygon(size, outline)
    face = x-spine
    rgb = art.mix((54,98,124),(159,202,214),.63+.18*np.sin(.39*x+.08*y)+.07*grit)
    rgb = art.mix(rgb,(46,81,105),.74*art.ramp((face-.35)/1.0))
    rgb = art.mix(rgb,(220,244,241),.97*art.band(face+.45,1.20))
    rgb = art.mix(rgb,(175,214,220),.88*art.band(face-.13*y,1.00))
    for level in ((42,52,56) if shape==1 else (35,46,54)):
        lamina = y-level-.15*face-.014*face**2
        rgb = art.mix(rgb,(209,229,227),.52*art.band(lamina,.82)*art.ramp((y-28)/15))
    alpha = mask*np.clip(.80+.18*art.band(face,.95)+.06*np.sin(.45*x),0,1)
    return art.rgba(rgb,alpha)


def write(name,image,size):
    art.save(name,image,size)
    with Image.open(art.MEDIA/f"{name}.tga") as source:
        a = np.asarray(source.getchannel("A"))
    cells = a.reshape(8, a.shape[0]//8, 8, a.shape[1]//8).mean(axis=(1,3))
    print(name, "".join(f"{sum(1<<n for n,p in enumerate(row) if p>=11):02x}" for row in cells))


def main():
    for shape in (1,2):
        write(f"Icicle{shape}",icicle(shape),(32,64))
        for site in (1,2):
            wet,rim=wet_patch(shape,site)
            write(f"SandWet{shape}{site}",wet,art.LONG)
            write(f"SandDryRim{shape}{site}",rim,art.LONG)
        write(f"SandWashPool{shape}",settled_fan(shape),art.LONG)
        for phase in range(1,5):
            write(f"PoolRing{shape}{phase}",pool_ring(shape,phase),art.LONG)
    write("SandWash",*wash())


if __name__=="__main__":
    main()
