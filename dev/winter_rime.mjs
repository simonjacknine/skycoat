// Diffuse hoarfrost in exposed ridges. I01 uses the same cool shadows and
// powder highlights as S02, including in dry cold. The master controls
// coverage and timing, so this pass cannot grow beyond the original mask.
import {pixels} from './pipeline/atlas.mjs'

const sat=x=>Math.max(0,Math.min(1,x))
export function rime(full,mask,box) {
    const {width:w,height:h,bytes:b}=full
    const sx=(box?.[2]??w*.5)/w,sy=(box?.[3]??h*.5)/h
    const grain=mask.bytes
    pixels(full,(i,j,k)=>{
        if(!b[k+3]) return
        const x=i*sx,y=j*sy
        const crest=sat((b[k+3]-(j?b[k+3-w*4]:0))/145)
        const exposure=1-grain[k]/255
        const dust=grain[k+2]/255
        const fleck=Math.sin(.35*x+.44*y+.9*Math.cos(.8*x-.07*y))
        const ridge=sat(.28+.35*fleck+.22*Math.cos(.13*x-.21*y)+.35*dust)
        const light=sat(.17+.37*exposure+.42*ridge+.28*crest+.19*(dust-.5))
        const blend=.28+.38*ridge+.13*crest
        const tone=(v,target)=>Math.round(v+(target-v)*blend)
        b[k]=tone(b[k],142+109*light)
        b[k+1]=tone(b[k+1],174+79*light)
        b[k+2]=tone(b[k+2],211+41*light)
        b[k+3]=Math.round(b[k+3]*(.87+.13*ridge))
    })
}
