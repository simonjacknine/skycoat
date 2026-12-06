"""Generate Skycoat's original alpha masks and material sprites. No client art is copied."""
from pathlib import Path
import math
import random
import numpy as np
from PIL import Image, ImageDraw

out = Path(__file__).resolve().parents[1] / "Skycoat" / "Media"
out.mkdir(exist_ok=True)

def white(name, alpha):
    a = Image.fromarray(np.uint8(np.clip(alpha, 0, 1)*255))
    im = Image.new("RGBA", a.size, "white")
    im.putalpha(a)
    im.save(out / (name+".tga"))

def ramp(x, a, b):
    t = np.clip((x-a)/(b-a), 0, 1)
    return t*t*(3-2*t)

def grid(w, h):
    y,x = np.mgrid[0:h, 0:w]
    return (x+.5)/w, (y+.5)/h

x,y = grid(512,512)
dx,dy = x-.5,(y-.512)*226/215
r = np.hypot(dx,dy)
deg = (np.degrees(np.arctan2(-dy,dx))+360)%360
# Keep the inner half clear after UI-scale minification. The outer renderer
# supplies the material height beyond the metal lip.
band = ramp(r,.4538,.4549)*(1-ramp(r,.4575,.4600))
# Sectors around compass points, the zoom controls and native indicator areas are blank.
sectors = np.zeros_like(r)
for a,b in [(11,77),(104,163),(200,257),(280,293)]:
    sectors = np.maximum(sectors,ramp(deg,a,a+3)*(1-ramp(deg,b-3,b)))
white("MapMask", band*sectors)
# The rotating pointer can occupy either signed bearing (UV orientation).
# Leave a generous notch at both positions, including between sampled bins.
bx,by = grid(96,96)
bearing = np.degrees(np.arctan2(-(by-.512)*226/215,bx-.5))
rows=[]
quadrant=np.floor((bearing%360)/90).astype(int)
for row in range(8):
    angle=max(0,row-1)*7.5
    dist=np.minimum(abs((bearing-angle+45)%90-45),abs((bearing+angle+45)%90-45))
    compass=1 if row==0 else ramp(dist,12,16)
    tiles=[]
    for opened in range(16):
        sectors=((opened>>quadrant)&1)*compass
        tile=Image.fromarray(np.uint8(sectors*255)).resize((64,64),Image.Resampling.BOX)
        tiles.append(np.asarray(tile)/255)
    rows.append(np.concatenate(tiles,axis=1))
white("CompassGuard",np.concatenate(rows,axis=0))
x,y = grid(512,64)
safe_x = ramp(x,.057,.076)*(1-ramp(x,.755,.775))
top = ramp(y,.023,.05)*(1-ramp(y,.145,.175))
bottom = ramp(y,.818,.85)*(1-ramp(y,.94,.967))
white("HeaderMask",safe_x*np.maximum(top,bottom))

x,y=grid(64,64)
for name,axis in [("East",x),("West",1-x),("North",1-y),("South",y)]:
    white("Light"+name,.08+.92*ramp(axis, .12,.91))
white("Haze", np.exp(-2.6*(((x-.5)/.52)**2+((y-.5)/.32)**2))*(.78+.22*np.cos(8*x-6*y)))
white("Gleam", np.clip(.77*np.exp(-((x-.5)/.21)**2-((y-.5)/.049)**2)+
                        .67*np.exp(-((x-.5)/.038)**2-((y-.5)/.20)**2),0,1))
white("Star",np.clip(np.exp(-np.hypot((x-.5)*8,(y-.5)*8)**1.4)*.50+
                     .68*np.exp(-abs(x-.5)*42-abs(y-.5)*7)+.62*np.exp(-abs(y-.5)*48-abs(x-.5)*7),0,1))
white("Trail", np.exp(-((y-.5)/.058)**2)*ramp(x,.07,.63)*(1-ramp(x,.79,.91))+
               .65*np.exp(-((x-.80)/.062)**2-((y-.49)/.077)**2))
