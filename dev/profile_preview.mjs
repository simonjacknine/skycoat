// Offline preview of the poses emitted by the Lua 5.1 driver.
import { readFileSync } from 'node:fs'
import { execFileSync, spawn } from 'node:child_process'
import {once} from 'node:events'
import assert from 'node:assert/strict'
import {readMotionBLP} from './motion_blp.mjs'
const master=JSON.parse(readFileSync('docs/art/PlayerFrame-Winter/master.json'))
export function capture(fps,sceneSeed,earlyThaw=false,withRing=false,scene='winter',tier=2) {
    const bridge = `from lupa.lua51 import LuaRuntime
import sys
run = LuaRuntime().execute
print(run('return assert(loadfile("dev/trace_playerframe_winter.lua"))(...)',
          int(sys.argv[1]), int(sys.argv[2]), sys.argv[3] == 'early', sys.argv[4] == 'ring',sys.argv[5],int(sys.argv[6])))`
    return execFileSync(process.env.PYTHON || 'python3',
        ['-c',bridge,String(fps),String(sceneSeed),earlyThaw ? 'early' : 'regular',withRing ? 'ring' : 'player',scene,String(tier)],
        // A 24 fps trace with the ring, unit frame and header exceeds 1 MiB.
        {encoding:'utf8',maxBuffer:8<<20}).replace(/\r?\n$/,'').split(/\r?\n/)
}
export function studioPlayer(left=1674,top=804,width=448,height=272) {
    const scale=2, w=width*scale, h=height*scale
    const px=master.pixelsPerUI*scale
    const ox=(master.topLeftPx[0]-left)*scale, oy=(master.topLeftPx[1]-top)*scale
    const raw=execFileSync('magick',['docs/art/PlayerFrame-Winter/'+master.reference,'-crop',width+'x'+height+'+'+left+'+'+top,
        '+repage','-resize',scale*100+'%','-depth','8','rgb:-'],{maxBuffer:w*h*3+1024})
    const base=Buffer.from(raw)
    // Replace only exterior studio green in the video. Keep the shot in the proof.
    for (let i=0;i<base.length;i+=3) {
        const x=(i/3%w-ox)/px, y=(Math.floor(i/3/w)-oy)/px
        if ((x>60 && x<193 && y>11 && y<59) || Math.hypot(x-36,y-35)<31 || Math.hypot(x-15,y-59)<14) continue
        const excess=base[i+1]-Math.max(base[i],base[i+2])
        if (excess<15) continue
        const a=Math.min(1,(excess-15)/188)
        const light=Math.exp(-(((x-94)/125)**2+((y-39)/69)**2))
        base[i]=base[i]*(1-a)+a*(9+19*light)
        base[i+1]=(base[i+1]-excess)*(1-a)+a*(17+32*light)
        base[i+2]=base[i+2]*(1-a)+a*(31+40*light)
    }
    return {base,raw,w,h,ox,oy,px}
}
export const player=studioPlayer()
const textures=new Map()
function load(path) {
    if (!textures.has(path)) {
        if(path.startsWith('Motion/')) {
            const sheet=readMotionBLP('Skycoat_Palettes/Media/'+path+'.blp')
            textures.set(path,sheet)
            return sheet
        }
        const d=readFileSync('Skycoat_Palettes/Media/'+path+'.tga')
        const width=d.readUInt16LE(12),height=d.readUInt16LE(14)
        if (d[2]!==2 || d[16]!==32 || d[17]!==40 || d.length!==18+4*width*height) throw Error(path)
        textures.set(path,{width,height,d})
    }
    return textures.get(path)
}
export function compose(frame,back,frames,geometry=player) {
    const {w,h,ox,oy,px}=geometry
    const rgb=Buffer.from(back)
    for (const pose of (frames[frame]||'').split(';')) {
        if (!pose) continue
        const [path,...args]=pose.split(',')
        const [x,y,width,height,opacity,cell,cols,rows,r,g,b]=args.map(Number)
        const tint=[b,g,r]
        const {width:tw,height:th,d}=load(path)
        const cw=tw/cols,ch=th/rows
        const left=ox+x*px,top=oy+y*px
        const origin=18+4*(cell%cols*cw+Math.floor(cell/cols)*ch*tw)
        for(let j=Math.max(0,Math.ceil(top-.5)); j<Math.min(h,top+height*px-.5); j++){
            const v=Math.max(0,Math.min(ch-1.00001,(j+.5-top)*ch/(height*px)-.5))
            const v0=Math.floor(v),t=v-v0
            for(let i=Math.max(0,Math.ceil(left-.5)); i<Math.min(w,left+width*px-.5); i++){
                const u=Math.max(0,Math.min(cw-1.00001,(i+.5-left)*cw/(width*px)-.5))
                const u0=Math.floor(u),s=u-u0
                const p=origin+(v0*tw+u0)*4,q=p+4*tw
                if (!(d[p+3]|d[p+7]|d[q+3]|d[q+7])) continue
                const a=(1-s)*(1-t)*d[p+3]*opacity/255,b=s*(1-t)*d[p+7]*opacity/255
                const c=(1-s)*t*d[q+3]*opacity/255,e=s*t*d[q+7]*opacity/255
                const o=(j*w+i)*3
                for(let k=0;k<3;k++){
                    rgb[o+2-k]=Math.round(rgb[o+2-k]*(1-a-b-c-e)+tint[k]*(a*d[p+k]+b*d[p+4+k]+c*d[q+k]+e*d[q+4+k]))
                }
            }
        }
    }
    return rgb
}

export async function encodeMovie(out,size,fps,count,render) {
    const ff=spawn('ffmpeg',['-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',size,
        '-r',fps,'-i','-','-an','-vcodec','libx264','-preset','veryfast','-crf','14','-pix_fmt','yuv420p',
        '-movflags','+faststart',out],{stdio:['pipe','inherit','inherit']})
    for(let i=0;i<count;i++) {
        if(!ff.stdin.write(render(i))) await once(ff.stdin,'drain')
    }
    ff.stdin.end()
    assert.equal((await once(ff,'close'))[0],0)
}

export function renderMovie({out,frames,compare,base,geom,fps,banner}) {
    const {w,h}=geom
    const size=compare?(2*w)+'x'+(h+80):w+'x'+h
    const canvas=compare && execFileSync('magick',['-size',(w*2)+'x80','xc:#091522',...banner,'-depth','8','rgb:-'])
    return encodeMovie(out,size,fps,frames.length,i=>{
        let img=compose(i,base,frames,geom)
        if(compare) {
            const right=compose(i,base,compare,geom)
            const both=Buffer.alloc(2*w*(h+80)*3)
            canvas.copy(both)
            for(let j=0;j<h;j++) {
                const p=canvas.length+j*w*6
                img.copy(both,p,j*w*3,(j+1)*w*3)
                right.copy(both,p+w*3,j*w*3,(j+1)*w*3)
            }
            img=both
        }
        return img
    })
}
