// node dev/export_bbf_ledge.mjs --fit rebuilds the editable pigment and mask
// planes. Omit --fit to export edits on their original, fixed-size canvases.
import {mkdirSync,readFileSync} from 'node:fs'
import {bbfMedia} from './bbf_palette.mjs'
import {copy,pixels,raster,writeTGA} from './pipeline/atlas.mjs'
import {readTGA} from './pipeline/tga.mjs'
import {paint,stage} from './sand_material.mjs'
import {cornice} from './rail_snow.mjs'
import {balanceSnow} from './winter_layers.mjs'

const dir='docs/art/BetterBlizzFrames/Forever-Big/Ledge'
const out=bbfMedia+'BBFLedge'
const master=JSON.parse(readFileSync(dir+'/master.json'))
const [width,height]=master.canvasPx
const [,top,w,h]=master.contactUI
const {min,max,round,floor,sin,cos}=Math
const clamp=t=>min(1,max(0,t))
const soft=t=>clamp(t)**2*(3-2*clamp(t))
const byte=t=>round(255*clamp(t))
function load(file) {
    const data=readTGA(file)
    const bytes=data.subarray(18)
    for(let i=0;i<bytes.length;i+=4) {
        const blue=bytes[i]
        bytes[i]=bytes[i+2]
        bytes[i+2]=blue
    }
    return raster([data.readUInt16LE(12),data.readUInt16LE(14)],bytes)
}

// Sample the uninterrupted straight section of the native Starter bank.
// Each column retains its blue undercut and bright upper face independently
// of the new silhouette, even under the very shallow name clearance.
function snow() {
    const Full=raster(master.canvasPx),Mask=raster(master.canvasPx)
    const source=load(master.snow.source)
    for(let i=1;i<width-1;i++) {
        const x=(i+.5)*w/width,edge=min(x,w-x)
        const sample=round(86+163*x/w)
        const offset=j=>4*(j*source.width+sample)
        let a=0,b=source.height-1
        while(a<b&&source.bytes[offset(a)+3]<128) a++
        while(b>a&&source.bytes[offset(b)+3]<128) b--
        if(b<=a) throw Error('Missing native pigment at '+sample)
        const relief=cornice(x)
        let swell=0
        for(const [center,radius,peak] of master.snow.banks) {
            swell+=peak*max(0,1-((x-center)/radius)**2)**1.38
        }
        const rise=(.84+relief*1.7+swell*(1+relief*.45))*soft(edge/4.2)
        // Most of the visible mass sits below the crest. Shape the front
        // overhang separately so the shallow saddle still has a soft edge.
        const lip=1.86+1.35*relief+.39*sin(.17*x)+.22*cos(.42*x)+.1*sin(.82*x)
        for(let j=1;j<height-1;j++) {
            const z=-top-(j+.5)*h/height,k=4*(j*width+i)
            const alpha=soft(edge/2.1)*soft(.5+(rise-z)*1.6)*soft(.5+(lip+z)*1.6)
            if(alpha<1/255) continue
            const q=clamp((z+lip)/(rise+lip))
            const v=b-q*(b-a),m=offset(floor(v)),t=v-floor(v)
            for(let c=0;c<3;c++) {
                const tint=(1-t)*source.bytes[m+c]+t*source.bytes[m+4+c]
                Full.bytes[k+c]=round(min(255,tint+3*cos(.64*x+3*q)))
            }
            Full.bytes[k+3]=byte(alpha)
            const delay=.16+.72*q-.04*sin(.36*x)-.008*swell
            Mask.bytes.set([byte(delay),byte(delay+.09*sin(.58*x)),byte(1-q),byte(alpha)],k)
        }
    }
    balanceSnow(Mask)
    return {Full,Mask}
}

function sand() {
    const {Full,Mask}=paint('BBFLedge',{...master.sand,size:master.canvasPx,box:master.contactUI})
    // Let both banks subside before the name without cutting a vertical edge.
    pixels(Full,(i,j,k)=>{
        const x=(i+.5)*w/width,edge=min(x,w-x),z=-top-(j+.5)*h/height
        const limit=1.19+8*soft((.14*w-edge)/6)
        Full.bytes[k+3]=Mask.bytes[k+3]=round(Full.bytes[k+3]*soft(.5+2*(limit-z)))
    })
    return {Full,Mask}
}
function planes(spec,fit) {
    const keys=['Full','Mask']
    if(process.argv.includes('--fit')) {
        const art=fit()
        keys.forEach((key,i)=>writeTGA(dir,spec.layers[i].slice(0,-4),art[key]))
        return art
    }
    return Object.fromEntries(keys.map((key,i)=>[key,load(dir+'/'+spec.layers[i])]))
}
mkdirSync(out,{recursive:true})
// In the target's mirrored coordinates the optional portrait badge sits
// above the inner end of the bar. Cut its clearance into every growth and
// erosion state, including wet sand. No live clipping or frame changes.
function deposit(name,image) {
    writeTGA(out,name,image)
    const guarded=copy(image)
    const [cx,cy,radius,feather]=master.targetBadge
    pixels(guarded,(i,j,k)=>{
        const x=(i+.5)*w/width,y=top+(j+.5)*h/height
        const alpha=soft((Math.hypot(x-cx,y-cy)-radius)/feather)
        guarded.bytes[k+3]=round(guarded.bytes[k+3]*alpha)
        if(!guarded.bytes[k+3]) guarded.bytes.fill(0,k,k+4)
    })
    writeTGA(out,'Badge'+name,guarded)
}
const banks=planes(master.snow,snow),dunes=planes(master.sand,sand)
const steps=master.snow.stages
deposit('S02Full',banks.Full)
for(const wet of [false,true]) {
    for(let n=1;n<steps;n++) {
        const image=copy(banks.Full),mask=banks.Mask.bytes,mass=n/steps
        pixels(image,(_,__,k)=>{
            const delay=mask[k+(wet?1:0)]/255
            const melt=wet?(1-mass)*(.6+.4*mask[k+2]/255):0
            const alpha=round(mask[k+3]*soft((mass-delay)*5+.42)*(1-.32*melt))
            if(!alpha) image.bytes.fill(0,k,k+4)
            else {
                image.bytes[k]*=1-.4*melt
                image.bytes[k+1]*=1-.2*melt
                image.bytes[k+2]*=1-.07*melt
                image.bytes[k+3]=alpha
            }
        })
        deposit((wet?'S02Thaw':'S02Grow')+n,image)
    }
    for(let n=1;n<=master.sand.stages;n++) {
        deposit((wet?'D03P':'D02P')+n,stage(dunes,n/master.sand.stages,wet))
    }
}
