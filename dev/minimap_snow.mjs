// One soft bevel across the minimap, its name strip and small controls.
// d runs away from the contact. Invert the lighting under the ring so
// that light still comes from above, even on a hanging bank.
import {over} from './pipeline/atlas.mjs'

const {min,max,round}=Math
const clamp=n=>max(0,min(1,n))
const soft=n=>clamp(n)**2*(3-2*clamp(n))

export function snowSurface(bytes,k,source,column,d,height,texel,grain,wave,underside=false) {
    if(height<=0) return
    const root=min(1.58,height*.53)
    const edge=soft(.5+min(height-d,d+root)/(texel*1.65))
    if(!edge) return
    const v=clamp((d+root)/(height+root))
    const sun=underside?1-v:v
    const j=4*(round(column)+source.width*round(196-36*sun))
    const detail=(source.bytes[j]-205)*source.bytes[j+3]/255
    const light=clamp(.19+.76*soft(sun*1.32)+.002*detail+.036*wave+.066*(grain-.5))
    const alpha=edge*soft(height/1.5)*(.76+.24*light)
    over(bytes,k,116+126*light,149+100*light,193+62*light,alpha)
}
