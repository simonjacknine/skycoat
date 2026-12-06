"""Original sprites for the free space just outside a native WoW frame.
All textures use the lower edge as their point of contact with the frame.
"""
from pathlib import Path
import math
import random
import numpy as np
from PIL import Image, ImageDraw

out=Path(__file__).resolve().parents[1]/"Skycoat"/"Media"
out.mkdir(exist_ok=True)
def grid(w,h):
    y,x=np.mgrid[0:h,0:w]
    return (x+.5)/w,(y+.5)/h
def smooth(x):
    t=np.clip(x,0,1)
    return t*t*(3-2*t)
def rgba(name,rgb,alpha,w,h):
    rgb=np.broadcast_to(np.asarray(rgb),(*alpha.shape,3))
    arr=np.uint8(np.clip(np.dstack((rgb,alpha*255)),0,255))
    Image.fromarray(arr).resize((w,h),Image.Resampling.LANCZOS).save(out/(name+".tga"))

for v in range(1,4):
    rng=np.random.default_rng(815+v*331)
    x,y=grid(512,128)
    profile=np.zeros(x.shape)
    centers=([.16,.33,.52,.79],[.14,.36,.66,.82],[.14,.43,.70,.87])[v-1]
    for j,c in enumerate(centers):
        spread=rng.uniform(.09,.17)
        summit=np.exp(-np.power(np.abs((x-c)/spread),rng.uniform(1.7,2.7)))
        profile=np.maximum(profile,rng.uniform(.34,.77)*summit)
    noise=(.029*np.sin(x*46+v)+.016*np.sin(x*121-v)+.014*np.cos(x*238))*np.minimum(1,profile*6)
    top=.955-profile-noise
    foot=.955+.015*np.sin(32*x+v)
    fill=smooth((y-top)*75)*smooth((foot-y)*82)*smooth((x-.017)*24)*smooth((.984-x)*24)
    seams=(.42,.68) if v!=2 else (.27,.56,.77)
    ribs=np.zeros_like(x)
    for k,c in enumerate(seams):
        line=c+.016*np.sin(4*y+k)
        ribs=np.maximum(ribs,np.exp(-((x-line)/(.018+.013*(1-y)))**2))
    sky=smooth((foot-y)/np.maximum(.001,foot-top))
    grains=rng.normal(0,5.1,x.shape)
    rgb=np.stack((121+119*sky,158+90*sky,185+69*sky),axis=-1)
    rgb+=(grains+8*np.exp(-((y-top-.014)/.016)**2))[...,None]
    rgba("OverBank"+str(v),rgb,fill*(1-ribs),128,32)
    rgba("OverBridge"+str(v),np.minimum(255,rgb+5),fill*ribs,128,32)

    # Snow crystals grow from a contact point. Branch tips thin outwards and
    # alternate between blue shadow and silver so a crystal reads at icon scale.
    S=192; im=Image.new("RGBA",(S,S));d=ImageDraw.Draw(im);rr=random.Random(3017+v)
    def p(x,y):return round(S*x),round(S*y)
    for k in range(v+3):
        cx=rr.uniform(.16,.84);cy=.96; length=rr.uniform(.38,.82)
        a=rr.uniform(-1.96,-1.15);vx,vy=math.cos(a),math.sin(a)
        end=(cx+vx*length,cy+vy*length)
        d.line((p(cx,cy),p(*end)),fill=(93,148,185,208),width=5)
        d.line((p(cx,cy),p(*end)),fill=(218,242,251,246),width=2)
        for t in (.26,.47,.68,.83):
            for side in (-1,1):
                bx,by=cx+vx*t*length,cy+vy*t*length; arm=(1-t)*length*.41
                ex=bx+math.cos(a+side*.88)*arm;ey=by+math.sin(a+side*.88)*arm
                d.line((p(bx,by),p(ex,ey)),fill=(178,223,243,235),width=3)
                for q in (.48,.78):
                    sx,sy=bx+(ex-bx)*q,by+(ey-by)*q
                    d.line((p(sx,sy),p(sx+vx*arm*.24,sy+vy*arm*.24)),fill=(235,248,255,210),width=2)
    im.resize((64,64),Image.Resampling.LANCZOS).save(out/("OverRime"+str(v)+".tga"))
    im=Image.new("RGBA",(S,S)); d=ImageDraw.Draw(im)
    for k in range(6):
        a=k*math.pi/3+.18*v
        vx,vy=math.cos(a),math.sin(a);length=.37+.02*v
        d.line([p(.5,.5),p(.5+vx*length,.5+vy*length)],fill=(219,238,251,247),width=6)
        for t in (.45,.69):
            for side in (-1,1):
                bx,by=.5+vx*t*length,.5+vy*t*length
                d.line([p(bx,by),p(bx+.13*math.cos(a+side*.90),by+.13*math.sin(a+side*.90))],
                       fill=(188,217,243,234),width=4)
    d.ellipse((p(.43,.43),p(.57,.57)),fill=(247,251,255,255))
    im.resize((32,32),Image.Resampling.LANCZOS).save(out/("OverFlake"+str(v)+".tga"))

