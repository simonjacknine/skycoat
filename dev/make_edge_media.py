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
    # Wind-packed snow has broad, overlapping lobes. Use correlated relief
    # at three scales so soft blue hollows survive downsampling to HUD size.
    def relief(cols,rows):
        field=Image.fromarray(rng.normal(size=(rows,cols)).astype("float32"))
        return np.asarray(field.resize((512,128),Image.Resampling.BICUBIC))

    lobes=Image.fromarray(rng.uniform(.25,.55,(1,8)).astype("float32"))
    ridge=np.asarray(lobes.resize((512,1),Image.Resampling.BICUBIC))[0].copy()
    ridge+=.15*np.exp(-((x[0]-(.23+.14*v))/.23)**2)
    feather=smooth(x/.15)*smooth((1-x)/.18)
    hills=relief(14,5)
    grains=relief(85,26)
    top=.955-feather*(ridge+.045*hills[25]+.018*grains[24])
    foot=.964+.016*hills[-12]
    fill=smooth((y-top)*55)*smooth((foot-y)*62)*smooth(x*48)*smooth((1-x)*48)
    depth=np.clip((y-top)/np.maximum(.025,foot-top),0,1)
    shade=.73*smooth((depth+.16*hills+.065*grains-.10)/.92)
    rgb=np.stack((241-107*shade,245-97*shade,254-64*shade),axis=-1)
    rgb+=(5.2*hills+8.8*grains+4.5*(grains-np.roll(grains,3,axis=0))+rng.normal(0,3.8,x.shape))[...,None]
    # The companion texture fills shallow seams as the powder consolidates.
    seam=.50*np.exp(-((x-(.32+.09*v+.025*hills))/.068)**2)
    rgba("OverBank"+str(v),rgb,fill*(1-seam),128,32)
    rgba("OverBridge"+str(v),np.minimum(255,rgb+3),fill*seam,128,32)

    # Front of the same cap: scattered loose grains and an uneven shadow
    # beneath several rounded lobes, all following the upper bank's seed.
    reach=feather*(.23+.40*smooth((ridge-.22)*3)+.09*hills[43])
    for center,spread in zip(rng.uniform(.14,.86,3),rng.uniform(.035,.09,3)):
        reach+=.25*np.exp(-((x[0]-center)/spread)**2)
    reach=np.clip(reach+.026*grains,.03,.92)
    edge=reach-y
    fringe=smooth((y+.025*hills+.016*grains)/.22)
    body=smooth(edge*32)*smooth(x*18)*smooth((1-x)*18)*fringe
    roundness=smooth(edge*7+.06*hills)
    shade=smooth(y/(reach+.03))*(1-.45*roundness)
    join=smooth(y/.34)
    lip=np.stack((177+51*join-82*shade,189+45*join-72*shade,211+37*join-49*shade),axis=-1)
    lip+=(6*hills+7*grains)[...,None]
    shadow=.28*smooth((edge+.095)*14)*(1-body)*feather*fringe
    opacity=body+shadow
    rgb=(lip*body[...,None]+np.array([49,59,80])*shadow[...,None])/np.maximum(.001,opacity[...,None])
    rgba("SnowLip"+str(v),rgb,opacity,128,32)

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
