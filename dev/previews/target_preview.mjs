// Use the measured C60 studio crop and replace only exterior green in previews.
import {readFileSync} from 'node:fs'
import {execFileSync} from 'node:child_process'

export const dir='docs/art/TargetFrame-PortraitOn-C60/'
const ref=JSON.parse(readFileSync(dir+'reference.json'))
const studio=JSON.parse(readFileSync(dir+ref.studioExport))
const box=studio.regions.find(entry=>entry.id===ref.rendererAnchor.studioRegion).previewPx
const w=1024,h=560,left=1662,top=952,scale=2
const size=w+'x'+h
const px=(box.right-box.left)*scale/ref.rendererAnchor.widthUI
const ox=(box.left-left)*scale,oy=(box.top-top)*scale
const raw=execFileSync('magick',[dir+ref.capture.original.filename,'-crop',w/scale+'x'+h/scale+'+'+left+'+'+top,
    '+repage','-resize',size,'-depth','8','rgb:-'],{maxBuffer:2<<20})
const base=Buffer.from(raw)
for(let j=0;j<h;j++) for(let i=0;i<w;i++) {
    const k=3*(j*w+i),green=base[k+1]-Math.max(base[k],base[k+2])
    if(green<16) continue
    const x=(i-ox)/px,y=(j-oy)/px
    if(x>=4 && x<=125 && y>=11 && y<54) continue
    const t=Math.min(1,(green-16)/198)
    const light=Math.exp(-(((x-94)/125)**2+((y-39)/69)**2))
    base[k]=base[k]*(1-t)+t*(6+17*light)
    base[k+1]=(base[k+1]-green)*(1-t)+t*(11+29*light)
    base[k+2]=base[k+2]*(1-t)+t*(21+41*light)
}
export const target={w,h,px,ox,oy,raw,base}
