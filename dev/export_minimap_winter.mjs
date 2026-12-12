// Fixed north, native 253-unit ring only. --fit reconstructs the editable
// material planes. The normal export reads those planes without modifying them.
import assert from 'node:assert/strict'
import {readFileSync,writeFileSync} from 'node:fs'
import {createHash} from 'node:crypto'
import {over,pasteCell,pixels,randomStream,raster} from './atlas.mjs'
import {particles} from './particles.mjs'
import {bakePlate} from './ice_plate.mjs'
import {balanceSnow,winterCompiler,winterBindings} from './winter_layers.mjs'

const read=file=>JSON.parse(readFileSync(file))
const dir='docs/art/Minimap-Standardring/Winter/'
const out='Skycoat_Palettes/Media/Minimap/StandardRing'
const master=read(dir+'master.json')
const {layers,plate,ring,header,arcs,protected:zones}=master
const headerLayers=new Set(Object.values(header.layers))
const ref=read(dir+master.reference)
const studio=read(dir+master.measurement)
const region=id=>studio.regions.find(r=>r.id===id)
const compass=region('compass')
const bar=region('header'),label=region('zone').localUI
const near=(a,b)=>assert(Math.abs(a-b)<.001,a+' != '+b)
assert.equal(bar.resource,header.profile)
for(const [i,axis] of ['left','top'].entries()) {
    near(bar.localUI[axis]-compass.localUI[axis],header.offsetUI[i])
    const end=i===0?'right':'bottom'
    near(bar.localUI[end]-bar.localUI[axis],header.profileBoxUI[i])
    near(label[axis]-bar.localUI[axis],header.labelUI[i])
    near(label[end]-bar.localUI[axis],header.labelUI[i+2])
}
assert.equal(compass.resource,master.profile)
assert.equal(ref.rendererAnchor.region,master.anchor)
assert.deepEqual(compass.pixelRange,ref.rendererAnchor.studioPixelRange)
assert.deepEqual(region('mapViewport').pixelRange,ref.mapViewport.studioPixelRange)
assert.deepEqual(master.profileBoxUI,[ref.rendererAnchor.widthUI,ref.rendererAnchor.heightUI])
assert.deepEqual(zones.disc,[...ring.center,ref.mapViewport.widthUI/2])
assert.deepEqual(zones,read(dir+'../particles.json').protected)
const original=readFileSync(dir+'../'+ref.capture.original.filename)
assert.equal(createHash('sha256').update(original).digest('hex'),ref.capture.original.sha256)
const {min,max,sin,cos,hypot,abs,round,floor,sqrt}=Math
const [cx,cy]=ring.center
const clamp=n=>max(0,min(1,n))
const mix=(a,b,t)=>a+(b-a)*t
const baseY=x=>cy+sqrt(ring.contact**2-(x-cx)**2)
const fit=process.argv.includes('--fit')
const brushes=read('dev/particle_brushes.json')
const {plane,safe,source,files,save,exportMaterial}=winterCompiler({dir,out,fit,master,points,fitPlanes,brushes})
function points(image,spec,visit) {
    const [left,top,w,h]=spec.box
    const sx=w/image.width,sy=h/image.height
    const margin=hypot(sx,sy)
    const onBar=headerLayers.has(spec)
    const [dx,dy]=onBar?header.offsetUI:[0,0]
    const [x0,y0,x1,y1]=header.protectedUI
    pixels(image,(i,j,k)=>{
        const x=left+(i+.5)*sx,y=top+(j+.5)*sy
        const radius=hypot(x+dx-cx,y+dy-cy)
        const [l,t,r,b]=zones.north
        const blocked=radius<=zones.disc[2]+margin ||
            (x+dx>=l-margin && x+dx<=r+margin && y+dy>=t-margin && y+dy<=b+margin) ||
            (onBar && x>=x0 && x<=x1 && y>=y0 && y<=y1)
        const border=i===0||j===0||i===image.width-1||j===image.height-1
        visit(x,y,k,radius,blocked,border)
    })
}
// Sample a painted bank along a fixed polar arc. The ends taper independently,
// letting the two shoulders meet the base of the compass without covering it.
function fitPlanes(id,spec,motif) {
    const full=raster(spec.size),mask=raster(spec.size)
    const onBar=headerLayers.has(spec)
    const random=randomStream(37852)
    points(full,spec,(x,y,k,r,blocked,border)=>{
        if(blocked || border) return
        const angle=Math.atan2(x-cx,cy-y)*180/Math.PI
        const distance=r-ring.contact
        const grain=random()
        const frequency=x*.55+y*.43
        const wave=sin(.22*x-.18*y)+.45*sin(frequency)+.18*cos(x*1.35+.32*y)
        const shoulder=!onBar && y<38?clamp((abs(x-cx)-17)/12):1
        let threshold=1
        function pigment(u,v,alpha,delay) {
            const j=(floor(u)+source.width*floor(v))*4
            const a=source.bytes[j+3]*clamp(alpha)/255
            if(a<.03) return
            over(full.bytes,k,source.bytes[j],source.bytes[j+1],source.bytes[j+2],a)
            threshold=min(threshold,delay)
        }
        function needles(roots,contact) {
            for(const [root,width,length,start] of roots) {
                const u=(x-root)/width,v=(y-contact(root)+1.8)/length
                if(abs(u)>1.65||v<0||v>=1) continue
                pigment(622+65*u,694+228*v,clamp((1.65-abs(u))*2),.04+start+v*(.85-start))
            }
        }
        if(onBar) {
            const edge=clamp(min(x,152-x)/4)
            if(id==='HeaderS02') {
                for(const [a,b,base,depth,u0,u1,start] of motif.banks) {
                    if(x<=a || x>=b) continue
                    const taper=clamp(min(x-a,b-x)/7)
                    const v=.72+(y-base-.42*wave)/(depth*(.6+.4*taper))
                    if(v<0 || v>1) continue
                    pigment(mix(u0,u1,(x-a)/(b-a)),mix(87,264,v),taper,start+1.23*abs(v-.72))
                }
            } else if(id==='HeaderI03') {
                const d=y-22
                const cluster=clamp((abs(x-76)-27)/17)
                if(abs(d)<2 && cluster>0) pigment(75+7.25*x,529+14*d,cluster*edge,.1+.14*abs(d))
                needles(header.icicles,()=>22)
            } else {
                const d=min(abs(y-1),abs(y-22),x,152-x)
                const wet=id==='HeaderR03'
                const lip=d/(1.65+.37*wave+.62*grain)
                const light=clamp(.65+.25*wave+.38*(grain-.5))
                const alpha=clamp(1.25-lip)*(.32+.45*grain)
                if(wet) {
                    over(full.bytes,k,36,117,166,alpha)
                    over(full.bytes,k,222,247,255,clamp(1-abs(lip-.36)*5)*light*.88)
                } else over(full.bytes,k,94+150*light,157+93*light,215+40*light,alpha)
                threshold=.025+.64*lip+.12*(1-light)
            }
        } else if(arcs[id]) {
            for(const [a,b,depth,u0,u1,start] of (motif?.arcs || arcs[id])) {
                const t=(angle-a)/(b-a)
                if(t<=0||t>=1) continue
                const taper=clamp(min(t,1-t)*8)*shoulder
                const d=distance-wave*.29
                // Highlights face up on the underside as well. The lower
                // banks meet the metal first, then build out over the tips.
                const lower=abs(angle)>105
                const height=depth*(.41+.59*taper)
                const v=lower?.31+d/height:.79-d/height
                if(v<0||v>1) continue
                pigment(mix(u0,u1,t),mix(87,264,v),taper,start+1.18*abs(v-(lower?.32:.76))+.09*(1-taper))
            }
            if(id==='S03') {
                const depth=abs(distance+.5)
                if(depth<3.7+.9*wave && grain>.79+.04*depth) {
                    over(full.bytes,k,219,239,255,.52+.25*wave)
                    threshold=min(threshold,.08+.17*depth)
                }
            }
        } else if(id==='I03') {
            const d=y-baseY(x)
            const cluster=clamp(.65+.32*wave+.15*cos(x*.61))
            if(abs(d)<2.6 && x>53 && x<201) {
                pigment(66+(x-53)*7.4,526+12*d,cluster*clamp(min(x-53,201-x)/7),.09+.13*abs(d))
            }
            needles(master.icicles,baseY)
        } else if(id==='I01') {
            const feather=clamp(1-abs(distance+1.25)/(2.45+.84*wave+1.35*grain))
            const frost=clamp(.64+.17*wave+.38*(grain-.5))
            over(full.bytes,k,92+147*frost,153+96*frost,217+38*frost,feather*(.23+.46*grain))
            threshold=.07+.65*(1-feather)+.15*(1-grain)
        } else {
            // Frozen and liquid films use exactly the same sockets and edges.
            const d=(distance+1.22)/max(.6,1.94+.42*wave)
            const opacity=clamp((1.13-abs(d))*3.5)
            if(!opacity) return
            const glint=clamp(.48+.48*sin(.33*x+.29*y)+.33*cos(.81*x-.72*y))
            const highlight=clamp(1-abs(d-.54)*3.1)
            const pool=clamp(.61+.23*wave+.12*cos(frequency))
            const ice=id==='I02'
            const lit=clamp(.5+.18*sin(1.38*x-.84*y)+.15*cos(1.5*frequency)+.15*wave)
            if(ice) over(full.bytes,k,53+114*lit,113+103*lit,183+62*lit,opacity*(.42+.47*pool))
            else over(full.bytes,k,18,80+65*lit,146+68*lit,opacity*(.18+.48*pool))
            over(full.bytes,k,214,247,255,opacity*highlight*(.18+.77*glint))
            over(full.bytes,k,169,223,252,opacity*clamp(1-abs(d+.65)*4)*.43*glint)
            threshold=.04+.37*abs(d)+.5*(1-pool)+.06*grain
        }
        const alpha=full.bytes[k+3]=round(full.bytes[k+3]*clamp(shoulder*2))
        if(!alpha) return
        const delay=threshold+(grain-.5)*(spec.class==='icefringe'?.025:.09)
        const islands=clamp(.5+.29*sin(.29*x+.4*y)+.23*cos(.48*x-.21*y)+.12*sin(2.2*frequency))
        const thaw=delay+(spec.thaw?.37:.16)*islands
        mask.bytes.set([round(236*clamp(delay)),round(236*clamp(thaw)),round(255*islands),alpha],k)
    })
    if(spec.class==='snow') balanceSnow(mask)
    return {full,mask}
}
// A gust is one native sheet. Short powder trails ride on longer curved
// wisps with staggered starts. Phase wraps only at zero opacity.
function gust(spec,period) {
    const random=randomStream(spec.seed)
    const trails=[]
    for(const [y,offset,intensity] of spec.lanes) {
        for(let i=0;i<34;i++) {
            const cloud=i<5
            trails.push({y:y+(random()-.5)*(cloud?14:53),start:offset+random()*(cloud?.12:.87),
                length:cloud?28+random()*54:1+5*random()**3,
                width:cloud?1.8+random()*6:.76+random()**2,
                opacity:cloud?.25*intensity:.42+random()*.46})
        }
    }
    return (cell,time)=>{
        const [left,top,w,h]=spec.box
        const sx=w/cell.width,sy=h/cell.height
        for(const trail of trails) {
            const p=(time/period+trail.start)%1
            const x=p*w
            const y=trail.y-top-.39*(x+left-cx)+5*sin(9*p+trail.start)
            const alpha=trail.opacity*clamp(5*min(p,1-p))
            const {length,width}=trail
            for(let i=max(1,floor((x-length*2)/sx));i<min(cell.width-1,(x+length*2)/sx);i++) {
                const dx=(i+.5)*sx-x
                const line=y-dx*.39+dx*.13*cos(8*p+dx*.04)
                for(let j=max(1,floor((line-2*width)/sy));j<min(cell.height-1,(line+2*width)/sy);j++){
                    const dy=(j+.5)*sy-line
                    over(cell.bytes,4*(i+j*cell.width),221,240,255,alpha*Math.exp(-((dx/length)**2+(dy/width)**2)))
                }
            }
        }
    }
}
function motion(spec,period) {
    if(spec.lanes) return gust(spec,period)
    const onBar=headerLayers.has(spec)
    const emitters=spec.emitters || spec.sources.map(([x,at])=>({
        brush:'water',path:[x,onBar?22:baseY(x)],at,slide:.3,life:onBar?1.1:1.55,
        count:1,radius:[1.15,1.42],gravity:84
    }))
    return particles({...spec,emitters},brushes,period)
}
function exportLoop(id,spec) {
    const [columns,rows,frames,period]=spec.loop
    const [w,h]=spec.size
    const atlas=raster([w*columns,h*rows])
    const draw=motion(spec,period)
    for(let i=0;i<frames;i++) {
        const cell=raster(spec.size)
        draw(cell,i*period/frames)
        points(cell,spec,(x,y,k,r,blocked,border)=>{
            if(blocked || border) cell.bytes.fill(0,k,k+4)
            else if(spec.lanes) {
                const [left,top,width,height]=spec.box
                const edge=min(x-left,left+width-x,y-top,top+height-y)
                const [l,t,right,b]=zones.north
                const north=hypot(max(0,l-x,x-right),max(0,t-y,y-b))
                cell.bytes[k+3]*=clamp(min(edge/24,(north-3.5)/12,(r-ring.contact)/8))
            }
        })
        safe(cell,spec)
        pasteCell(atlas,cell,columns,i)
    }
    save(id,atlas)
}
const allLayers={...layers}
for(const id of header.drawOrder) allLayers['Header'+id]=header.layers[id]
for(const [id,spec] of Object.entries(allLayers)) {
    if(id==='S02' || id==='HeaderS02') continue
    if(spec.loop) exportLoop(id,spec)
    else exportMaterial(id,spec)
}
const motifs=[{variant:master.variant,lip:master.lip,arcs:arcs.S02,banks:header.banks},
    ...master.alternatives.map(name=>read(dir+name))]
