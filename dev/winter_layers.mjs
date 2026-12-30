// Common offline pipeline. Geometry, masks and motion remain layout-specific.
import {rime} from './winter_rime.mjs'
import assert from 'node:assert/strict'
import {execFileSync} from 'node:child_process'
import {writeFileSync,mkdirSync} from 'node:fs'
import {copy,pixels,raster,writeTGA} from './pipeline/atlas.mjs'
import {fitLip,bakeLip} from './snow_lip.mjs'
import {ledgeSnow,roundCrown,smoothSnowMask} from './snow_profiles.mjs'

const {min,max,round}=Math
const clamp=x=>max(0,min(1,x))
// Equal distances from the contact line do not hold equal amounts of snow.
// Rank the painted thresholds by cumulative opacity so the late steps still
// add visible material. Preserve the local melt delay and island pattern.
export function balanceSnow(mask) {
    const histogram=new Float64Array(256)
    const b=mask.bytes
    let mass=0
    pixels(mask,(_,__,k)=>{
        histogram[b[k]]+=b[k+3]
        mass+=b[k+3]
    })
    let sum=0
    for(let i=0;i<histogram.length;i++) {
        const weight=histogram[i]
        histogram[i]=round(250*(sum+.5*weight)/mass)
        sum+=weight
    }
    pixels(mask,(_,__,k)=>{
        if(!b[k+3]) return
        const delay=b[k+1]-b[k]
        b[k]=histogram[b[k]]
        b[k+1]=min(255,b[k]+round(.52*delay))
    })
}
export function winterCompiler({dir,out,fit,master,points,fitPlanes,brushes,derivedTiles}) {
    const {ring}=master
    const files=new Set()
    mkdirSync(out,{recursive:true})
    function save(id,image) {
        assert(!files.has(id),id)
        files.add(id)
        writeTGA(out,id,image)
        if(derivedTiles) derivedTiles(id,image,save)
    }
    function png(path,size) {
        return raster(size,execFileSync('magick',[path,'-depth','8','rgba:-'],{maxBuffer:8<<20}))
    }
    function plane(id,size,build) {
        const file=dir+id+'.png'
        if(!fit) return png(file,size)
        const result=build()
        execFileSync('magick',['-size',size.join('x'),'-depth','8','rgba:-','-strip','PNG32:'+file],{input:result.bytes})
        return result
    }
    function safe(image,spec) {
        let mass=0
        points(image,spec,(x,y,k,r,blocked,border)=>{
            if(!image.bytes[k+3]) return
            assert(!blocked,'protected region at '+[x,y])
            assert(!border,'texture boundary at '+[x,y])
            mass+=image.bytes[k+3]
        })
        assert(mass>0,'empty frame '+spec.class)
        return mass
    }

    const source=fit && png(dir+master.source,[1254,1254])
    function exportMaterial(id,spec,motif) {
        const suffix=motif?.variant && motif.variant!=='V01'?motif.variant:''
        const sheet=(name,size,build)=>plane((suffix?suffix+'/':'')+name,size,build)
        const fitted=fit && fitPlanes(id,spec,motif)
        const painted=sheet(id,spec.size,()=>fitted.full)
        const cut=id==='S02' && sheet('S04Cut',spec.size,()=>fitLip(painted,fitted.mask,spec,ring,motif.lip,points))
        const mask=sheet(id+'Mask',spec.size,()=>fitted.mask)
        let full=painted,ledge
        if(spec.class==='snow' && spec.ledge) {
            ledge=ledgeSnow(painted,mask,spec)
            full=ledge(1,false)
        } else if(spec.class==='snow' && id!=='S03') {
            // Thin S03 pockets already have paired onset pixels from
            // connectSnow. Filtering again would separate those pairs.
            smoothSnowMask(mask,spec.box??master.box,cut)
            if(cut) full=roundCrown(painted,mask,spec.box,cut,master)
        }
        if(id.endsWith('I01')) rime(full,mask,spec.box??master.box)
        const mass=safe(full,spec)
        const growth=[],melting=[]
        growth[spec.stages]=melting[spec.stages]=full
        save(id+'Full'+suffix,full)
        for(const thaw of [false,true]) {
            let lower=0
            for(let stage=1;stage<spec.stages;stage++) {
                const p=stage/spec.stages
                const image=ledge?ledge(p,thaw):copy(full)
                if(spec.paintStep) spec.paintStep(image,mask,p,thaw)
                else if(!ledge) pixels(image,(_,__,k)=>{
                    if(!full.bytes[k+3]) return
                    const delay=mask.bytes[k+(thaw?1:0)]/255
                    const wet=thaw?(1-p)*(.6+.4*mask.bytes[k+2]/255):0
                    const a=clamp((p-delay)*8+.19)
                    image.bytes[k+3]=round(full.bytes[k+3]*a*(1-.38*wet))
                    image.bytes[k]*=1-.48*wet
                    image.bytes[k+1]*=1-.22*wet
                    image.bytes[k+2]*=1-.05*wet
                })
                const current=safe(image,spec)
                assert(current>lower && current<mass,id+' stage '+stage+' failed coverage check')
                lower=current
                if(cut) (thaw?melting:growth)[stage]=image
                save((thaw && spec.thaw || id)+(thaw?'Thaw':'Grow')+stage+suffix,image)
            }
        }
        if(cut) {
            const flight=bakeLip({id:motif.variant,lip:motif.lip,release:master.release,spec,
                painted,full,grow:growth,thaw:melting,cut,plane:sheet,save,safe,brushes})
            writeFileSync(dir+(suffix?suffix+'/':'')+'S04-path-ui.json',JSON.stringify(flight)+'\n')
            return flight.offset
        }
    }
    return {plane,safe,source,files,save,exportMaterial}
}

export function winterBindings({master,allLayers,motifs,header}) {
    const {plate}=master
    const list=items=>'{'+items.map(v=>JSON.stringify(v)).join(',')+'}'
    const release=master.release
    const bindings=Object.entries(allLayers).map(([id,spec])=>{
        const [x,y,w,h]=spec.box
        const values=['class="'+spec.class+'"','x='+x,'y='+(-y),'width='+w,'height='+h]
        if(spec.thaw) values.push('thaw="'+spec.thaw+'"')
        if(spec.tier) values.push('minEffect='+spec.tier)
        if(spec.loop) {
            const [columns,rows,frames,seconds]=spec.loop
            values.push('loop={columns='+columns+',rows='+rows+',frames='+frames+',seconds='+seconds+'}')
        } else values.push('stages='+spec.stages)
        return '        '+id+'={'+values.join(', ')+'},'
    })
    return [
        '    socket='+list(master.tip.socket)+',',
        '    release={phases='+list(release.phases)+',book='+list(release.book)+',seconds='+release.seconds+',fadeSeconds='+release.fadeSeconds+'},',
        '    motifs={',
        ...motifs.map(m=>'        {id="'+m.variant+'",offset='+list(m.offset)+'},'),
        '    },',
        '    plate={id="'+plate.id+'",box='+list(plate.box)+',book='+list(plate.book)+',seconds='+plate.seconds+',fadeSeconds='+plate.fadeSeconds+'},',
        '    drawOrder='+list(master.drawOrder)+',',
        ...(header?['    headerOrder='+list(header.drawOrder.map(id=>'Header'+id))+',']:[]),
        '    layers={',...bindings,'    },'
    ]
}
