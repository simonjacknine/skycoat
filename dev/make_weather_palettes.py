"""Rebuild Skycoat's original weather sprites and collision masks, or verify a checkout."""
import argparse
import io
import math
import random
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw


ADDON = Path(__file__).resolve().parents[1] / "Skycoat"
MEDIA = ADDON / "Media" / "Palettes"
PI = math.pi


class Canvas:
    """Draw in top-down, normalized artwork coordinates, supersampled for small UI sprites."""

    def __init__(self, size):
        self.size = size
        self.w, self.h = (n * 3 for n in size)
        self.image = Image.new("RGBA", (self.w, self.h))
        self.draw = ImageDraw.Draw(self.image)

    def points(self, points):
        return [(round(x * self.w), round(y * self.h)) for x, y in points]

    def shape(self, points, color):
        self.draw.polygon(self.points(points), fill=color)

    def line(self, points, color, width):
        self.draw.line(self.points(points), fill=color, width=max(1, round(width * min(self.w, self.h))), joint="curve")

    def oval(self, x, y, rx, ry, color):
        self.draw.ellipse(self.points([(x-rx, y-ry), (x+rx, y+ry)]), fill=color)

    def finish(self):
        return self.image.resize(self.size, Image.Resampling.LANCZOS)


def snowpack(r, i, name):
    coat = name == "Crust"
    c = Canvas((64, 64))
    foot, depth = .54, .23
    hills = [(r.uniform(.12,.88), r.uniform(.08,.27), r.uniform(.28,.99)) for _ in range(3+i%4)]
    seams = [r.uniform(.10,.90) for _ in range(2+i%3)]
    peaks = sorted((r.uniform(.07,.93), r.uniform(.008,.025)) for _ in range(18))
    for k in range(c.w):
        x = (k+.5)/c.w
        mound = max(height*math.exp(-abs((x-cx)/w)**2.4) for cx,w,height in hills)
        mound *= min(1,x/.11,(1-x)/.11)
        top = foot-depth*mound
        if mound < .05:
            continue
        for row in range(max(0,round(top*c.h)), min(c.h,round(foot*c.h))):
            y = (row+.5)/c.h
            # Interleaved seam and base pieces share the very same mountain profile.
            seam = min(abs(x-s-.023*math.sin(13*y+i)) for s in seams)
            if (seam < .018) != coat:
                continue
            sky = max(0,min(1,(foot-y)/max(.001,foot-top)))
            sparkle = 14*max(0,1-abs(y-top)/.028)+3*math.sin(214*x+152*y)
            c.draw.point((k,row), fill=(int(min(255,136+98*sky+sparkle)),
                                     int(min(255,172+70*sky+sparkle)),int(min(255,197+53*sky+sparkle)),245))
    if coat:
        for x,size in peaks:
            y = foot-.035-.012*math.sin(13*x+i)
            c.oval(x,y,size,size*.58,(226,242,250,184))
    return c.finish()


@lru_cache(maxsize=9)
def cloud_snow(name, source):
    with Image.open(ADDON/"Media"/f"{name}{source}.tga") as bitmap:
        return bitmap.convert("RGBA")


def aged_snow(r,i,name):
    # Keep all three shipped bank / consolidating seam / hanging lip designs.
    # Additional shapes combine sections of their granular painted terrain.
    if i<=3:
        return cloud_snow(name,i)
    left,right=r.sample((1,2,3),2)
    w,h=cloud_snow(name,left).size
    yy,xx=np.mgrid[0:h,0:w]
    x=(xx+.5)/w
    y=(yy+.5)/h
    split=r.uniform(.27,.73)
    blend=np.clip((x-split+.10)/.20,0,1)
    blend=blend**2*(3-2*blend)
    peak=r.uniform(.18,.82)
    width=r.uniform(.09,.25)
    height=r.uniform(-.29,.34)
    slope=r.uniform(-.30,.30)
    factor=r.uniform(.76,1.18)+height*np.exp(-((x-peak)/width)**2)+slope*(x-.5)
    anchor=.035 if name=="SnowLip" else .955
    v=np.clip((anchor+(y-anchor)/factor)*h-.5,0,h-1)
    def lobe(source):
        # Smooth changes in lobe width keep the original shading, grain and
        # shadow. Apply the same lateral map to all three parts of this cap.
        u=np.interp(x,[0,.28,.66,1],[0,r.uniform(.12,.45),r.uniform(.52,.85),1])
        if r.random()<.5:
            u=1-u
        u=np.clip(u*w-.5,0,w-1)
        bitmap=np.asarray(cloud_snow(name,source).convert("RGBa"),dtype=float)
        x0,y0=u.astype(int),v.astype(int)
        x1,y1=np.minimum(w-1,x0+1),np.minimum(h-1,y0+1)
        dx,dy=(u-x0)[...,None],(v-y0)[...,None]
        top=bitmap[y0,x0]*(1-dx)+bitmap[y0,x1]*dx
        bottom=bitmap[y1,x0]*(1-dx)+bitmap[y1,x1]*dx
        return top*(1-dy)+bottom*dy
    pixels=lobe(left)*(1-blend[...,None])+lobe(right)*blend[...,None]
    return Image.frombytes("RGBa",(w,h),pixels.round().astype(np.uint8).tobytes()).convert("RGBA")


