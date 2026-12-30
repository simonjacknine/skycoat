import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,readdirSync} from 'node:fs'
import {readMotionBLP} from '../../dev/motion_blp.mjs'
import {readTGA} from '../../dev/pipeline/tga.mjs'

const {profiles}=JSON.parse(readFileSync('docs/art/Sand/master.json'))
const cells=new Map()
for(const [id,p] of Object.entries(profiles)) {
    cells.set(id,p.cell)
    for(const half of p.splits||[]) cells.set(half,[p.cell[0]/2,p.cell[1]])
}

// A transparent gutter can still leave a ruler-straight dust cloud.
// Count the lowest visible texel in each column across the heavy loop.
function checkGust(name,d,width,height,w,h) {
    const ends=Array(h).fill(0)
    let visible=0
    for(let y=0;y<height;y+=h) for(let x=0;x<width;x+=w) {
        let mass=0
        for(let i=0;i<w;i++) {
            let bottom=-1
            for(let j=0;j<h;j++) {
                const a=d[21+4*((y+j)*width+x+i)]
                mass+=a
                if(a>15) bottom=j
            }
            if(bottom>=0) { ends[bottom]++; visible++ }
        }
        assert.ok(mass>=20*w*h,name+' faint or missing gust at '+[x,y])
    }
    const flat=Math.max(...ends)/visible
    assert.ok(flat<=.45,name+' flat lower edge across '+(flat*100).toFixed(1)+'% of visible columns')
}

// Inspect the shipped pixels, including BC3 quantization on the tiny flanks.
// The gutter alone cannot catch a hard ridge one texel further inside.
test('D01 dust and spills keep a soft silhouette in every cell and density',()=>{
    for(const folder of ['Sand','Motion/Sand']) {
        const root='Skycoat_Palettes/Media/'+folder+'/'
        for(const name of readdirSync(root).filter(name=>name.includes('D01'))) {
            const [w,h]=cells.get(name.split('D01')[0])
            const book=name.endsWith('.blp')?readMotionBLP(root+name):null
            const d=book?book.d:readTGA(root+name)
            const width=book?book.width:d.readUInt16LE(12)
            const height=book?book.height:d.readUInt16LE(14)
            if(/^(GridB?|Head)D01(\.tga|V\d+\.blp)$/.test(name)) checkGust(name,d,width,height,w,h)
            let shoulder=0,jump=0
            for(let y=0;y<height;y++) for(let x=0;x<width;x++) {
                const k=21+4*(y*width+x),a=d[k]
                if(!a) continue
                const edge=Math.min(x%w,w-1-x%w,y%h,h-1-y%h)
                if(!edge) assert.fail(name+' lost its transparent gutter at '+[x,y])
                if(edge===1) shoulder=Math.max(shoulder,a)
                // Every local peak, including an isolated grain, needs a
                // visible transition instead of an opaque single-pixel step.
                jump=Math.max(jump,a-d[k-4],a-d[k+4],a-d[k-4*width],a-d[k+4*width])
            }
            assert.ok(shoulder<=(h===8?40:20),name+' inner edge alpha '+shoulder)
            assert.ok(jump<=.8*255,name+' one-texel alpha step '+jump)
        }
    }
})
