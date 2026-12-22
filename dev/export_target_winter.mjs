import {featherMotion} from './motion_edges.mjs'
import {saveMotion,release} from './motion_art.mjs'
const alternate=process.argv[2]==='--motion' && process.argv[3]
// Normal Forever C60 target. Fit on the named FrameTexture, never the outer
// Studio bounds or the player's portrait. All units in the master are local.
import assert from 'node:assert/strict'
import {readFileSync,writeFileSync} from 'node:fs'
import {createHash} from 'node:crypto'
import {over,pasteCell,pixels,randomStream,raster} from './atlas.mjs'
import {particles} from './particles.mjs'
import {bakePlate,frostedPlate} from './ice_plate.mjs'
import {connectSnow,fringe,lowerRim,rimFrost} from './ice_contact.mjs'
import {balanceSnow,winterCompiler,winterBindings} from './winter_layers.mjs'
import {snowStep,iceStep} from './unit_snow.mjs'

const dir='docs/art/TargetFrame-PortraitOn-C60/Winter/'
const out='Skycoat_Palettes/Media/Target/PortraitOnC60'
const read=file=>JSON.parse(readFileSync(file))
const master=read(dir+'master.json')
const {layers,rail,ring,plate,protected:zones}=master
const ref=read(dir+master.reference),studio=read(dir+master.measurement)
const region=id=>studio.regions.find(r=>r.id.endsWith('.'+id))
const anchor=region('FrameTexture')
assert.equal(master.profile,ref.layoutID)
assert.equal(ref.rendererAnchor.atlasFileID,8036209)
assert.equal(anchor.id,master.anchor)
assert.equal(anchor.resource,ref.rendererAnchor.atlas)
assert.deepEqual(anchor.pixelRange,ref.rendererAnchor.studioPixelRange)
assert.deepEqual(master.profileBoxUI,[ref.rendererAnchor.widthUI,ref.rendererAnchor.heightUI])
const original=ref.capture.original
assert.equal(createHash('sha256').update(readFileSync(dir+'../'+original.filename)).digest('hex'),original.sha256)
const {abs,min,max,hypot,sin,cos,floor,round}=Math
const [cx,cy]=ring.center
const [lx,ly,lr]=zones.level
const clamp=n=>max(0,min(1,n))
const mix=(a,b,t)=>a+(b-a)*t
function measured(name) {
    const r=region(name).localUI,a=anchor.localUI
    return [r.left-a.left,r.top-a.top,r.right-a.left,r.bottom-a.top].map(v=>round(v*100)/100)
}
assert.deepEqual(measured('Portrait.mask1'),[cx-28.5,cy-28.5,cx+28.5,cy+28.5])
assert.deepEqual(measured('LevelBackgroundCircle'),[lx-19.5,ly-19.5,lx+19.5,ly+19.5])
assert.deepEqual(measured('Name'),[5,14,122,26])
assert.deepEqual(measured('TempMaxHealthLossTexture.statusBar'),[2,28,128,43])
const keep=[zones.name,zones.health,zones.resource]
function points(image,spec,visit) {
    const [left,top,w,h]=spec.box
    const sx=w/image.width,sy=h/image.height,margin=hypot(sx,sy)*.72
    pixels(image,(i,j,k)=>{
        const x=left+(i+.5)*sx,y=top+(j+.5)*sy
        const r=hypot(x-cx,y-cy)
        const blocked=r<=zones.portrait[2]+margin || hypot(x-lx,y-ly)<=lr+margin ||
            keep.some(([l,t,right,b])=>x>=l-margin && x<=right+margin && y>=t-margin && y<=b+margin)
        visit(x,y,k,r,blocked,!i || !j || i===image.width-1 || j===image.height-1)
    })
}
const brushes=read('dev/particle_brushes.json')
const fit=process.argv.includes('--fit')
const {plane,safe,source,files,save,exportMaterial}=winterCompiler({dir,out,fit,master,points,fitPlanes,brushes})
const bottom=lowerRim(cx,cy,ring.contact,rail.bottom)
const longIce=fringe(bottom,master.iceBanks,master.icicles,{deep:true})
const shortIce=fringe(bottom,master.iceBanks,master.compactIcicles,{deep:true})