def crystal(c, cx, cy, length, angle, r, dendrite=True):
    arms = 6
    thickness = r.uniform(.08,.145)*length
    branches = [r.uniform(.30,.48), r.uniform(.56,.76)]
    for k in range(arms):
        a = angle+k*2*PI/arms
        dx,dy = math.cos(a),math.sin(a)
        c.line([(cx,cy),(cx+length*dx,cy+length*dy)],(171,219,241,245), thickness)
        if dendrite:
            for step in branches:
                x,y = cx+dx*length*step,cy+dy*length*step
                span = length*(1-step)*.89
                for side in (-1,1):
                    b=a+side*PI/3
                    c.line([(x,y),(x+span*math.cos(b),y+span*math.sin(b))], (226,246,252,238),thickness*.80)
    c.oval(cx,cy,thickness*1.4,thickness*1.4,(250,253,255,255))


def flakes(r,i,name):
    c=Canvas((32,32))
    mode=i%4
    radius=r.uniform(.31,.445)
    angle=r.uniform(-PI/6,PI/6)
    if mode in (0,2):
        plate=radius*(.53 if mode==0 else .30)
        c.shape([(.5+plate*math.cos(angle+j*PI/3),.5+plate*math.sin(angle+j*PI/3)) for j in range(6)],
                (152,200,232,228))
    crystal(c,.5+r.uniform(-.06,.06),.5,radius,angle,r,mode!=3)
    if mode==3:
        crystal(c,.56+r.uniform(-.10,.10),.57,r.uniform(.15,.26),angle+.35,r)
    return c.finish()


def frost(r,i,name):
    c=Canvas((64,64))
    if name=="Ice":
        for k in range(2+i%4):
            crystal(c,r.uniform(.15,.85),r.uniform(.44,.55),r.uniform(.10,.25),r.random()*PI,r)
    else:
        for k in range(2+i%5):
            x,y=r.uniform(.14,.86),.95
            dx,dy=r.uniform(-.26,.26),-r.uniform(.45,.87)
            c.line([(x,y),(x+dx,y+dy)],(127,194,225,249),.034)
            for j in range(1,5):
                q=j/6
                for side in (-1,1):
                    xx,yy=x+q*dx,y+q*dy
                    ex,ey=xx+side*(1-q)*r.uniform(.12,.32),yy+(1-q)*dy*.39
                    c.line([(xx,yy),(ex,ey)],(205,240,249,242),.025)
                    c.line([((xx+ex)/2,(yy+ey)/2),((xx+ex)/2+.05*dx,(yy+ey)/2+.10*dy)],
                           (234,248,255,214),.019)
    return c.finish()


