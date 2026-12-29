// Rebuild the editable S02 material and delay planes before running the
// portable snow exporter. Both S04 and R05 then inherit the exact same edge.
import {execFileSync} from 'node:child_process'
import {readFileSync} from 'node:fs'
import {over,pixels,raster} from './pipeline/atlas.mjs'
import {unitCrown} from './unit_crown.mjs'

const root='docs/art/PlayerFrame-S02/'
const read=file=>JSON.parse(readFileSync(file))
const {rim:[cx,cy,contact],contacts:[top],end}=read(root+'../PlayerFrame-Surface/master.json').contact
const {player:{contact:{variants}}}=read(root+'../ImmersiveHUD/master.json').profiles
for(const name of variants) {
    const dir=root+(name==='V01'?'':name+'/')
    const {canvas,anchor,crown,material,growth,thaw}=read(dir+'master.json')
    const {widthPx:w,heightPx:h,widthUI,heightUI}=canvas
    const sheets=[material,growth.mask,thaw.mask].map(file=>({file,...raster([w,h])}))
    const ring={center:[cx,cy],contact},rail={top,end}
    pixels(sheets[0],(i,j,k)=>{
        const x=anchor.x+(i+.5)*widthUI/w,y=-anchor.y+(j+.5)*heightUI/h
        const sample=unitCrown(ring,rail,crown,x,y)
        if(!sample) return
        const {alpha,rgb,delay,wet}=sample
        over(sheets[0].bytes,k,...rgb,alpha)
        for(const [plane,d] of [[sheets[1],delay],[sheets[2],wet]])
            over(plane.bytes,k,255*d,255*d,255*d,alpha)
    })
    for(const {bytes,file} of sheets)
        execFileSync('magick',['-size',w+'x'+h,'-depth','8','rgba:-','-strip','PNG32:'+dir+file],{input:bytes})
}
