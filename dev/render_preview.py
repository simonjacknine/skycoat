"""Render Skycoat's actual Lua texture calls over a local Forever UI fixture.

python dev/render_preview.py weather|layouts|loop|thaw|contour|still
Original UI sheets are a development-time reference. They are never packaged.
"""
from functools import lru_cache
from fractions import Fraction
from pathlib import Path
import argparse
import math
import subprocess
import tempfile

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
from lupa.lua51 import LuaRuntime
from preview_art import ART_DIR, TERRAIN_PATH, draw_module, native_trim_alpha

ROOT=Path(__file__).resolve().parents[1]
MEDIA=ROOT/"Skycoat"/"Media"
KEYS=("player","target","minimap","tracker","actionbar")
MOVIES={"weather":(96,.10,"Skycoat-Wetterstudie.gif"),"layouts":(72,.10,"Skycoat-Rahmenlayouts.gif"),
        "loop":(5,.05,"Skycoat-Regenloop.gif"),"thaw":(48,.10,"Skycoat-Schmelze.gif"),
        "contour":(84,.08,"Skycoat-Kantenwetter.gif")}
W,H,FOOT=960,403,132
CONTOUR_SIZE=(1280,720)
# Destination, size in untouched HUD pixels, integer magnification, caption.
CONTOUR_PANELS={
    "minimap":((970,49),(100,218),3,"MINIMAP · WESTBOGEN"),
    "actionbar":((460,427),(162,92),3,"AKTIONSLEISTE · LINKE ECKE"),
    "outlet":((25,555),(66,22),6,"UNTERKANTE DER ERSTEN TASTE"),
}
CONTOUR_STAGES=(
    (10,"Raureif auf Metall","In kalter Luft wachsen auf der trockenen Fassung\nfeine Reifkristalle."),
    (30,"Schnee am Kartenring","Flocken setzen sich am oberen Bogen ab. Kleine\nSchneestücke rutschen an der Rundung hinunter."),
    (42,"Schmelzwasser am Ring","Die Sonne erreicht die Schneekante. Wasser läuft\nden Bogen hinunter."),
    (56,"Regen an der Leiste","Tropfen biegen um die linke Ecke. Unter der\nersten Taste wächst eine Pfütze."),
    (72,"Die Pfütze gefriert","Die Pfütze unter Taste 1 gefriert. Ihr Umriss\nbleibt im Eis erkennbar."),
    (84,"Die Eiskante taut","Die Sonne taut das Eis unter der ersten Taste.\nEinzelne Tropfen lösen sich wieder vom Rand."),
)
def font(font_name,size):
    return ImageFont.truetype(font_name,size)
serif=font("/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf",22)
sans=font("/usr/share/fonts/truetype/open-sans/OpenSans-Regular.ttf",14)
label_font=font("/usr/share/fonts/truetype/open-sans/OpenSans-Semibold.ttf",12)
small=font("/usr/share/fonts/truetype/open-sans/OpenSans-Regular.ttf",11)
contour_title=font("/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf",27)
contour_copy=font("/usr/share/fonts/truetype/open-sans/OpenSans-Regular.ttf",16)
gold=(219,190,135); milk=(242,237,221); grey=(172,185,180)
TEX={p.stem:Image.open(p).convert("RGBA") for p in MEDIA.glob("*.tga")}

def rect(table):return tuple(float(table[i]) for i in range(1,5))
def boxes(rows):return tuple(rect(rows[i]) for i in range(1,len(rows)+1))
def integer(box):return tuple(round(v) for v in box)

@lru_cache(maxsize=1)
def world():
    # A quiet, fixed scene behind the HUD makes projections and residue visible.
    terrain=Image.open(TERRAIN_PATH).convert("RGB")
    tw,th=terrain.size
    terrain=terrain.crop((tw*.06,th*.15,tw*.93,th*.67)).resize((W,H),Image.Resampling.BICUBIC)
    terrain=terrain.filter(ImageFilter.GaussianBlur(6))
    y,x=np.mgrid[0:H,0:W]
    shade=.17+.10*np.exp(-((x-260)/650)**2-((y-162)/350)**2)
    a=np.asarray(terrain,dtype=np.float32)*shade[...,None]+np.array([12,20,24])
    return np.uint8(np.clip(a,0,255))