S=192
def pt(x,y): return (round(S*x),round(S*y))
def sprite():
    im=Image.new("RGBA",(S,S))
    return im,ImageDraw.Draw(im)
def save(im,name):
    im.resize((64,64),Image.Resampling.LANCZOS).save(out/(name+".tga"))
def ellipse(d,x,y,rx,ry,c):
    d.ellipse((pt(x-rx,y-ry),pt(x+rx,y+ry)),fill=c)
for v in range(1,4):
    rng=random.Random(8291+9043*v)
    im,d=sprite()
    # Cristalline powder, broken crust, lee drift. Cooler shade beneath bright grains.
    ridges=[(.18,.31,.52,.70),(.18,.43,.70),(.20,.36,.48,.60,.71)][v-1]
    for j,cx in enumerate(ridges):
        ww=(.12+.05*rng.random())*(1.12 if v==2 else 1)
        cy=.51+.025*rng.random()
        contour=[]
        for k in range(19):
            u=k/18; h=(.058+.034*v)*math.sin(math.pi*u)**.58
            contour.append(pt(cx+(2*u-1)*ww,cy-h*(.67+.45*rng.random())))
        d.polygon([pt(cx-ww,cy+.025),*contour,pt(cx+ww,cy+.025)],fill=(152,187,209,221))
        d.line(contour,fill=(245,249,250,242),width=3)
    for k in range(150):
        cx=rng.uniform(.09,.88);cy=rng.gauss(.49,.043)
        if v==2 and (.33<cx<.39 or .59<cx<.65):continue
        z=rng.uniform(.002,.013)
        ellipse(d,cx,cy,z,z*.78,(219+rng.randrange(35),237,248,rng.randrange(85,240)))
    save(im,"Powder"+str(v))
    im,d=sprite()
    for k in range(66):
        cx=rng.uniform(.17,.79);cy=.50+.017*math.sin(12*cx+v)
        z=rng.uniform(.005,.028)
        ellipse(d,cx,cy+rng.uniform(-.016,.016),z*1.6,z,(222,236,240,rng.randrange(120,248)))
    save(im,"Crust"+str(v))
    im,d=sprite()
    for j in range(2+v):
        cx,cy=rng.uniform(.19,.81),rng.uniform(.43,.58)
        extent=rng.uniform(.065,.17)
        angle=rng.uniform(-.45,.45)
        for arm in range(6):
            a=angle+arm*math.pi/3;vx,vy=math.cos(a),math.sin(a)
            d.line([pt(cx,cy),pt(cx+vx*extent,cy+vy*extent)],fill=(184,222,242,230),width=3)
            for u in (.38,.68):
                for sign in (-1,1):
                    b=a+sign*.82
                    bx,by=cx+vx*u*extent,cy+vy*u*extent
                    d.line([pt(bx,by),pt(bx+.34*extent*math.cos(b),by+.34*extent*math.sin(b))],
                           fill=(222,246,251,218),width=2)
    save(im,"Ice"+str(v))
    im,d=sprite()
    for k in range(230):
        cx=rng.gauss(.35+.055*v,.16);cy=rng.gauss(.52,.06 if v!=3 else .095)
        radius=rng.uniform(.003,.019)
        shade=rng.randrange(155,244)
        ellipse(d,cx,cy,radius,radius*.7,(shade,int(shade*.77),int(shade*.49),rng.randrange(90,224)))
    save(im,"Silt"+str(v))
    im,d=sprite()
    for j in range(3+v):
        cx,cy=rng.uniform(.12,.87),rng.uniform(.44,.55)
        z=rng.uniform(.02,.066)
        ellipse(d,cx,cy,z,z*.82,(52,91,112,169))
        d.arc((pt(cx-z,cy-z*.82),pt(cx+z,cy+z*.82)),12,152,fill=(167,211,228,195),width=2)
        ellipse(d,cx-z*.27,cy-z*.32,z*.34,z*.23,(236,248,255,252))
    save(im,"Beads"+str(v))