function fitPlanes(id,spec,motif) {
    const full=raster(spec.size),mask=raster(spec.size)
    const random=randomStream(28519)
    points(full,spec,(x,y,k,r,blocked,border)=>{
        if(blocked || border) return
        const angle=Math.atan2(x-cx,cy-y)*180/Math.PI
        const grain=random(),wave=.43*sin(.63*x+.56*y)+.35*sin(.24*x-.39*y)+.21*cos(1.42*x+.3*y)
        const rim=r-ring.contact
        const horizontal=x>=rail.left && x<rail.right
        const vertical=y>=rail.top && y<=rail.bottom
        // On the upper arc frost clings to the metal inside the snow contact.
        const rimInset=id==='I01'?1.65*clamp((cy-y)/16):0
        const distance=min(abs(rim+rimInset),horizontal?min(abs(y-rail.top),abs(y-rail.bottom)):Infinity,
            vertical?abs(x-rail.left):Infinity)
        let threshold=1
        function paint(u,v,alpha,delay) {
            const j=4*(floor(u)+source.width*floor(v))
            const a=source.bytes[j+3]*clamp(alpha)/255
            if(a<.03) return
            over(full.bytes,k,source.bytes[j],source.bytes[j+1],source.bytes[j+2],a)
            threshold=min(threshold,delay)
        }
        function drift(banks,coord,d,arc=false) {
            for(const [a,b,depth,u0,u1,start] of banks) {
                const t=(coord-a)/(b-a)
                if(t<=0 || t>=1) continue
                const edge=clamp(min(t,1-t)*9)
                // Feather the new crests into the bevel before the name cutout.
                const profile=arc && motif.arcFade
                    ? (.18+.82*clamp(min(coord-a,b-coord)/motif.arcFade))*(.2+.8*clamp((coord+66)/33))
                    : .55+.45*edge
                const v=.75-(d-.48*wave)/(depth*profile)
                if(v<0 || v>1) continue
                paint(mix(u0,u1,t),mix(87,264,v),edge,start+abs(v-.72)*1.12+.09*(1-edge))
            }
        }
        if(id==='S02') {
            drift(motif.banks,x,rail.top-y)
            drift(motif.arcs,angle,rim,true)
            // The rolled end of the upper ledge follows the bevel at left.
            const [root,start,end,radius,u0,u1]=motif.corner
            if(y>start && y<end && x<5) {
                const d=(y-start)/(end-start),u=abs(x-root)/(radius-(radius-.8)*d)
                if(u<1) paint(mix(u0,u1,d),108+144*u,clamp((1-d)*4)*(1-u*u),.1+.57*d+.1*u)
            }
        } else if(id==='S03') {
            if(y>58.3 && x<137) return
            const t=clamp(1-abs(x-124)/22)+clamp(1-abs(x-9)/20)
            const d=y-rail.bottom
            if(x>1 && x<137 && abs(d)<1.5+2.6*t+.6*wave) {
                const depth=3.1+6*t
                paint(55+8.5*x,210+d*143/depth,clamp(.24+.87*t+.38*wave),.05+abs(d)/depth*1.7)
            }
            if(angle>132 && angle<180 && abs(rim)<3.8) {
                paint(82+20*(angle-132),203+18*rim,clamp((angle-132)/9)*clamp((180-angle)/10),.12+.17*abs(rim))
            }
        } else if(id==='I03') {
            longIce(x,y,paint)
        } else if(id==='I03Compact') {
            const {auraRight,auraTop,secondaryTop}=master.compactLimits
            if(y<(x<auraRight?auraTop:secondaryTop)) shortIce(x,y,paint)
        } else {
            const glint=clamp(.44+.37*wave+.34*cos(.52*x-.56*y))
            if(id==='I01') {
                const corner=max(1-abs(x-6)/21,1-abs(x-131)/22,.73-abs(x-174)/27,0)
                over(full.bytes,k,...rimFrost(x,y,distance,corner,grain))
            } else {
                const frozen=id==='I02'
                const a=clamp(1.3-distance/(1.94+.5*wave))
                if(frozen) over(full.bytes,k,66+122*glint,137+90*glint,200+49*glint,a*.75)
                else over(full.bytes,k,27,105,159,a*(.35+.37*glint))
                over(full.bytes,k,221,248,255,clamp(1-abs(distance-.92-.24*wave)*3.1)*glint*.93)
            }
            threshold=.04+.19*distance+.28*(1-glint)
        }
        const alpha=full.bytes[k+3]
        if(!alpha) return
        const delay=threshold+.08*(grain-.5)
        const wet=clamp(.5+.32*sin(.29*x+.4*y)+.19*cos(.48*x-.21*y)+.13*wave)
        mask.bytes.set([round(236*clamp(delay)),round(236*clamp(delay+(spec.thaw?.36:.16)*wet)),round(255*wet),alpha],k)
    })
    if(spec.class==='snow') balanceSnow(mask)
    if(id==='S03') connectSnow(mask)
    return {full,mask}
}

