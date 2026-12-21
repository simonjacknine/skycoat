import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {readTexture} from './helpers/winter.mjs'
import {zones} from '../dev/wind_paths.mjs'

const read=file=>JSON.parse(readFileSync('docs/art/Fog/'+file))
const {profiles,anchors,columns,rows}=read('master.json')
const {tracks}=read(anchors)

for(const [id,profile] of Object.entries(profiles)) test(id+' H02 protects HUD contents in all eight cells and across the loop seam',()=>{
    const {box:[x0,y0,w,h],cell:[cw,ch]}=tracks[id]
    const {bytes,width,height}=readTexture(id+'H02','Skycoat_Palettes/Media/Fog/')
    assert.deepEqual([width,height,columns*rows],[cw*columns,ch*rows,8])
    const frames=Array.from({length:8},()=>new Uint8Array(cw*ch))
    for(let i=0;i<8;i++){
        const frame=frames[i]
        for(let y=0;y<ch;y++) for(let x=0;x<cw;x++) {
            const a=bytes[4*((Math.floor(i/columns)*ch+y)*width+i%columns*cw+x)+3]
            if(!a) continue
            const u=x0+(x+.5)*w/cw,v=y0+(y+.5)*h/ch
            const protectedUI=Object.values(zones[id]||{}).some(([p,q,r,b])=>
                b===undefined?Math.hypot(u-p,v-q)<=r:u>=p&&u<=r&&v>=q&&v<=b)
            assert(!protectedUI&&v<(profile.protectBelow??Infinity))
            assert(x&&y&&x<cw-1&&y<ch-1&&a<=90)
            frame[y*cw+x]=a
        }
        assert(Math.max(...frame)>30)
    }
    const change=frames.map((a,i)=>a.reduce((sum,v,j)=>sum+Math.abs(v-frames[(i+1)%8][j]),0))
    assert(Math.min(...change)>0&&change[7]<1.5*Math.max(...change.slice(0,7)))
})
