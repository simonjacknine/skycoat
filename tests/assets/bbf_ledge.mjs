import test from 'node:test'
import assert from 'node:assert/strict'
import {readTGA} from '../../dev/pipeline/tga.mjs'

const root=new URL('../../Skycoat_BetterBlizzFrames/Media/BBFLedge/',import.meta.url)
for(const [kind,count] of [['S02Grow',9],['S02Thaw',9],['D02P',8],['D03P',8]]) {
    test(kind+' keeps two shoulders, a continuous seat and room for both floating names',()=>{
        let last=0
        for(let stage=1;stage<=count;stage++) {
            const name=kind.startsWith('S02')&&stage===count?'S02Full':kind+stage
            const tga=readTGA(new URL(name+'.tga',root))
            const w=tga.readUInt16LE(12),h=tga.readUInt16LE(14)
            assert.deepEqual([w,h],[256,32])
            const peaks=[0,0]
            let mass=0
            for(let x=0;x<w;x++) {
                const u=(x+.5)/w
                let seat=0
                for(let y=0;y<h;y++) {
                    const a=tga[21+4*(y*w+x)]
                    if(!a) continue
                    assert.ok(x&&y&&x<w-1&&y<h-1,name+' clips an edge')
                    mass+=a
                    const z=12-16*(y+.5)/h
                    if(Math.abs(z)<.5) seat=Math.max(seat,a)
                    if(a<35) continue
                    if(u>=.14&&u<=.86) assert.ok(z<=1.4,name+' obstructs the name at '+u)
                    const index=u>.5?1:0
                    peaks[index]=Math.max(peaks[index],z)
                }
                if(stage===count&&u>.04&&u<.96) assert.ok(seat>30,name+' gap at '+u)
            }
            assert.ok(mass>last,name+' failed to gain mass')
            last=mass
            if(stage===count) for(const peak of peaks) assert.ok(peak>=6&&peak<=10,name+' shoulder '+peak)
        }
    })
}
