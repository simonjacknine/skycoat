// The C60 V02 cornice detaches at the free end. Export only that
// corner, never the C60 portrait or its straight top snow bank.
import {mkdirSync,readFileSync} from 'node:fs'
import {bbfMedia} from './bbf_palette.mjs'
import {readTGA} from './pipeline/tga.mjs'
import {raster,writeTGA} from './pipeline/atlas.mjs'
const master=JSON.parse(readFileSync('docs/art/BetterBlizzFrames/Release/master.json'))
const media='Skycoat_Palettes/Media/', dir=bbfMedia+'BBFRelease/'
const [ox,oy,w,h]=master.window,[a,b]=master.seam
const [u,v]=master.upperFeather
const read=name=>readTGA(media+'Target/PortraitOnC60/'+name+'.tga')
const id=master.variant
for(const side of ['player','target']) mkdirSync(dir+side,{recursive:true})

function plane(name) {
    const src=read(name)
    if(src.readUInt16LE(12)!==master.canvas[0]||src.readUInt16LE(14)!==master.canvas[1])
        throw Error('C60 source changed: '+name)
    for(const side of ['player','target']) {
        const image=raster([w,h])
        for(let y=0;y<h;y++) for(let x=0;x<w;x++) {
            const i=18+4*((y+oy)*master.canvas[0]+ox+x)
            const p=4*(y*w+(side==='target'?x:w-x-1))
            const t=Math.max(0,Math.min(1,(b-x)/(b-a)))
            const s=Math.max(0,Math.min(1,(y-u)/(v-u)))
            const alpha=Math.round(src[i+3]*t*t*(3-2*t)*s*s*(3-2*s))
            if(alpha) image.bytes.set([src[i+2],src[i+1],src[i],alpha],p)
        }
        writeTGA(dir+side,name,image)
    }
}
for(let n=1;n<=9;n++) {
    plane('S02'+(n<9?'Grow'+n:'Full')+id)
    if(n<9) plane('R05Thaw'+n+id)
    plane('S04'+id+'Rest'+n)
}
for(const n of master.states.release) plane('S04'+id+'Crack'+n)
for(const n of master.states.repair) plane('S04'+id+'Repair'+n)

const book='S04'+id+'Motion',src=read(book)
const width=src.readUInt16LE(12),height=src.readUInt16LE(14)
const image=raster([width,height]),cw=width/master.flight.grid[0]
for(let y=0;y<height;y++) for(let x=0;x<width;x++) {
    const i=18+4*(y*width+x)
    const p=4*(y*width+x+cw-1-2*(x%cw))
    image.bytes.set([src[i+2],src[i+1],src[i],src[i+3]],p)
}
writeTGA(dir+'player',book,image)
