// Alternate FlipBooks use the authored contact and the same cell grid as V01.
// One BC3 level prevents mip filtering across cells. This exporter never runs
// in the addon. Original TGAs remain the fallback on a single-region client.
import {mkdirSync,writeFileSync,readFileSync} from 'node:fs'
import {encodeBLP} from './onboarding_blp.mjs'
import {dirname} from 'node:path'

const media='Skycoat_Palettes/Media/'
export function saveMotion(dir,name,index,{bytes,width,height}){
    const base=readFileSync(media+dir+'/'+name+'.tga')
    if(width!==base.readUInt16LE(12)||height!==base.readUInt16LE(14)||width%4||height%4)
        throw Error('Variant canvas mismatch '+dir+'/'+name)
    const file=media+'Motion/'+dir+'/'+name+'V'+index+'.blp'
    mkdirSync(dirname(file),{recursive:true})
    writeFileSync(file,encodeBLP(bytes,width,height,true))
}

// Keep the cubic contacts, acceleration, fall and breakup of the source.
// Shift connected releases together. Powder and smaller clumps must follow
// the parent at the original delay across all three density bands.
export function release(spec,v,period){
    const emitters=spec.emitters.map((e,i)=>{
        const lead=Math.sin(v*2.39+(e.brush==="ice"?i*1.73:0))
        const scale=.94+.085*Math.cos(v*1.71+i*2.1)
        return {...e,at:(e.at||0)+period*.09*lead,
            radius:e.radius.map(r=>r*scale)}
    })
    return {...spec,seed:spec.seed+7919*(v-1),emitters}
}