def module_info(p,key):
    result=p.art(key)
    if result is None:return
    bounds,values=result
    b=list(rect(bounds)); a=rect(values.art)
    if key=="tracker":b[3]+=48*(a[2]-a[0])/300
    border=integer(b)
    def local(q):return tuple(round(v-border[i%2],2) for i,v in enumerate(q))
    data={}
    if key in ("player","target"):
        data.update(art=local(a),native_size=(values.nativeWidth,values.nativeHeight))
        if values.nameBox is not None:
            data["name_box"]=local(rect(values.nameBox))
        if key=='target' and (values.atlas or '').lower()=='ui-hud-unitframe-target-rare-portraiton':
            data['frame_art']='target-rare'
    if key=="tracker":data.update(header=local(a),quests=[("Wölfe an der Grenze","3/8 Zähes Wolfsfleisch")])
    if key=="actionbar":
        data.update(border=local(a),buttons=[local(r) for r in boxes(values.rects)],endcaps=[local(r) for r in boxes(values.caps)])
        if values.pager is not None:data["pager"]=local(rect(values.pager))
    return border,a,data

@lru_cache(maxsize=72)
def pattern(key,w,h,data_key):
    d=dict(data_key)
    return draw_module(key,w,h,d)
def freeze(data):
    return tuple((k,tuple(v) if isinstance(v,list) else v) for k,v in sorted(data.items()))
def native_snapshot(p):
    infos={k:info for k in KEYS if (info:=module_info(p,k)) is not None}
    tag=tuple((k,r,tuple(round(x,2) for x in a),freeze(d)) for k,(r,a,d) in infos.items())
    return infos,tag

class Native:
    def __init__(self,infos):
        self.infos=infos
        self.fg=Image.new("RGBA",(W,H)); self.protected=Image.new("L",(W,H))
        self.inks={}
        self.contacts={}
        for key,(r,a,data) in infos.items():
            w,h=r[2]-r[0],r[3]-r[1]
            im,prot=pattern(key,w,h,freeze(data))
            self.fg.alpha_composite(im,(r[0],r[1]))
            masked=Image.new("L",(W,H));masked.paste(prot,(r[0],r[1]));self.protected=ImageChops.lighter(self.protected,masked)
            if key in ("minimap","tracker"):
                x,y,xr,yb=integer(a); ww,hh=xr-x,yb-y
                if key=="minimap":
                    # The compass atlas contains the ring, the disk belongs to the map widget.
                    sheet=Image.open(ART_DIR / "map.png").convert("RGBA").crop((2,35,432,487))
                    spatial=TEX["MapMask"]
                else:
                    sheet=Image.open(ART_DIR / "quest.png").convert("RGBA").crop((10,166,290,196))
                    spatial=TEX["HeaderMask"]
                mask=np.asarray(sheet.getchannel("A").resize((ww,hh),Image.Resampling.BILINEAR),dtype="f")
                mask*=np.asarray(spatial.getchannel("A").resize((ww,hh),Image.Resampling.BILINEAR),dtype="f")/(255*255)
                yy,xx=np.nonzero(mask>0)
                valid=(x+xx>=0)&(x+xx<W)&(y+yy>=0)&(y+yy<H)
                self.inks[key]=(xx[valid]+x,yy[valid]+y,mask[yy[valid],xx[valid]])
        self.protected=np.asarray(self.protected)>0
        self.empty=np.asarray(self.fg.getchannel("A"))<8
        self.base=self.foreground(Image.fromarray(world()))
    def foreground(self,im):
        im=im.convert("RGBA");im.alpha_composite(self.fg)
        return np.asarray(im.convert("RGB"))

    def contact_ink(self,key,atlas):
        tag=(key,atlas)
        if tag not in self.contacts:
            (x,y,right,bottom),_,data=self.infos[key]
            alpha=np.asarray(native_trim_alpha(key,atlas,right-x,bottom-y,data),dtype="f")/255
            yy,xx=np.nonzero(alpha>0)
            visible=(x+xx>=0)&(x+xx<W)&(y+yy>=0)&(y+yy<H)
            yy,xx=yy[visible],xx[visible]
            self.contacts[tag]=(x+xx,y+yy,alpha[yy,xx])
        return self.contacts[tag]

