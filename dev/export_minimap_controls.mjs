// Independent native buttons on the fixed north minimap. --fit rebuilds
// editable planes. Normal exports preserve hand edits and check clearances.
import {readFileSync} from 'node:fs'
import assert from 'node:assert/strict'
import {over,pixels,randomStream,raster} from './atlas.mjs'
import {fringe,rimFrost} from './ice_contact.mjs'
import {balanceSnow,winterCompiler} from './winter_layers.mjs'

const dir='docs/art/Minimap-Standardring/Controls/'
const out='Skycoat_Palettes/Media/Minimap/Controls'
const read=name=>JSON.parse(readFileSync(dir+name))
const master=read('master.json')
const {regions}=read(master.measurement)
const {min,max,abs,sin,floor,hypot}=Math
const clamp=v=>min(1,max(0,v))
const fit=process.argv.includes('--fit')
const {exportMaterial,source,files}=winterCompiler({dir,out,fit,master,points,fitPlanes})

function points(image,spec,visit) {
    const [left,top,w,h]=spec.box
    pixels(image,(i,j,k)=>{
        const x=left+(i+.5)*w/image.width,y=top+(j+.5)*h/image.height
        const center=x>2.65&&x<20.35&&y>2.65&&y<spec.height-2.65
        const counter=spec.name==='Calendar'&&y>24&&x>1.8&&x<19.2
        const edge=i===0||j===0||i===image.width-1||j===image.height-1
        visit(x,y,k,0,center||counter,edge)
    })
}
function fitPlanes(id,spec) {
    const full=raster(spec.size),mask=raster(spec.size)
    const {name,height,banks,tips}=spec
    const icicles=fringe(()=>height-1.6,banks,tips)
    const random=randomStream(spec.seed)
    points(full,spec,(x,y,k,r,blocked,edge)=>{
        if(blocked||edge) return
        const grain=random(),u=spec.seed%900+x*11
        let threshold=1
        function paint(a,b,opacity,start) {
            const j=4*(floor(a)+source.width*floor(b))
            const alpha=clamp(opacity)*source.bytes[j+3]/255
            if(alpha<.025) return
            over(full.bytes,k,source.bytes[j],source.bytes[j+1],source.bytes[j+2],alpha)
            threshold=min(start,threshold)
        }
        if(spec.class==='icefringe') icicles(x,y,paint)
        else if(spec.class==='snow') {
            // The calendar already owns the seam just above the counter.
            const crest=name==='Addons'?2:7
            const taper=clamp(min(x+.5,23.5-x)/3.2)
            const peak=1-abs(x-(name==='Tracking'?7:15))/15
            const d=(y-1+.3*sin(u*.07))/(crest*(.37+.65*peak+.1*grain))
            if(d>=-1 && d<.32) paint(108+9*x,217+124*d,taper,.05+.85*abs(d))
        } else {
            const d=abs(hypot(max(0,abs(x-11.5)-7.6),max(0,abs(y-height/2)-height/2+3.9))-2.25)
            const corner=clamp(.17+.55*sin(.21*x+.32*y+spec.seed)+.3*sin(.46*y+u*.02))
            const shade=rimFrost(x+spec.seed,y,d*1.65,corner,grain)
            shade[3]*=clamp(1.7-max(0,-x,x-23,-y,y-height))
            over(full.bytes,k,...shade)
            threshold=.035+.21*d+.19*(1-corner)
        }
        const alpha=full.bytes[k+3]
        if(alpha) mask.bytes.set([235*clamp(threshold),235*clamp(threshold+.1*grain),255*grain,alpha],k)
    })
    if(spec.class!=='icefringe') balanceSnow(mask)
    return {full,mask}
}
for(const [name,button] of Object.entries(master.buttons)) {
    const ref=regions.find(r=>r.id===name.toLowerCase())
    assert.equal(button.atlas,ref.resource)
    const {left,top,right,bottom}=ref.localUI
    assert(abs(right-left-23)<.001&&abs(bottom-top-button.height)<.001)
    for(const [id,kind] of Object.entries({I01:'ice',I03:'icefringe',S02:'snow'})) {
        exportMaterial(name+id,{...master,...button,name,class:kind,seed:313+17*name.length})
    }
}
console.log(files.size+' protected minimap control textures')
