import {test} from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,readdirSync} from 'node:fs'
import {readTexture} from '../helpers/winter.mjs'

const dir='docs/art/ImmersiveChat/',media='Skycoat_Palettes/Media/Immersive/Chat/'
const master=JSON.parse(readFileSync(dir+'master.json'))
const lua=readFileSync('Skycoat_Palettes/Blizzard/ImmersiveChat.lua','utf8')
const deposits=master.layers.filter(layer=>layer.stages)
const drops=master.layers.find(layer=>layer.class==='meltwater')
const flakes=master.layers.find(layer=>layer.class==='snowfall')

test('Immersive chat uses the existing sill and five shared, tier-three rows',()=>{
    const ref=JSON.parse(readFileSync(dir+master.reference))
    const studio=JSON.parse(readFileSync(dir+master.studio))
    assert.deepEqual(master.layouts,ref.candidateLayoutIDs.map(id=>id+'-Top'))
    assert.equal(studio.regions.find(r=>r.id==='ChatFrame1.Background').nativeAnchors[0].dyUI,3)
    assert.deepEqual(master.layers.map(l=>l.class),['ice','icefringe','snow','snowfall','meltwater'])
    assert.equal(lua.match(/minEffect=3/g).length,master.layers.length)
    for(const layer of master.layers) {
        const [,,width,height]=layer.box||master.box
        assert(lua.includes('id="'+layer.id+'",class="'+layer.class+'",minEffect=3,x=0,y=0,width='+width+',height='+height+','))
    }
    assert.equal(readdirSync(media).length,2+deposits.reduce((n,l)=>n+2*l.stages-1,0))
})

test('Tapered deposits stay pinned, monotonic and leave the message centre clear',()=>{
    const [w,h]=master.size
    const cover=new Float64Array(w*h)
    for(const layer of deposits) for(const pass of ['Grow','Thaw']) {
        let last,mass=0
        for(let stage=1;stage<=layer.stages;stage++) {
            const full=stage===layer.stages
            const id=layer.id+(full?'Full':pass+stage)
            const {bytes,width,height}=readTexture(id,media)
            assert.deepEqual([width,height],master.size)
            let next=0
            for(let i=0;i<w*h;i++) {
                const k=4*i+3,a=bytes[k]
                if(last && last[k]>a) assert.fail(id+' shifted')
                if(!a) continue
                assert(i>=w && i<w*(h-1) && i%w && i%w!==w-1)
                if(full && pass==='Grow') cover[i]+=a/255*(1-cover[i])
                next+=a
            }
            assert(next>mass,id)
            mass=next
            last=bytes
        }
    }
    let mid=0,count=0,deep=0
    for(let i=0;i<cover.length;i++) {
        const x=i%w,y=Math.floor(i/w)
        if(y>7 && x>w*.1 && x<w*.9) {mid+=cover[i];count++}
        if(y>40) deep+=cover[i]
    }
    assert(mid/count<.04,'the average veil in the text field must remain subtle')
    assert(deep>5,'corner spires should extend past the first line')
})

function cellsFor(layer) {
    const [cols,rows,n]=layer.book,[w,h]=layer.cell
    const {width,height,bytes}=readTexture(layer.id,media)
    assert.deepEqual([width,height],[w*cols,h*rows])
    assert(bytes.length<=2*1024*1024)
    const cells=Array.from({length:n},(_,i)=>{
        const alpha=Buffer.alloc(w*h)
        for(let j=0;j<w*h;j++) {
            const x=j%w,y=Math.floor(j/w)
            const a=bytes[4*(i%cols*w+x+width*(Math.floor(i/cols)*h+y))+3]
            if(!a) continue
            assert(x && x<w-1 && y && y<h-1 && a<=131)
            alpha[j]=a
        }
        assert(alpha.some(Boolean))
        return alpha
    })
    assert.equal(new Set(cells.map(cell=>cell.toString('base64'))).size,n)
    return cells
}

test('Seven runoff points share one cycle with padded, distinct cells',()=>{
    assert.equal(master.drops.length,7)
    cellsFor(drops)
})

test('S01 drifts down past the spires with very little contrast over chat text',()=>{
    assert.deepEqual(flakes.box,[0,0,420,50])
    assert.deepEqual([flakes.book[2],flakes.seconds],[32,2.4])
    const cells=cellsFor(flakes)
    const [w,h]=flakes.cell
    // At 24 UI/s each step advances just over one cell pixel down.
    // Compare motion against its vertical mirror, including the loop boundary.
    let up=0,down=0
    for(const [i,alpha] of cells.entries()) {
        const next=cells[(i+1)%cells.length]
        assert(alpha.reduce((a,b)=>a+b,0)/(w*h*255)<.003)
        assert(alpha.subarray(w*22).some(a=>a>10))
        for(let j=w+1;j<alpha.length-w;j++) {
            down+=alpha[j]*next[j+w-1]
            up+=alpha[j]*next[j-w-1]
        }
    }
    assert(down>2*up)
})