@lru_cache(maxsize=2400)
def patch(asset,w,h,angle,expand,flip,uv=()):
    if asset not in TEX:
        with Image.open(MEDIA/(asset+".tga")) as image:
            TEX[asset]=image.convert("RGBA")
    source=TEX[asset]
    box=None
    if uv:
        u0,u1,v0,v1=uv
        box=(min(u0,u1)*source.width,min(v0,v1)*source.height,
             max(u0,u1)*source.width,max(v0,v1)*source.height)
    if flip and not uv:
        source=source.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    im=source.resize((w,h),Image.Resampling.BILINEAR,box=box)
    if uv:
        if u1<u0: im=im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        if v1<v0: im=im.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    if angle:im=im.rotate(angle,Image.Resampling.BILINEAR,expand=expand)
    return np.asarray(im)

def instructions(blob):
    rows=[]
    for line in blob.splitlines():
        bits=line.split()
        rows.append((int(bits[1]),bits[0],int(bits[2]),*map(float,bits[3:])))
    rows.sort(key=lambda r:r[0])
    return rows

def shader(im,rows,outer,ink=None):
    if ink is not None:xx,yy,opacity=ink
    for _,asset,add,cx,cy,w,h,angle,alpha,red,green,blue,flip,*uv in rows:
        a=round(math.degrees(angle)*2)/2
        pix=patch(asset,max(1,round(w)),max(1,round(h)),a,outer,flip,tuple(uv))
        hh,ww=pix.shape[:2]
        x=round(cx-ww/2);y=round(cy-hh/2)
        tint=np.array([red,green,blue],dtype="f")
        if ink is None:
            x0,y0=max(0,x),max(0,y);x1,y1=min(W,x+ww),min(H,y+hh)
            if x1<=x0 or y1<=y0:continue
            rgba=pix[y0-y:y1-y,x0-x:x1-x]
            block=im[y0:y1,x0:x1]
            amount=(rgba[...,3]*(alpha/255))[...,None]
            color=rgba[...,:3]*tint
            if add:block[:]=np.minimum(255,block+color*amount)
            else:block[:]+=amount*(color-block)
        else:
            good=(xx>=x)&(xx<x+ww)&(yy>=y)&(yy<y+hh)
            if not np.any(good):continue
            xs,ys=xx[good],yy[good]
            rgba=pix[ys-y,xs-x]
            amount=(rgba[:,3]*(alpha/255)*opacity[good])[:,None]
            color=rgba[:,:3]*tint;block=im[ys,xs]
            im[ys,xs]=np.minimum(255,block+amount*color) if add else block+(color-block)*amount

