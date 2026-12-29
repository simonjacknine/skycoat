import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {readTexture} from '../helpers/winter.mjs'
import {readMotionBLP} from '../../dev/motion_blp.mjs'
import {zones} from '../../dev/wind_paths.mjs'

const {profiles,columns,rows}=JSON.parse(readFileSync('docs/art/Fog/master.json'))
const media='Skycoat_Palettes/Media/'
const count=columns*rows

for(const [id,p] of Object.entries(profiles)) test(id+' H02 protects the HUD and rolls smoothly across all three books',()=>{
    const [x0,y0,w,h]=p.box,[cw,ch]=p.cell
    assert.equal(count,128)
    assert(p.seconds>=6 && count/p.seconds>=17)
    const excluded=new Uint8Array(cw*ch)
    for(let j=0;j<ch;j++) for(let i=0;i<cw;i++) {
        const x=x0+(i+.5)*w/cw,y=y0+(j+.5)*h/ch
        excluded[j*cw+i]=!i||!j||i===cw-1||j===ch-1||y>=p.protectBelow||
            Object.values(zones[id]||{}).some(([a,b,c,d])=>d===undefined?
                Math.hypot(x-a,y-b)<=c:x>=a&&x<=c&&y>=b&&y<=d)
    }
    const firstFrames=[],lastFrames=[]
    for(let variant=1;variant<=3;variant++){
        const name=id+'H02'
        const image=variant===1?readTexture(name,media+'Fog/'):
            readMotionBLP(media+'Motion/Fog/'+name+'V'+variant+'.blp')
        const {width,height}=image,bytes=image.bytes||image.d.subarray(18)
        assert.deepEqual([width,height],[cw*columns,ch*rows])
        let previous,peak=0,jump=0
        for(let i=0;i<count;i++){
            const offset=Math.floor(i/columns)*ch*width+i%columns*cw
            const frame=new Uint8Array(cw*ch)
            let change=0,maximum=0
            for(let y=0;y<ch;y++) for(let x=0;x<cw;x++){
                const k=y*cw+x,a=bytes[4*(offset+y*width+x)+3]
                if(a && excluded[k]) assert.fail('protected UI or gutter at '+[variant,i,x,y,a])
                frame[k]=a
                maximum=Math.max(maximum,a)
                if(previous) {
                    const d=Math.abs(previous[k]-a)
                    change+=d
                    jump=Math.max(jump,d)
                }
            }
            assert(maximum>30 && maximum<=90,'opacity '+maximum)
            peak=Math.max(peak,maximum)
            if(!previous) firstFrames.push(frame)
            else assert(change>0,'duplicated pose '+i)
            previous=frame
        }
        lastFrames.push(previous)
        assert(peak>=68 && jump<=(variant===1?9:24),'peak '+peak+', frame delta '+jump)
    }
    // A native wrap may select any other variant, even after a delayed load.
    for(const a of lastFrames) for(const b of firstFrames) {
        let delta=0
        for(let i=0;i<a.length;i++) delta=Math.max(delta,Math.abs(a[i]-b[i]))
        assert(delta<=22,'loop discontinuity '+delta)
    }
})