def pendant(r,i,name):
    c=Canvas((32,64))
    # V=.035 is the melt bead contact. The half-turn in the renderer leaves U=.5 fixed.
    stations=[(.5,.035,.012)]
    mode=i%5
    bend=r.uniform(-.23,.23)
    width=r.uniform(.19,.42)
    bulge=r.uniform(.34,.74)
    waist=r.uniform(.48,.77)
    for y in (.22,.40,.57,.72,.84,.94):
        radius=width*(y/.94)**r.uniform(.70,1.85)
        if mode==1:
            radius+=.16*math.exp(-((y-bulge)/.15)**2)
        elif mode==2:
            radius*=1-.76*math.exp(-((y-waist)/.14)**2)
        elif mode==3:
            radius*=.62 if y<.72 else 1.12
        x=.50+bend*math.sin((y-.035)/.905*PI)+r.uniform(-.032,.032)
        stations.append((x,y,min(radius,x-.02,.98-x)))
    # Satellite spires share the root but terminate above the central tip.
    # Each has its own illuminated plane and shadow face.
    for k in range(mode):
        side=(-1,1)[(k+i//5)%2]
        bx=.50+side*r.uniform(.09,.29)
        ex=max(.045,min(.955,bx+side*r.uniform(.04,.18)))
        ey=r.uniform(.13,.70)
        root=.93-r.uniform(.005,.045)
        w=r.uniform(.055,.105)
        c.shape([(bx-w,root),(bx+w,root),(ex+w*.42,ey+.15),(ex,ey)],
                (99,167,197,245))
        c.shape([(bx-w,root),(bx-w*.26,root),(ex,ey)],(204,237,244,249))
    if name=="Shard":
        # A detached pendant keeps its original lower facets and gains a broken shoulder.
        stations[-1]=(stations[-1][0],r.uniform(.81,.88),stations[-1][2]*.94)
    for j in range(1,len(stations)):
        x0,y0,h0=stations[j-1]; x,y,h=stations[j]
        for left,right,color in [(-1,-.38,(99,159,193,237)),(-.38,-.16,(219,243,250,250)),
                                 (-.16,.33,(152,203,222,238)),(.33,.80,(63,119,155,242)),(.80,1,(195,231,242,235))]:
            c.shape([(x0+h0*left,y0),(x0+h0*right,y0),(x+h*right,y),(x+h*left,y)],color)
        if j>2 and (j+i)%2==0:
            c.line([(x-.84*h,y-.022),(x+.10*h,y-.004),(x+.75*h,y-.035)],(197,232,243,243),.019)
    x,y,h=stations[-1]
    if name=="Shard":
        c.shape([(x-h,y),(x-.55*h,y+.06),(x-.24*h,y+.015),(x+.12*h,y+.085),
                 (x+.5*h,y+.03),(x+h,y-.018)],(209,235,240,244))
        for k in range(1+i%3):
            ux=r.choice((.13,.87))+r.uniform(-.07,.07)
            uy=r.uniform(.30,.69)
            c.shape([(ux,uy-.07),(ux+.047,uy+.012),(ux+.022,uy+.12),(ux-.045,uy+.02)],(165,214,234,225))
    return c.finish()


def sand(r,i,name):
    inner=name=="Silt"
    c=Canvas((64,64) if inner else (64,32))
    count=3+i%5
    piles=[]
    for j in range(count):
        x=(j+r.uniform(.27,.75))/count
        y=r.uniform(.45,.55) if inner else r.uniform(.67,.87)
        if name=="SandStrike":
            y=.79-r.uniform(.16,.59)*math.sin(PI*x)
        piles.append((x,y,r.uniform(.046,.13),r.uniform(.023,.08)))
    for x,y,rx,ry in piles:
        for j in range(23+i%13):
            u,v=r.gauss(x,rx*.55),r.gauss(y,ry*.7)
            grain=r.uniform(.010,.033)*(1.23 if name=="SandStrike" else 1)
            shade=r.randint(0,60)
            c.oval(u,v,grain,grain*(.72 if inner else 1.35),(169+shade,119+shade,65+shade, r.randint(146,248)))
    return c.finish()


def field(size):
    w,h=size
    y,x=np.mgrid[0:h*2,0:w*2]
    return (x+.5)/(2*w),(y+.5)/(2*h)


def tone(size,alpha,cool,warm,shine):
    alpha=np.clip(alpha,0,1)
    shine=np.clip(shine,0,1)
    rgb=[lo+(hi-lo)*shine for lo,hi in zip(cool,warm)]
    image=np.uint8(np.dstack((*rgb,255*alpha)).clip(0,255))
    return Image.fromarray(image).resize(size,Image.Resampling.LANCZOS)


def wind(r,i,name):
    size=(64,32)
    x,y=field(size)
    density=np.zeros_like(x)
    phase=r.random()*2*PI
    for j in range(2+i%4):
        center=r.uniform(.31,.70)
        width=r.uniform(.17,.39)
        extent=r.uniform(.12,.30)
        cy=r.uniform(.35,.68)
        if name=="SandCurl":
            spin=r.choice((-1,1))
            for t in np.linspace(0,1,25):
                a=phase+spin*t*PI*r.uniform(1.7,1.85)
                u=center+width*(1-.69*t)*math.cos(a)
                v=cy+extent*(1-.70*t)*math.sin(a)
                density+=.23*np.exp(-((x-u)/.053)**2-((y-v)/(.033+.021*t))**2)
        else:
            arc=cy+extent*np.sin(x*r.uniform(3.2,8.0)+phase+j)
            density+=r.uniform(.42,.82)*np.exp(-((x-center)/width)**2-((y-arc)/r.uniform(.028,.095))**2)
    return tone(size,density,(171,132,88),(247,222,174),.40+density*.51)


def spark(r,i,name):
    storm=name=="Flash"
    size=(64,32) if storm else (64,64)
    x,y=field(size)
    # Main reflective crest crosses the middle of the native decorative strip.
    cx,cy=r.uniform(.30,.70),r.uniform(.46,.54)
    alpha=np.zeros_like(x)
    if storm:
        # A branching reflection keeps its brightest fork on the masked metal rail.
        n=6+i%4
        xx=np.linspace(.03,.97,n)
        yy=np.array([r.uniform(.27,.73) for _ in xx]); yy[n//2]=cy
        spine=np.interp(x,xx,yy)
        fade=np.clip(np.minimum(x,1-x)*7,0,1)
        alpha+=fade*np.exp(-((y-spine)/r.uniform(.023,.055))**2)
        for j in range(1,2+i%4):
            k=r.randrange(1,n-1)
            center=yy[k]+(x-xx[k])*r.uniform(-2.2,2.2)
            alpha+=.78*np.exp(-((x-xx[k])/.145)**2-((y-center)/.024)**2)*(x>=xx[k])
    for j in range(1+i%4):
        u=cx if j==0 else r.uniform(.12,.88)
        v=cy if j==0 else cy+r.uniform(-.12,.12)
        horizontal=r.uniform(.11,.38); vertical=r.uniform(.07,.25)
        dx,dy=x-u,y-v
        tilt=r.uniform(-.46,.46)
        line=dy-tilt*dx
        if storm:
            # Angular reflections break around the corner of hammered metal.
            for k in range(3):
                bend=r.uniform(-.16,.16)
                line=line+bend*np.abs(dx-r.uniform(-.17,.17))
        else:
            line=dy-tilt*dx*.36
        alpha+=np.exp(-(dx/horizontal)**2-(line/r.uniform(.018,.056))**2)
        alpha+=(.41 if storm else .78)*np.exp(-(dx/r.uniform(.021,.048))**2-(dy/vertical)**2)
        alpha+=.38*np.exp(-(dx/(horizontal*.55))**2-(dy/(vertical*.50))**2)
    return tone(size,alpha,(129,157,221) if storm else (228,170,87),
                (245,250,255) if storm else (255,252,229),alpha)


def heat(r,i,name):
    size=(32,64) if name=="HeatVapor" else (64,32)
    x,y=field(size)
    alpha=np.zeros_like(x)
    phase=r.uniform(0,2*PI)
    if name=="HeatVapor":
        for j in range(2+i%3):
            height=r.uniform(.26,.65)
            center=.5+(.955-y)*r.uniform(.12,.34)*np.sin(r.uniform(5,11)*y+phase+j)
            width=.024+(1-y)*r.uniform(.06,.17)
            alpha+=r.uniform(.46,.85)*np.exp(-((x-center)/width)**2-((y-height)/r.uniform(.27,.53))**2)
        alpha*=np.clip((.97-y)*16,0,1)*np.clip(y*11,0,1)
        return tone(size,alpha,(174,183,181),(251,243,223),alpha)
    if name=="HeatPatina":
        # A broad copper field reads through the native trim mask around both frame shapes.
        alpha=.23+.30*y+.06*np.sin(9*x+phase)
    for j in range(3+i%5):
        u=(j+r.uniform(.17,.84))/(3+i%5)
        v=r.uniform(.16,.88) if name=="HeatPatina" else r.uniform(.52,.81)
        ridge=y-v-.08*np.sin(x*r.uniform(3,10)+phase+j)
        alpha+=r.uniform(.38,.85)*np.exp(-((x-u)/r.uniform(.09,.30))**2-(ridge/r.uniform(.04,.19))**2)
    if name=="HeatRim":
        alpha+=.33*np.exp(-((y-.78)/.12)**2)
    return tone(size,alpha,(217,143,80),(255,241,198),alpha)


# Snow and crust are complementary prints. A matching crystal retains its facets after shedding.
# Stable independent streams keep a new family from renumbering existing sprites.
GROUPS = [
    ("Snow","Powder",16,101,snowpack,"inner"), ("Snow","Crust",16,101,snowpack,None),
    ("Snow","OverBank",16,103,aged_snow,"outer"), ("Snow","OverBridge",16,103,aged_snow,None),
    ("Snow","SnowLip",16,103,aged_snow,"outer"),
    ("Snow","OverFlake",20,105,flakes,"both"),
    ("Ice","Ice",45,202,frost,None), ("Ice","OverRime",55,203,frost,None),
    ("Icicles","Pendant",100,304,pendant,None), ("BrokenIce","Shard",100,304,pendant,None),
    ("Wind","SandRibbon",50,405,wind,"outer"), ("Wind","SandCurl",50,406,wind,"outer"),
    ("Storm","Flash",100,507,spark,None),
    ("Sand","Silt",50,608,sand,"inner"), ("Sand","OverGrain",25,609,sand,"outer"),
    ("Sand","SandStrike",25,610,sand,"outer"),
    ("Heat","HeatVapor",50,711,heat,None), ("Heat","HeatRim",25,712,heat,None),
    ("Heat","HeatPatina",25,713,heat,None), ("Sun","Reflection",100,814,spark,None),
]


def contact_rows(alpha):
    # A set bit guarantees every source texel in that cell is painted.
    h,w=alpha.shape
    filled=alpha.reshape(32,h//32,32,w//32).min(axis=(1,3))>=32
    rows=[sum(1<<int(i) for i in np.flatnonzero(row)) for row in filled]
    first=next(i for i,row in enumerate(rows) if row)
    last=max(i for i,row in enumerate(rows) if row)
    return "{"+",".join([str(first)]+[hex(v) for v in rows[first:last+1]])+"}"


def write(path,content,check):
    if check:
        if not path.is_file() or path.read_bytes()!=content:
            raise ValueError(f"{path} differs from its generated content")
    else:
        path.parent.mkdir(parents=True,exist_ok=True)
        path.write_bytes(content)


def main(check):
    masks=["-- Generated from the packaged alpha by dev/make_weather_palettes.py.", "local _, A = ...","A.paletteMasks={"]
    expected=set()
    seen={}
    previews={}
    for bank,name,count,stream,draw,touch in GROUPS:
        signatures=seen.setdefault(bank,set())
        if touch:
            masks.append("    "+name+"={")
        for index in range(1,count+1):
            r=random.Random(stream*100003+index)
            image=draw(r,index,name)
            # Quantized thumbnail alpha tests visible silhouettes at UI scale. RGB underneath
            # transparent texels and near-identical, low-amplitude grain cannot distinguish files.
            a=image.getchannel("A")
            thumb=np.asarray(a.resize((12,12),Image.Resampling.BOX))//32
            if thumb.max()<2 or thumb.tobytes() in signatures:
                raise ValueError(f"{name}{index} has empty or repeated artwork at UI scale")
            signatures.add(thumb.tobytes())
            preview=np.asarray(a.resize((8,12),Image.Resampling.BOX),dtype=float)
            previews.setdefault(bank,[]).append(preview)
            if name in ("Pendant","Shard"):
                ink=np.asarray(a)
                if ink[1:4,15:17].max()<64 or (name=="Pendant" and ink[59:61,15:17].max()<64):
                    raise ValueError(f"{name}{index} misses its physical tip or lip")
            if touch:
                masks.append("        "+contact_rows(np.asarray(a))+",")
            dest=MEDIA/bank/f"{name}{index:02}.tga"
            expected.add(dest)
            file=io.BytesIO()
            image.save(file,format="TGA")
            write(dest,file.getvalue(),check)
        if touch:
            masks.append("    },")
    write(ADDON/"PaletteMasks.lua",("\n".join(masks+["}",""])).encode("ascii"),check)
    if len(seen)!=9 or any(len(group)!=100 for group in seen.values()) or set(MEDIA.rglob("*.tga"))!=expected:
        raise ValueError("Expected exactly nine palettes of 100 distinct packaged sprites")
    for bank,prints in previews.items():
        for i,sample in enumerate(prints):
            # Compare absolute visible ink at a thumbnail size typical of an icicle.
            # Tiny palette shifts or isolated one-pixel edits would fail this check.
            for other in prints[:i]:
                if np.abs(sample-other).sum()<.055*(sample.sum()+other.sum()):
                    raise ValueError(f"{bank} has indistinguishable silhouettes at UI scale")
    print("Verified 900 visible sprites, the per-variant contact masks and nine complete palettes.")


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check",action="store_true",help="verify the packaged bytes without rewriting files")
    main(parser.parse_args().check)