class Capture:
    def __init__(self,kind):
        lua=LuaRuntime(unpack_returned_tuples=True)
        self.p=lua.execute('return dofile("dev/preview_scene.lua")')
        self.p.start(kind);self.kind=kind;self.native=None; self.tag=None
        self.outside={k:0 for k in KEYS}
        if kind=="contour":
            self.detail_boxes={key:route_crop(self.p,key,panel[1]) for key,panel in CONTOUR_PANELS.items()}
    def frame(self,t,update=False):
        if update and self.kind=="layouts":
            self.p.layout(t,self.kind)
        if self.native is None or update and self.kind=="layouts":
            infos,tag=native_snapshot(self.p)
            if tag!=self.tag:self.native=Native(infos);self.tag=tag
        n=self.native
        background=world().astype("f")
        rows={}
        for k in n.infos:
            rows[k]=instructions(self.p.regions(k,True))
            shader(background,rows[k],True)
        actual=n.foreground(Image.fromarray(np.uint8(np.round(background)))).astype("f")
        for k,ink in n.inks.items():
            shader(actual,instructions(self.p.regions(k,False)),False,ink)
        if self.p.contactMask is not None:
            for key in ('player','target','actionbar'):
                if key not in n.infos:
                    continue
                contact=instructions(self.p.regions(key,'contact'))
                if contact:
                    shader(actual,contact,True,n.contact_ink(key,self.p.contactMask(key)))
        pic=np.uint8(np.round(actual))
        diff=np.max(abs(pic.astype(np.int16)-n.base.astype(np.int16)),axis=2)
        if np.any(diff[n.protected]>1):
            yy,xx=np.where((diff>1)&n.protected)
            raise AssertionError(f"protected content at {self.kind}/{t:.2f}: {len(xx)} pixels, first {xx[0]},{yy[0]} diff {diff[yy[0],xx[0]]}")
        for k,rs in rows.items():
            if not rs:continue
            b=n.infos[k][1]
            lo=max(0,int(b[0]-27));hi=min(W,int(b[2]+28));top=max(0,int(b[1]-27));bt=min(H,int(b[3]+28))
            self.outside[k]=max(self.outside[k],int(((diff[top:bt,lo:hi]>7)&n.empty[top:bt,lo:hi]).sum()))
        return Image.fromarray(pic)

def route_crop(p,key,size):
    """Keep the contact, its outward projection and the receiving lip in frame."""
    stations,overhang=p.route("actionbar" if key=="outlet" else key,1)
    w,h=size
    if key=="outlet":
        endpoint=stations[len(stations)]
        x,y=round(endpoint[1]-w/2),round(endpoint[2]-6)
        assert 0<=x<=W-w and 0<=y<=H-h,"clipped outlet detail"
        return x,y,x+w,y+h
    samples=np.array([rect(stations[i]) for i in range(1,len(stations)+1)])
    contact=samples[:,:2]
    envelope=np.vstack((contact,contact+overhang*samples[:,2:]))
    low,high=envelope.min(axis=0),envelope.max(axis=0)
    # There is useful context on the button side of the left actionbar corner.
    # The west map detail shows the shoulder, compass interruption and low point.
    x=low[0]-7 if key=="actionbar" else (low[0]+high[0]-w)/2
    y=(low[1]+high[1]-h)/2
    x=max(0,min(W-w,round(x)))
    y=max(0,min(H-h,round(y)))
    assert np.all((contact>=(x+4,y+4))&(contact<=(x+w-4,y+h-4))),f"clipped {key} route"
    return x,y,x+w,y+h

