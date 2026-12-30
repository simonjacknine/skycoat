// Shared offline I05 compiler. The contour and seam are provided by the layout.
// The crack, retained matter and detached piece have one origin and canvas.
import {readFileSync} from 'node:fs'
import assert from 'node:assert/strict'
import {copy,over,pasteCell,pixels,raster} from './pipeline/atlas.mjs'
import {particles} from './particles.mjs'

const {abs,min,max,sin,cos,round}=Math
const clamp=t=>max(0,min(1,t))

// Both distances are in UI units, measured from the detached and metal edges.
// The cloudy shoulder gives way to a clearer core and a thin reflected rim.
// Keep the full silhouette for Cut, including the translucent ends.
export function frostedPlate(bytes,k,free,attached,t) {
    const u=free/(free+attached)
    const fold=sin(21*t+4*u)+.42*cos(39*t-6*u)
    const root=clamp(1.15-attached*.43+.12*fold)
    const cap=clamp(1.15-t*4.4+.12*fold)
    const rim=clamp(1.65-free*1.15)
    const sheen=clamp(1-abs(u-.29-.1*fold)*7)
    const light=clamp(.26+.22*fold+.17*cos(9*u+3*t)+.43*cap+.22*root)
    const fade=(.18+.82*clamp(min(t,1-t)*9))*(.28+.72*clamp(free))
    over(bytes,k,103+103*light,149+79*light,193+53*light,fade*(.54+.19*light))
    over(bytes,k,228,240,251,fade*clamp(.68*root+.58*cap+.33*sheen))
    over(bytes,k,248,251,255,fade*rim*(.52+.4*light))
}

export function bakePlate({plate,intact,cut,plane,save,safe,seamAt,centerAt}) {
    const crack=copy(intact)
    pixels(intact,(_,__,k)=>{
        if(!intact.bytes[k+3]) return
        const a=crack.bytes[k+3]
        over(crack.bytes,k,14,59,103,.96*cut.bytes[k+1]/255)
        over(crack.bytes,k,231,251,255,.97*cut.bytes[k+2]/255)
        crack.bytes[k+3]=a
    })
    function side(right) {
        const result=copy(crack)
        pixels(result,(_,__,k)=>{
            if((cut.bytes[k]===255)!==right) result.bytes.fill(0,k,k+4)
        })
        return result
    }
    const rest=plane('Rest',plate.size,()=>side(false))
    const fragment=plane('Fragment',plate.size,()=>side(true))
    const paintedCrack=plane('Crack',plate.size,()=>crack)
    assert(paintedCrack.bytes.equals(crack.bytes),'inconsistent editable crack layer')
    function plateAsset(name,image) {
        safe(image,plate)
        save(plate.id+name,image)
    }
    plateAsset('Intact',intact)
    plateAsset('RestFull',rest)
    function exposed(source,n,wet=false) {
        const result=copy(source)
        pixels(result,(x,y,k)=>{
            const run=clamp(.29+.29*sin(.123*y)+.16*cos(y*.48)+.39*abs(x-centerAt(y))/13)
            const a=clamp((n/4-run)*4)*min(1,.17+n*.25)
            if(wet) over(result.bytes,k,95,148,185,.24)
            result.bytes[k+3]=round(source.bytes[k+3]*a*(wet?.74:1))
        })
        return result
    }
    for(let n=1;n<=3;n++) {
        const small=exposed(rest,n)
        plateAsset('Rest'+n,small)
        plateAsset('Grow'+n,n===1?small:exposed(intact,n))
        plateAsset('Thaw'+n,n===1?small:exposed(intact,n,true))
        const repaired=copy(rest)
        pixels(repaired,(x,y,k)=>{
            if(!intact.bytes[k+3]) return
            // A slim side shell must still have a visible last repair pose.
            const reach=plate.repairWidthPx??13
            const t=clamp((n*.25-(plate.side || 1)*(x-seamAt(y))/reach)*3.3)
            // TGA stores straight alpha. At a bare seam fade coverage alone,
            // otherwise the returning ice picks up a charcoal band.
            if(!rest.bytes[k+3]) intact.bytes.copy(repaired.bytes,k,k,k+3)
            for(let c=0;c<4;c++) repaired.bytes[k+c]=round(repaired.bytes[k+c]*(1-t)+intact.bytes[k+c]*t)
        })
        plateAsset('Repair'+n,repaired)
    }
    plateAsset('Thaw4',exposed(intact,4,true))

    function trajectory(frame) {
        const keys=plate.pathPx
        const i=keys.findIndex(key=>key[0]>=frame)
        if(i===0) return keys[0].slice(1)
        const a=keys[i-1],b=keys[i],t=(frame-a[0])/(b[0]-a[0])
        return a.slice(1).map((v,index)=>v+(b[index+1]-v)*t)
    }
    const [cols,rows,frames]=plate.book
    const [w,h]=plate.size
    const atlas=raster([w*cols,h*rows])
    const spray=particles({...plate.chips,box:plate.box},JSON.parse(readFileSync('dev/particle_brushes.json')))
    const [cx,cy]=plate.pivotPx
    const pathUI=[]
    for(let frame=0;frame<frames;frame++) {
        const [dx,dy,degrees]=trajectory(frame)
        pathUI.push([frame,dx*plate.box[2]/w,-dy*plate.box[3]/h,degrees])
        const tile=raster(plate.size)
        const angle=degrees*Math.PI/180
        pixels(tile,(i,j,k)=>{
            const x=i-cx-dx,y=j-cy-dy
            const u=round(cx+x*cos(angle)+y*sin(angle)),v=round(cy+y*cos(angle)-x*sin(angle))
            if(u<0||u>=w||v<0||v>=h) return
            const pos=4*(u+v*w)
            fragment.bytes.copy(tile.bytes,k,pos,pos+4)
        })
        spray(tile,plate.seconds*frame/frames)
        safe(tile,plate)
        if(frame<=3) {
            const joined=copy(rest)
            pixels(joined,(_,__,k)=>{
                over(joined.bytes,k,tile.bytes[k],tile.bytes[k+1],tile.bytes[k+2],tile.bytes[k+3]/255)
                assert.equal(joined.bytes[k+3],intact.bytes[k+3])
            })
            assert(joined.bytes.equals(crack.bytes),'rest + fragment differs from the cracked pose')
            for(const light of [12,240]) {
                function composite(image) {
                    const b=image.bytes
                    return b.map((v,k)=>round(light+(v-light)*b[k-k%4+3]/255))
                }
                assert(composite(joined).equals(composite(crack)))
            }
        }
        pasteCell(atlas,tile,cols,frame)
    }
    save(plate.id+'Motion',atlas)
    return pathUI
}
