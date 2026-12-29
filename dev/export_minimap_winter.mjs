import {featherMotion} from './motion_edges.mjs'
// Fixed north, native 253-unit ring only. --fit reconstructs the editable
// material planes. The normal export reads those planes without modifying them.
import assert from 'node:assert/strict'
import {readFileSync,writeFileSync} from 'node:fs'
import {createHash} from 'node:crypto'
import {over,pasteCell,pixels,randomStream,raster} from './pipeline/atlas.mjs'
import {particles} from './particles.mjs'
import {bakePlate,frostedPlate} from './ice_plate.mjs'
import {connectSnow,fringe,rimFrost} from './ice_contact.mjs'
import {balanceSnow,winterCompiler,winterBindings} from './winter_layers.mjs'
import {snowSurface} from './minimap_snow.mjs'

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
const soft=n=>clamp(n)**2*(3-2*clamp(n))
const mix=(a,b,t)=>a+(b-a)*t
const baseY=x=>cy+sqrt(ring.contact**2-(x-cx)**2)
const ringIce=fringe(x=>baseY(x)-.85,master.iceBanks,master.icicles,{deep:true})
const headerIce=fringe(()=>21.35,header.iceBanks,header.icicles,{deep:true})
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
// Measure the painted crest in material space. Grain and little cavities in the
// brush belong to the lighting, not the silhouette of a 5–12 unit high bank.
function paintedCrest() {
    const depth=new Float64Array(source.width)
    for(let x=0;x<source.width;x++) for(let y=87;y<264;y++)
        depth[x]+=source.bytes[(y*source.width+x)*4+3]/(255*177)
    return depth.map((_,x)=>{
        let sum=0,mass=0
        for(let i=max(0,x-54);i<=min(source.width-1,x+54);i++) {
            const weight=Math.exp(-(((i-x)/29)**2))
            sum+=weight*depth[i]
            mass+=weight
        }
        return sum/mass
    })
}
const crest=fit&&paintedCrest()

// Combine overlapping runs into one rounded cross section before shading.
// A radial sample on the ring is the equivalent of a column on the header.
function snowBank(runs,u,onBar,lower) {
    let height=0,start=1,phase=0,base=0
    for(const run of runs) {
        const [a,b]=run
        if(u<=a || u>=b) continue
        const i=onBar?3:2
        if(onBar && (run[2]>10)!==lower) continue
        const t=(u-a)/(b-a),column=mix(run[i+1],run[i+2],t)
        const taper=soft(min(t,1-t)*5.5)
        const h=run[i]*(.14+.79*crest[round(column)])*taper
        const weight=h/(height+h)
        phase=mix(phase,column,weight)
        if(onBar) base=mix(base,run[2],weight)
        start=min(start,run[i+3]+.19*(1-taper))
        height=hypot(height,h)
    }
    return {height,start,phase,base}
}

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
        if(spec.class==='snow') {
            const lower=onBar?y>10:abs(angle)>105
            const runs=onBar?motif.banks:motif?.arcs||arcs[id]
            const fade=onBar?1:lower?soft((abs(x-cx)-23)/14):shoulder
            const bank=snowBank(runs,onBar?x:angle,onBar,lower)
            const height=bank.height*fade*(lower?.63:.86)
            if(height<=0) return
            const d=onBar?bank.base-y:distance
            const aa=spec.box[2]/spec.size[0]
            snowSurface(full.bytes,k,source,bank.phase,d,height,aa,grain,wave,lower&&!onBar)
            threshold=bank.start+.82*abs(d)/max(1.5,height)
        } else if(onBar) {
            if(id==='HeaderI03') {
                headerIce(x,y,pigment)
            } else {
                const d=min(abs(y-1),abs(y-22),x,152-x)
                const lip=d/(1.65+.37*wave+.62*grain)
                const light=clamp(.65+.25*wave+.38*(grain-.5))
                over(full.bytes,k,...rimFrost(x,y,d,clamp((abs(x-76)-20)/35),grain))
                threshold=.025+.64*lip+.12*(1-light)
            }
        } else if(id==='I03') {
            ringIce(x,y,pigment)
        } else if(id==='I01') {
            const d=abs(distance+1.45)
            const bank=shoulder*clamp(1-abs(abs(x-cx)-(y<cy?60:50))/44+.16*wave)
            over(full.bytes,k,...rimFrost(x,y,d,bank,grain))
            threshold=.055+.16*d+.22*(1-bank)+.14*(1-grain)
        } else {
            // The same bevel continues under the detachable plate. Vary
            // its thickness slowly and reserve fine detail for reflections.
            const swell=sin(.11*angle)+.53*cos(.18*angle)
            const d=(distance+1.05)/(2.04+.23*swell)
            const opacity=soft((1.18-abs(d))*2.35)
            if(!opacity) return
            const glint=clamp(.48+.48*sin(.33*x+.29*y)+.33*cos(.81*x-.72*y))
            const highlight=clamp(1-abs(d-.54)*3.1)
            const pool=clamp(.61+.23*wave+.12*cos(frequency))
            const lit=clamp(.64+.12*swell+.08*cos(frequency)+.1*wave)
            over(full.bytes,k,53+114*lit,113+103*lit,183+62*lit,opacity*(.42+.47*pool))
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
    if(id==='S03') connectSnow(mask)
    return {full,mask}
}
function motion(spec,period) {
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
        })
        safe(cell,spec)
        pasteCell(atlas,cell,columns,i)
    }
    save(id,featherMotion(atlas,columns,rows,spec.class==='meltwater'?'fall':'particle'))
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
        // A single curved lens grows out of the metal and returns to it at
        // both ends. Keep the angular seam solely inside the cracked pose.
        const edge=sin(Math.PI*progress)**2
        const inner=ring.contact-1.72+.12*cos(.32*y)
        const outer=ring.contact+.3+edge*(4.7+.42*sin(.37*y))
        if(r<inner||r>outer) return
        frostedPlate(image.bytes,k,outer-r,r-inner,progress)
        image.bytes[k+3]=round(image.bytes[k+3]*soft((r-inner)/1.1)*soft(min(progress,1-progress)*6))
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

writeFileSync('Skycoat_Palettes/Blizzard/MinimapWinterData.lua',[
    '-- Generated by dev/export_minimap_winter.mjs from the fixed compass reference.',
    'local _, palette = ...',
    'palette.minimapWinter = {',
    ...winterBindings({master,allLayers,motifs,header}),'}',''
].join('\n'))
console.log(files.size+' Minimap textures. Disc, north marker and label clear, exact rest + fragment and increasing coverage.')