def contour_board(frame,cap,t,total):
    """All enlargements use pixels of the same captured HUD texture pass."""
    im=Image.new("RGB",CONTOUR_SIZE,(18,26,28))
    im.paste(frame,(0,0))
    d=ImageDraw.Draw(im)
    rule=(72,83,77)
    d.line((0,H,W,H),fill=rule)
    d.line((W,0,W,CONTOUR_SIZE[1]),fill=rule)
    for key,((x,y),(w,h),scale,label) in CONTOUR_PANELS.items():
        zoom=frame.crop(cap.detail_boxes[key]).resize((w*scale,h*scale),Image.Resampling.NEAREST)
        im.paste(zoom,(x,y))
        d.rectangle((x-1,y-1,x+zoom.width,y+zoom.height),outline=rule)
        d.text((x,y-6),label,font=label_font,fill=gold,anchor="ls")
        d.text((x+zoom.width,y-6),f"{scale}×",font=label_font,fill=grey,anchor="rs")
    _,title,caption=next(stage for stage in CONTOUR_STAGES if t<stage[0])
    d.text((25,H+11),"KANTENWETTER · SIMULIERTE ANSICHT",font=label_font,fill=gold)
    d.text((24,H+34),title,font=contour_title,fill=milk)
    d.multiline_text((25,H+78),caption,font=contour_copy,fill=(207,216,207),spacing=5)
    stamp=f"{int(t)//60}:{int(t)%60:02d} / {total//60}:{total%60:02d}"
    d.text((422,H+24),stamp,font=sans,fill=milk,anchor="rs")
    d.text((25,H+303),"/skycoat kanten",font=small,fill=grey,anchor="ls")
    timeline_left,timeline_right,timeline_y=144,421,H+298
    span=timeline_right-timeline_left
    d.line((timeline_left,timeline_y,timeline_right,timeline_y),fill=(59,72,69),width=3)
    d.line((timeline_left,timeline_y,timeline_left+span*t/total,timeline_y),fill=gold,width=3)
    for end,_,_ in CONTOUR_STAGES[:-1]:
        marker=round(timeline_left+span*end/total)
        d.line((marker,timeline_y-3,marker,timeline_y+4),fill=(122,132,117))
    return im

def chapter(kind,t):
    if kind=="layouts":
        stages=[(11,"Eine Leiste mit zwölf Tasten","Schnee an fünf nativen Modulen.","actionbar","top"),
            (21,"Spieler und Ziel ändern ihre Größe","Die Ablagerungen folgen der jeweiligen Fassung.","player","top"),
            (38,"Die Leiste bricht auf zwei Reihen um","Die obere Reihe trägt die Schneekante.","actionbar","top"),
            (46,"Sechs Tasten untereinander","Frost sitzt jetzt auch an den langen Seiten.","actionbar","side"),
            (55,"Das Ziel verschwindet","Der Schnee am Spielerrahmen bleibt liegen.","player","top"),
            (60,"Das Ziel kehrt zurück","Seine Fassung übernimmt den laufenden Wetterzustand.","target","top"),
            (99,"Zurück zur breiten Leiste","Die gewohnten Tasten liegen wieder in einer Reihe.","actionbar","top")]
    elif kind=="loop":
        stages=[(99,"Regnerische Dämmerung und Mondnacht","Fünf Sekunden mit nasser Fassung.","player","bottom")]
    elif kind=="thaw":
        stages=[(12,"Schnee sammelt sich","Flocken landen in unregelmäßigen Gruppen.","player","top"),
            (22,"Erstes Licht auf dem Schnee","Die dünnen Brücken der Kruste brechen auf.","player","top"),
            (36,"Schmelzwasser tropft ab","Perlen lösen sich von der Unterkante.","actionbar","bottom"),
            (99,"Die Kanten trocknen","Die letzten nassen Stellen verlieren ihren Glanz.","player","top")]
    else:
        stages=[(12,"Regen in kupferner Dämmerung","Tropfen wachsen an der Unterkante und lösen sich.","player","bottom"),
            (28,"Von der Dämmerung in die Mondnacht","Der Regen lässt nach. Auf dem Metall bleibt Wasser.","target","bottom"),
            (46,"Schnee sammelt sich am Rahmen","Flocken setzen sich ab, geschützte Stellen werden zu kleinen Wehen.","player","top"),
            (57,"Die Sonne erreicht den Schnee","Zwischen den Kristallen glänzt die erste Feuchtigkeit.","player","top"),
            (70,"Schmelzwasser tropft ab","Die Schneekante bricht auf und trocknet langsam.","actionbar","bottom"),
            (81,"Nebel zieht über die Kanten","Einzelne Schwaden reichen in den freien Raum.","target","top"),
            (90,"Sand trifft auf die Leistenkante","An der Windseite prallen Körner ab. Im Windschatten wächst eine Wehe.","actionbar","windward"),
            (99,"Regen wäscht den Staub ab","Nasse Reflexe kehren mit der Dämmerung zurück.","player","bottom")]
    return next(s[1:] for s in stages if t<s[0])

