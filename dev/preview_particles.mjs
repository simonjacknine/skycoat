// Both native layouts on the same weather clock. Only the exterior studio
// background is keyed out. The studio does not capture map terrain.
import { mkdirSync,readFileSync } from 'node:fs'
import { execFileSync,spawn } from 'node:child_process'
import { once } from 'node:events'
import { capture,player,compose } from './profile_preview.mjs'

const out=process.argv[2] || '/tmp/skycoat-particles'
mkdirSync(out,{recursive:true})
const fps=24,seed=6257
const trace=capture(fps,seed,false,true).map(f=>f.split('|'))
const left=trace.map(f=>f[0]),right=trace.map(f=>f[1])
const dir='docs/art/Minimap-Standardring/'
const ref=JSON.parse(readFileSync(dir+'reference.json'))
const box=ref.rendererAnchor.studioPixelRange
const size=player.h,w=player.w+size,h=player.h
const ox=(size-box.width)/2,oy=(size-box.height)/2+29
const raw=execFileSync('magick',[dir+ref.capture.original.filename,'-crop',
    size+'x'+size+'+'+(box.left-ox)+'+'+(box.top-oy),'+repage','-depth','8','rgb:-'])
const base=Buffer.from(raw)
const ring={base,raw,w:size,h:size,ox,oy,px:box.width/ref.rendererAnchor.widthUI}
for (let i=0;i<base.length;i+=3) {
    const x=i/3%size,y=Math.floor(i/(3*size)),r=Math.hypot(x-size/2,y-size/2)
    if (y>=25 && y<55 && x>105 && x<437) continue
    const excess=base[i+1]-Math.max(base[i],base[i+2])
    if (excess<15) continue
    const a=Math.min(1,(excess-15)/188),light=Math.exp(-((r/210)**2))
    base[i]=base[i]*(1-a)+a*(9+19*light)
    base[i+1]=(base[i+1]-excess)*(1-a)+a*(17+32*light)
    base[i+2]=base[i+2]*(1-a)+a*(31+40*light)
}
function scene(i,original=false) {
    const a=compose(i,original?player.raw:player.base,left)
    const b=compose(i,original?raw:base,right,ring)
    const rgb=Buffer.alloc(w*h*3)
    for (let j=0;j<h;j++) {
        a.copy(rgb,j*w*3,j*player.w*3,(j+1)*player.w*3)
        b.copy(rgb,(j*w+player.w)*3,j*size*3,(j+1)*size*3)
    }
    return rgb
}
function snapshot(name,t,original=false) {
    execFileSync('magick',['-size',w+'x'+h,'-depth','8','rgb:-','-strip',out+'/'+name+'.png'],
        {input:scene(Math.round(fps*t),original)})
}
snapshot('Overlay',8.4,true)
for (const [i,t] of [6.9,7.54,8.4,8.79,11.44,15.2].entries()) snapshot('Particles'+(i+1),t)
execFileSync('magick',['montage',...[1,2,3,4,5,6].map(i=>out+'/Particles'+i+'.png'),
    '-tile','2x3','-geometry','804x304+4+4','-background','#08121e',out+'/Skycoat-Partikel.png'])
if (process.argv.includes('--movie')) {
    const encoder=spawn('ffmpeg',['-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',w+'x'+h,
        '-r',fps,'-i','-','-an','-vcodec','libx264','-preset','veryfast','-crf','15','-pix_fmt','yuv420p',
        '-movflags','+faststart',out+'/Skycoat-Partikel.mp4'],{stdio:['pipe','inherit','inherit']})
    for (let i=0;i<20*fps;i++) {
        if (!encoder.stdin.write(scene(i))) await once(encoder.stdin,'drain')
    }
    encoder.stdin.end()
    if ((await once(encoder,'close'))[0]!==0) throw Error('ffmpeg failed')
}