x,y=grid(192,256)
bulb=np.exp(-((y-.33)/.24)**2)
neck=.055+.32*bulb+.035*y
cx=.50+.082*np.sin(3.1*y)
dist=np.abs(x-cx)/neck
body=smooth((1-dist)*14)*smooth((y-.045)*13)*smooth((.99-y)*30)
edge=smooth((dist-.59)*2.5)
refl=np.exp(-((x-(cx-.13))/.055)**2-((y-.29)/.14)**2)
lower=np.exp(-((x-cx-.10)/.17)**2-((y-.14)/.05)**2)
rgb=np.stack((38+85*edge+165*refl+92*lower,77+93*edge+139*refl+75*lower,
              103+97*edge+111*refl+59*lower),axis=-1)
# A narrow meniscus leads back to the metal. Its length becomes the visual cue for dripping.
rgba("OverDrop",rgb,body*(.69+.25*edge+.09*refl),32,64)
x,y=grid(192,96)
rad=np.sqrt(((x-.50)/.43)**2+((y-.58)/.36)**2)
rim=np.exp(-((rad-.84)/.11)**2)
spec=np.exp(-((x-.37)/.10)**2-((y-.42)/.10)**2)
rgb=np.stack((36+112*rim+190*spec,70+117*rim+165*spec,94+110*rim+146*spec),axis=-1)
rgba("OverBead",rgb,smooth((1-rad)*11)*(.73+.20*rim+.07*spec),64,32)
x,y=grid(384,96)
mist=np.zeros_like(x)
rng=np.random.default_rng(67)
for i in range(22):
    u=rng.uniform(.06,.94);v=rng.uniform(.47,.80);dx=rng.uniform(.075,.21);dy=rng.uniform(.10,.29)
    bend=.11*np.sin(11*x+i)
    mist+=rng.uniform(.10,.23)*np.exp(-((x-u)/dx)**2-((y-v+bend)/dy)**2)
rgba("OverMist",(231,238,244),np.minimum(.82,mist)*smooth(x*12)*smooth((1-x)*12)*smooth(y*8)*smooth((1-y)*9),128,32)
x,y=grid(256,96)
veil=np.exp(-((x-.50)/.38)**2)*np.exp(-((y-.74)/.17)**2)
hair=np.exp(-((x-.50)/.27)**2)*np.exp(-((y-.81)/.042)**2)
rgba("OverRim",(255,255,255),np.minimum(1,.34*veil+.74*hair),128,32)
x,y=grid(192,128)
halo=.28*np.exp(-((x-.5)/.19)**2-((y-.59)/.32)**2)
star=.91*np.exp(-abs(x-.5)*8-abs(y-.62)*33)+.67*np.exp(-abs(x-.5)*59-abs(y-.62)*9)
rgba("OverGlint",(255,253,241),np.minimum(1,halo+star)*smooth((1-y)*13),64,32)
x,y=grid(256,96)
rng=np.random.default_rng(1109)
grain=np.zeros_like(x)
for i in range(160):
    u=rng.uniform(.045,.955);v=np.clip(rng.normal(.77,.15),.14,.94);r=rng.uniform(.002,.013)
    grain+=rng.uniform(.25,.97)*np.exp(-((x-u)/(r*1.6))**2-((y-v)/(3.5*r))**2)
rgba("OverGrain",(227,177,106),np.minimum(1,grain+.10*np.exp(-((x-.50)/.29)**2-((y-.81)/.108)**2)),128,32)
