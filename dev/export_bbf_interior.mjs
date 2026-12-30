// Reuse the native editable HUD planes and all their growth masks.
// Run after export_immersive_hud.mjs when the shared master changes.
import {mkdirSync,readFileSync} from 'node:fs'
import {bbfMedia} from './bbf_palette.mjs'
import {readTGA} from './pipeline/tga.mjs'
import {raster,writeTGA} from './pipeline/atlas.mjs'
import {featherMotion} from './motion_edges.mjs'

const dir='docs/art/BetterBlizzFrames/Interior/'
const json=path=>JSON.parse(readFileSync(path))
const {source,xRange,contacts,logicalSize,layers,rim}=json(dir+'master.json')
const {box:[x0,y0,w,h]}=json(dir+source).profiles.player
const media='Skycoat_Palettes/Media/Immersive/'
const interior=bbfMedia+'Immersive/BBF'
mkdirSync(interior,{recursive:true})
function landmark(y) {
    const k=contacts.findIndex(([edge])=>edge>=y)
    const [top,a]=contacts[k-1], [bottom,b]=contacts[k]
    return a+(b-a)*(y-top)/(bottom-top)
}

function exportBook({size:[width,height],cells:[cols,rows]=[1,1]},name) {
    const d=readTGA(media+'HUD/Player'+name+'.tga')
    const stride=d.readUInt16LE(12),cw=stride/cols,ch=d.readUInt16LE(14)/rows
    const {round,floor,min}=Math
    const out=raster([width*cols,height*rows]), dest=out.bytes
    for(let y=0;y<height;y++) {
        const v=landmark((y+.5)*logicalSize[1]/height)
        const py=(v-y0)*ch/h-.5, j=floor(py), t=py-j
        for(let x=0;x<width;x++) {
            const u=xRange[0]+(x+.5)*(xRange[1]-xRange[0])/width
            const px=(u-x0)*cw/w-.5, i=floor(px), s=px-i
            const fade=min(1,(x+.5)/2,(width-x-.5)/2,(y+.5)/2,(height-y-.5)/2)
            // Interpolate premultiplied samples within one cell only.
            const weights=[(1-s)*(1-t),s*(1-t),(1-s)*t,s*t]
            if(i<0||j<0||i+1>=cw||j+1>=ch) throw Error(name+' outside cell')
            for(let r=0;r<rows;r++) for(let c=0;c<cols;c++) {
                const src=18+4*((r*ch+j)*stride+c*cw+i)
                const p=4*((r*height+y)*out.width+c*width+x)
                let a=0,red=0,green=0,blue=0
                for(let k=0;k<4;k++) {
                    const q=src+4*((k&1)+(k>=2?stride:0)), alpha=weights[k]*d[q+3]
                    a+=alpha
                    red+=alpha*d[q+2]; green+=alpha*d[q+1]; blue+=alpha*d[q]
                }
                if(round(a*fade)) {
                    dest[p]=round(red/a); dest[p+1]=round(green/a)
                    dest[p+2]=round(blue/a); dest[p+3]=round(a*fade)
                }
            }
        }
    }
    if(cols>1) featherMotion(out,cols,rows,name==='Streams'?'bead':'particle')
    else {
        // The circular glass keeps its own aspect ratio even when the
        // health bar moves. Clear both badges on the mirrored target.
        const n=rim.size,arc=raster([n,n]),[cx,cy]=rim.centre,[inner,outer]=rim.radii
        for(let y=0;y<n;y++) for(let x=0;x<n;x++) {
            const dx=((x+.5)/n-.5)*66,dy=((y+.5)/n-.5)*66,r=Math.hypot(dx,dy)
            const u=cx+dx,v=cy+dy
            const clear=([a,b,d])=>(Math.hypot(u-a,v-b)-d)/2
            const mask=min(1,(r-inner)/4,(outer-r)/2,clear(rim.level),clear(rim.badge))
            if(mask<=0) continue
            const i=floor((u-x0)*cw/w),j=floor((v-y0)*ch/h)
            if(i<0||j<0||i>=cw||j>=ch) continue
            const p=18+4*(j*stride+i),q=4*(y*n+x),a=round(mask*d[p+3])
            if(a) arc.bytes.set([d[p+2],d[p+1],d[p],a],q)
        }
        writeTGA(interior,'PortraitFrost'+name,arc)
    }
    writeTGA(interior,name,out)
}
for(const layer of layers) {
    if(layer.cells) exportBook(layer,layer.id)
    else {
        for(let i=1;i<layer.stages;i++) for(const step of ['Grow','Thaw']) exportBook(layer,layer.id+step+i)
        exportBook(layer,layer.id+'Full')
    }
}
