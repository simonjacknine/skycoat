// Run from the repository root with node --test tests/particles.mjs
import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {raster} from '../dev/atlas.mjs'
import {particles} from '../dev/particles.mjs'

const read = file=>JSON.parse(readFileSync(file))
const brushes=read('dev/particle_brushes.json')
const master=read('docs/art/PlayerFrame-Winter/master.json')
const player=read('docs/art/PlayerFrame-Winter/particles.json')
const map=read('docs/art/Minimap-Standardring/particles.json')

function intersects(zones,x,y) {
    return Object.values(zones).some(z=>z.length===3
        ? Math.hypot(x-z[0],y-z[1])<z[2]
        : x>=z[0] && y>=z[1] && x<=z[2] && y<=z[3])
}

for (const layout of [player,map]) {
    for (const [id,layer] of Object.entries(layout.layers)) {
        test(id+' uses the measured edge, leaves the UI clear and drops below the release point',()=>{
            const [columns,rows,frames,period]=layer.loop
            const [cw,ch]=layer.size
            const [left,top,w,h]=layer.box
            const data=readFileSync('Skycoat_Palettes/Media/Particles/'+id+'.tga')
            assert.equal(data.readUInt16LE(12),cw*columns)
            assert.equal(data.readUInt16LE(14),ch*rows)
            assert.equal(data.length,18+4*cw*ch*rows*columns)
            assert.equal(data[17],40)
            const zones=layout.protected || master.protected
            const [x0,y0]=layer.emitters[0].path
            let near=false,low=false
            for (let frame=0;frame<frames;frame++) {
                const offset=18+4*(cw*(frame%columns)+cw*columns*ch*Math.floor(frame/columns))
                for (let j=0;j<ch;j++) for (let i=0;i<cw;i++) {
                    if (!data[offset+4*(j*cw*columns+i)+3]) continue
                    assert(i>0 && j>0 && i<cw-1 && j<ch-1,'missing atlas gutter')
                    const x=left+(i+.5)*w/cw,y=top+(j+.5)*h/ch
                    assert(!intersects(zones,x,y),'intrusion into protected region')
                    near ||= Math.hypot(x-x0,y-y0)<5
                    low ||= y>y0+(id==='I04Chips' ? 23 : 55)
                }
            }
            assert(near && low)
            const draw=particles(layer,brushes,period)
            const a=raster(layer.size),b=raster(layer.size)
            draw(a,0)
            draw(b,period)
            assert.deepEqual(a.bytes,b.bytes,'loop boundary')
        })
    }
}

test('I04 adds chips only after the crack and retires them before the clip ends',()=>{
    const draw=particles(player.burst,brushes)
    for (const t of [0,.08,.23,.65]) {
        const cell=raster(master.break.cell)
        draw(cell,t)
        assert.equal(cell.bytes.some(v=>v>0),t===.23)
    }
})

test('custom materials follow slip, release, acceleration and expiry',()=>{
    const layer={box:[0,0,64,64],seed:123,emitters:[{brush:'custom',path:[4,8,12,8,18,8,24,8],
        slide:1,velocity:[0,0],gravity:64,life:2,count:1,radius:[1.6,1.6]}]}
    const draw=particles(layer,{custom:brushes.water})
    const poses=[.5,1,1.5,1.75,2].map(age=>{
        const tile=raster([64,64])
        draw(tile,age)
        let x=0,y=0,m=0
        for(let i=0;i<4096;i++){
            const a=tile.bytes[4*i+3]
            x+=(i%64+.5)*a
            y+=(Math.floor(i/64)+.5)*a
            m+=a
        }
        return m && [x/m,y/m]
    })
    assert(poses[0][0]<poses[1][0] && poses[0][1]===poses[1][1])
    assert.equal(poses[2][1],16)
    assert.equal(poses[3][1],26)
    assert.equal(poses[4],0)
})