for(const motif of motifs) {
    motif.offset=exportMaterial('S02',layers.S02,motif)
    exportMaterial('HeaderS02',header.layers.S02,motif)
}

// This plate follows the round exterior instead of the player frame's vertical lip.
// Growth, split and repair are authored in the same local coordinates.
const [left,top,width,height]=plate.box
const step=width/plate.size[0]
assert.equal(step,height/plate.size[1])
function centerAt(j) {
    const y=top+j*step-cy
    return (cx+sqrt(max(0,ring.contact**2-y*y))-left)/step
}
const seamAt=j=>centerAt(j)+.8+1.12*sin(j*.7)+.33*cos(j*1.65)
const intact=plane('Intact',plate.size,()=>{
    const image=raster(plate.size)
    points(image,plate,(x,y,k,r)=>{
        const angle=Math.atan2(x-cx,cy-y)*180/Math.PI
        const progress=(angle-plate.start)/(plate.end-plate.start)
        if(progress<=0||progress>=1) return
        const edge=clamp(min(progress,1-progress)*5.5)
        const inner=ring.contact-1.92+.19*cos(y*1.35)
        const outer=ring.contact+1+edge*(5.2+.65*sin(1.25*y)+.55*sin(.56*y))
        if(r<inner||r>outer) return
        const u=(r-inner)/(outer-inner)
        const bevel=clamp(1.35-min(r-inner,outer-r))
        const facet=clamp(.42+.24*cos(y*.36+u*5)+.22*sin(y*.83)+.21*cos(y*.24-u*9))
        const reflection=clamp((sin(.52*y-.41*x)-.77)*5)
        over(image.bytes,k,30+117*facet,92+119*facet,153+90*facet,.92)
        over(image.bytes,k,216,248,255,clamp(.84*bevel+.52*reflection+.37*clamp(1-abs(u-.73)*11)))
    })
    return image
})
const cut=plane('Cut',plate.size,()=>{
    const image=raster(plate.size)
    pixels(image,(x,y,k)=>{
        if(!intact.bytes[k+3]) return
        const delta=x+.5-seamAt(y+.5)
        const branch=abs(delta-(y-31)*.92)+max(0,abs(y-34)-3)
        over(image.bytes,k,delta>0?255:0,round(255*clamp(1.4-min(abs(delta),branch))),round(255*clamp(1.4-abs(delta-1.4))),1)
    })
    return image
})
const path=bakePlate({plate,intact,cut,plane,save,safe,seamAt,centerAt})
writeFileSync(dir+'path-ui.json',JSON.stringify(path)+'\n')

writeFileSync('Skycoat_Palettes/MinimapWinterData.lua',[
    '-- Generated by dev/export_minimap_winter.mjs from the fixed compass reference.',
    'local _, palette = ...',
    'palette.minimapWinter = {',
    ...winterBindings({master,allLayers,motifs,header}),'}',''
].join('\n'))
console.log(files.size+' Minimap textures. Disc, north marker and label clear, exact rest + fragment and increasing coverage.')