def footer(frame,cap,t,total):
    if cap.kind=="contour":return contour_board(frame,cap,t,total)
    title,line,key,face=chapter(cap.kind,t)
    im=Image.new("RGB",(W,H+FOOT),(18,26,28));im.paste(frame,(0,0));d=ImageDraw.Draw(im)
    d.line((0,H,W,H),fill=(83,81,65))
    mode={"weather":"WETTERSTUDIE","layouts":"LAYOUTTEST","loop":"REGENLOOP","thaw":"SCHMELZE"}[cap.kind]
    d.text((24,H+13),mode+"   /   SIMULIERTE ANSICHT",font=label_font,fill=gold)
    d.text((24,H+37),title,font=serif,fill=milk)
    d.text((25,H+76),line,font=sans,fill=(197,208,199))
    if cap.kind=="loop":
        d.text((25,H+105),"5 Sekunden · Endlosschleife",font=small,fill=grey)
    else:
        d.text((25,H+105),f"{int(t)//60}:{int(t)%60:02d} / {int(total)//60}:{int(total)%60:02d}",font=small,fill=grey)
        d.line((103,H+114,505,H+114),fill=(55,67,65),width=2)
        d.line((103,H+114,103+402*t/total,H+114),fill=(192,161,111),width=2)
    left,top,right,bottom=cap.native.infos[key][1];cx=(left+right)*.5
    if key in ("player","target"):cx+=(.13 if key=="player" else -.14)*(right-left)
    middle_y=top+(bottom-top)*.15 if face=="top" else bottom-(bottom-top)*.10
    if face=="side":cx=right-2;middle_y=(top+bottom)*.5
    if face=="windward":
        side=1 if (cap.p.A.runtime.sim.windX or 0)>=0 else 2
        stations,_=cap.p.route("actionbar",side)
        shoulder=stations[1]
        cx,middle_y=shoulder[1],shoulder[2]-5
    cx=max(75,min(W-75,cx));middle_y=max(22,min(H-22,middle_y))
    zoom_box=(int(cx-75),int(middle_y-22),int(cx+75),int(middle_y+22))
    zoom=frame.crop(zoom_box).resize((300,88),Image.Resampling.NEAREST)
    names={"player":"Spieler","target":"Ziel","actionbar":"Aktionsleiste"}
    names2={"top":"Oberkante","bottom":"Unterkante","side":"Seite","windward":"Windseite"}
    d.text((634,H+7),f"{names[key]} · {names2[face]} · 2×",font=small,fill=grey)
    im.paste(zoom,(634,H+29));d.rectangle((633,H+28,934,H+117),outline=(67,80,74))
    return im

def still(out):
    cap=Capture("layouts")
    frame=cap.frame(0)
    base=Image.fromarray(cap.native.base)
    # Show the same five modules on both sides. The crops are pixel-aligned
    # to the same coordinates before and after the Lua draws its effects.
    canvas=Image.new("RGB",(1500,519),(19,27,29));d=ImageDraw.Draw(canvas)
    for i,(pic,title) in enumerate(zip((base,frame),("Ohne Skycoat","Schneefall bei Nacht"))):
        x=20+i*740
        d.text((x,15),title,font=serif,fill=milk)
        overview=pic.resize((720,302),Image.Resampling.LANCZOS)
        canvas.paste(overview,(x,55))
        for offset,label,bounds in ((0,"Spielerfassung · 2×",(120,42,289,88)),
                                    (370,"Hauptaktionsleiste · 2×",(448,294,617,340))):
            d.text((x+offset,376),label,font=sans,fill=grey)
            crop=pic.crop(bounds).resize((338,92),Image.Resampling.NEAREST)
            canvas.paste(crop,(x+offset,404))
    canvas.save(out/"Skycoat-Vergleich.png")

