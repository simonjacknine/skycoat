// Offline only. Unwrap the painted upper snowbank in PlayerFrame-Winter
// once per export. Keep the folds from the painting running through each
// ledge, including narrow places where an unwarped crop would sample air.
import {over} from './pipeline/atlas.mjs'

const {round,min,max,sin,cos}=Math
const clamp=x=>max(0,min(1,x))

export function railSnow(source) {
    if(!source) return // no refitting when exporting hand-painted masters
    const {bytes,width}=source
    const columns=[]
    for(let x=130;x<=1120;x++) {
        const opaque=y=>bytes[4*(x+y*width)+3]>176
        let top=90,bottom=260
        while(top<260 && !opaque(top)) top++
        while(bottom>top && !opaque(bottom)) bottom--
        if(bottom<=top) throw Error('Missing upper snowbank at column '+x)
        columns[x]={top,bottom}
    }
    return (out,k,u,ridge,alpha,grain)=>{
        if(alpha<=0) return
        const x=round(625+492*sin(.014*u+.32*sin(.043*u)+.026*sin(.17*u)))
        const {top,bottom}=columns[x]
        const v=clamp(.06+.86*ridge+.035*sin(.31*u+ridge*3))
        const j=4*(x+width*round(bottom+(top-bottom)*v))
        // A narrow occlusion band seats the blue underside on the metal.
        // The highlight runs along the curved crest, never on lone texels.
        const light=.23*clamp(ridge*4)+.77*ridge
        const fold=4.5*cos(.34*u-5*ridge)+9*(grain-.5)
        const texture=.61*bytes[j+3]/255
        const tint=(c,shade,lit)=>min(255,(shade+(lit-shade)*light)*(1-texture)+
            texture*bytes[j+c]+fold+9*ridge)
        over(out,k,tint(0,91,250),tint(1,123,253),tint(2,159,255),alpha)
    }
}

// Two scales of wind-sculpted relief, in UI units, independent of atlas size.
export function cornice(u) {
    const shoulder=sin(.108*u+.72*cos(.181*u))
    return .075*shoulder+.044*cos(.256*u)+.022*sin(.59*u)+.011*cos(1.13*u)
}
