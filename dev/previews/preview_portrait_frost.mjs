// Compare the native references with the actual Lua poses. The C60 Studio
// capture has an empty portrait. Keep the unmodified source under the effect.
import {readFileSync,mkdirSync} from 'node:fs'
import {execFileSync} from 'node:child_process'
import {compose,encodeMovie} from './profile_preview.mjs'

const out=process.argv[2]||'/tmp/skycoat-portrait-frost'
mkdirSync(out,{recursive:true})
const fps=24
const trace=execFileSync(process.env.PYTHON||'python3',['-c',
    'from lupa.lua51 import LuaRuntime; print(LuaRuntime().execute(\'return assert(loadfile("dev/previews/trace_portrait_frost.lua"))(...)\','+fps+'))'
],{encoding:'utf8'}).trim().split(/\r?\n/).map(line=>line.split('|'))
const w=304,h=304
const portraits=['Player','Target'].map((name,column)=>{
    const dir='docs/art/PortraitFrost/'+name+'/'
    const ref=JSON.parse(readFileSync(dir+'master.json'))
    const [x,y]=ref.originPx
    const [cx,cy]=ref.aperture
    const left=Math.round(x+cx*ref.pixelsPerUI-w/4),top=Math.round(y+cy*ref.pixelsPerUI-h/4)
    const raw=execFileSync('magick',[dir+ref.reference,'-crop',w/2+'x'+h/2+'+'+left+'+'+top,
        '+repage','-resize','200%','-depth','8','rgb:-'])
    const geom={w,h,ox:(x-left)*2,oy:(y-top)*2,px:2*ref.pixelsPerUI}
    const poses=trace.map(pair=>pair[column])
    return index=>compose(index,raw,poses,geom)
})
function grid(rows) {
    const stride=w*rows[0].length*3
    const bytes=Buffer.alloc(stride*h*rows.length)
    rows.forEach((cols,row)=>cols.forEach((image,col)=>{
        for(let j=0;j<h;j++) image.copy(bytes,(row*h+j)*stride+col*w*3,j*w*3,(j+1)*w*3)
    }))
    return bytes
}
const at=[0,2.4,4.2,7.1]
const sheet=grid(portraits.map(render=>at.map(t=>render(Math.round(fps*t)))))
const rgba=Buffer.alloc(w*h*at.length*2*4,255)
for(let i=0,j=0;i<sheet.length;i+=3,j+=4) sheet.copy(rgba,j,i,i+3)
execFileSync('magick',['-size',w*at.length+'x'+2*h,'-depth','8','rgba:-','-strip','PNG32:'+out+'/studio.png'],{input:rgba})
await encodeMovie(out+'/studio.mp4',2*w+'x'+h,fps,trace.length,i=>grid([portraits.map(render=>render(i))]))