def run(kind,out,shots=False):
    sec,dt,filename=MOVIES[kind];cap=Capture(kind)
    if shots:
        times={"weather":[0,8,19,37,48,59,76,86],"layouts":[0,16,30,42,49,58,66],
               "thaw":[0,8,16,23,31,40,47],"loop":[0,.8,1.6,2.4,3.2,4,4.95],
               "contour":[0,8,16,27,34,40,48,55,59,63,69,75,82]}[kind]
        indices={round(t/dt) for t in times}
        thumb=(640,360) if kind=="contour" else (576,321)
        sheet=[]
        for i in range(1+max(indices)):
            t=round(i*dt,4)
            if i:cap.p.C.advance(dt)
            if i not in indices:continue
            fr=cap.frame(t,True);sheet.append(footer(fr,cap,t,sec).resize(thumb,Image.Resampling.LANCZOS))
        result=Image.new("RGB",(2*thumb[0],thumb[1]*math.ceil(len(sheet)/2)))
        for i,fr in enumerate(sheet):result.paste(fr,(i%2*thumb[0],i//2*thumb[1]))
        result.save(out/(kind+"-sichten.jpg"),quality=90)
        print(kind,cap.outside,flush=True)
        return
    with tempfile.TemporaryDirectory(prefix="skycoat-film-") as tmp:
        tmp=Path(tmp);movie=tmp/"capture.mkv";palette=tmp/"palette.png"
        base=["ffmpeg","-v","error","-nostdin","-y","-filter_threads","1","-threads","2"]
        width,height=CONTOUR_SIZE if kind=="contour" else (W,H+FOOT)
        fps=1/Fraction(str(dt))
        proc=subprocess.Popen(base+["-f","rawvideo","-pix_fmt","rgb24","-s",f"{width}x{height}",
            "-framerate",str(fps),"-i","pipe:0","-c:v","ffv1","-level","3","-threads","2",str(movie)],stdin=subprocess.PIPE)
        start=None
        try:
            for i in range(round(sec/dt)):
                t=round(i*dt,4)
                if i:cap.p.C.advance(dt)
                fr=cap.frame(t,True)
                if i==0:start=np.asarray(fr).copy()
                proc.stdin.write(footer(fr,cap,t,sec).tobytes())
        finally:
            proc.stdin.close()
            if proc.wait():raise RuntimeError("FFV1 capture failed")
        if kind=="loop":
            cap.p.C.advance(dt); end=np.asarray(cap.frame(sec))
            assert np.array_equal(start,end),"nonperiodic texture output"
        assert min(cap.outside.values())>6,cap.outside
        subprocess.run(base+["-i",str(movie),"-vf","palettegen=stats_mode=full:reserve_transparent=1","-frames:v","1","-threads","1",str(palette)],check=True)
        path=tmp/"encoded.gif"
        subprocess.run(base+["-i",str(movie),"-i",str(palette),"-filter_complex_threads","1","-lavfi",
            "paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle","-loop","0","-threads","1",str(path)],check=True)
        with Image.open(path) as gif:
            duration=0
            assert gif.n_frames==round(sec/dt),(gif.n_frames,sec,dt)
            for i in range(gif.n_frames):
                gif.seek(i)
                assert gif.info["duration"]==round(dt*1000),(i,gif.info["duration"],dt)
                duration+=gif.info["duration"]
            assert duration==round(sec*1000) and gif.info["loop"]==0,(duration,sec)
        import shutil
        shutil.copyfile(path,out/filename)
        print(kind,sec,"s",filename,"bytes",path.stat().st_size,"external pixel counts",cap.outside,flush=True)

if __name__=="__main__":
    args=argparse.ArgumentParser()
    args.add_argument("film",choices=[*MOVIES,"still"])
    args.add_argument("--out",type=Path,default=ROOT)
    args.add_argument("--shots",action="store_true")
    args=args.parse_args();args.out.mkdir(parents=True,exist_ok=True)
    still(args.out) if args.film=="still" else run(args.film,args.out,args.shots)