function exportLoop(id,spec,variant) {
    const [cols,rows,frames,period]=spec.loop,[w,h]=spec.size
    const atlas=raster([w*cols,h*rows])
    let emitters=spec.emitters
    if(spec.sources) emitters=spec.sources.map(([x,at])=>({
        brush:'water',path:[x,bottom(x)],at,count:1,radius:[.93,1.31],slide:.28,life:1.28,gravity:82
    }))
    const draw=emitters && particles({...spec,emitters},brushes,period)
    const random=randomStream(spec.seed)
    const stream=Array.from({length:94},(_,i)=>[random(),-10+random()*31,i<8?13+random()*26:2+6*random(),random()])
    for(let n=0;n<frames;n++) {
        const cell=raster(spec.size)
        if(draw) draw(cell,n*period/frames)
        else {
            // Cold powder rides the rail toward the higher portrait crown.
            assert.equal(id,'W02')
            for(const [start,y0,length,light] of stream) {
                const p=(n/frames+start)%1
                const x=w*p,y=26+y0-16*p+2.8*sin(10*p+4*light)
                for(let i=max(1,floor(x-length));i<min(w-1,x+length);i++) {
                    for(let j=max(1,floor(y-6));j<min(h-1,y+6);j++) {
                        const u=(i-x)/length,v=(j-y+.075*(i-x))/(length>12?1.9:.62)
                        over(cell.bytes,4*(j*w+i),211,235,255,(length>12?.24:.68)*clamp(1-u*u-v*v)*light*clamp(7*min(p,1-p)))
                    }
                }
            }
        }
        points(cell,spec,(x,y,k,r,blocked,border)=>{
            if(blocked || border) cell.bytes.fill(0,k,k+4)
        })
        safe(cell,spec)
        pasteCell(atlas,cell,cols,n)
    }
    featherMotion(atlas,cols,rows,spec.class==='meltwater'?'fall':'particle')
    if(variant) saveMotion('Target/PortraitOnC60',id,variant,atlas)
    else save(id,atlas)
}
if(alternate) {
    for(const [id,spec] of Object.entries(layers)) if(spec.class===alternate){
        for(let v=2;v<=(alternate==='icechips'?5:6);v++) exportLoop(id,release(spec,v,spec.loop[3]),v)
    }
    process.exit(0)
}
const motifs=[master,...master.alternatives.map(name=>read(dir+name))]
for(const [id,spec] of Object.entries(layers)) {
    if(id==='S02') spec.paintStep=(...args)=>snowStep(...args,true)
    if(id==='S03') spec.paintStep=snowStep
    if(id==='I01' || id==='I02' || id==='I03') spec.paintStep=iceStep
    if(spec.loop) exportLoop(id,spec)
    else if(id==='S02') {
        for(const motif of motifs) motif.offset=exportMaterial(id,spec,motif)
    }
    else exportMaterial(id,spec)
    if(id==='I03') exportMaterial('I03Compact',spec)
}

// Exposed vertical end of the rail, well to the left of the portrait.
const [left,top,width,height]=plate.box
const pitch=width/plate.size[0]
assert.equal(pitch,height/plate.size[1])
const centerAt=()=> (rail.left-left)/pitch
const seamAt=j=>centerAt()-3.4+.62*sin(.71*j)+.36*cos(1.53*j)
const intact=plane('Intact',plate.size,()=>{
    const image=raster(plate.size)
    points(image,plate,(x,y,k)=>{
        const t=(y-16)/28
        if(t<=0 || t>=1) return
        const taper=clamp(min(t,1-t)*6)
        const outside=1.3-taper*(5.3+.68*cos(1.38*y)+.51*sin(.66*y))
        const inside=3.26+.2*cos(1.7*y)
        if(x<outside || x>inside) return
        frostedPlate(image.bytes,k,x-outside,inside-x,t)
    })
    return image
})
const cut=plane('Cut',plate.size,()=>{
    const image=raster(plate.size)
    pixels(image,(i,j,k)=>{
        if(!intact.bytes[k+3]) return
        const d=seamAt(j+.5)-i-.5
        over(image.bytes,k,d>0?255:0,round(255*clamp(1.3-abs(d))),round(255*clamp(1.2-abs(d-1.5))),1)
    })
    return image
})
const path=bakePlate({plate,intact,cut,plane,save,safe,seamAt,centerAt})
writeFileSync(dir+'I05-path-ui.json',JSON.stringify(path)+'\n')
writeFileSync('Skycoat_Palettes/TargetWinterData.lua',[
    '-- Generated by dev/export_target_winter.mjs from the Forever C60 reference.',
    'local _, palette = ...',
    'palette.targetWinter = {',
    '    profile="'+master.profile+'",',
    '    snowCoverSalt='+master.snowCoverSalt+',',
    '    foot={'+master.foot.map(id=>'["'+id+'"]=true').join(',')+'},',
    ...winterBindings({master,allLayers:layers,motifs}),'}',''
].join('\n'))
console.log(files.size+' TargetFrame C60 textures. Matched Studio anchor, protected content and checked all moving cells.')
