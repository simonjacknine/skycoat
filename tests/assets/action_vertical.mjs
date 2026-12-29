import assert from 'node:assert/strict'
import {readFileSync,readdirSync} from 'node:fs'
import {test} from 'node:test'
import {readTexture} from '../helpers/winter.mjs'

const master=JSON.parse(readFileSync('docs/art/ActionBar-Vertikal/master.json'))
const media='Skycoat_Palettes/Media/ActionBarVertical/'
const parts=['Head','Left','Right']

test('Forever V01 fits both columns and the standard gap at every phase',()=>{
    const {slot,count,padding,pairGap,screenMargin}=master.grid
    assert.deepEqual(master.ui,[slot,count*slot+(count-1)*padding])
    const [four,five]=master.bars
    assert.equal(four.anchor,'MultiBarRight')
    assert.equal(five.anchor,'MultiBarLeft')
    assert.equal(pairGap-four.Left.depth-five.Right.depth,1)
    assert.equal(screenMargin-four.Right.depth,1)
    const seen=new Set()
    for(const bar of master.bars) for(const part of parts) {
        const prefix=bar.id+part
        if(part!=='Head') for(const suffix of ['Light','Medium','']) seen.add(prefix+'S04Slide'+suffix+'.tga')
        for(const layer of master.layers) {
            if(!layer.stages) { seen.add(prefix+layer.id+'.tga'); continue }
            const full=prefix+layer.id+'Full'
            const read=name=>{
                seen.add(name+'.tga')
                const {width:w,height:h,bytes}=readTexture(name,media)
                assert.deepEqual([w,h],bar[part].size)
                let contact=0
                for(let y=0;y<h;y++) for(let x=0;x<w;x++) {
                    if(!bytes[4*(y*w+x)+3]) continue
                    if(part==='Head') {
                        assert(x>0 && x<w-1 && y>0,name)
                        if(y===h-1) contact++
                    } else {
                        assert(y<h-1 && (part==='Left'? x>0:x<w-1),name)
                        if(x===(part==='Left'?w-1:0)) contact++
                    }
                }
                assert(contact>0,name+' has no contact along its anchor')
                return bytes
            }
            for(const thaw of [false,true]) {
                let last,previous=0
                const name=prefix+(thaw && layer.thaw || layer.id)+(thaw?'Thaw':'Grow')
                for(let i=1;i<=layer.stages;i++) {
                    const bytes=read(i===layer.stages?full:name+i)
                    let mass=0
                    for(let k=3;k<bytes.length;k+=4) {
                        if(last && last[k]>bytes[k]) assert.fail(name+' changed the footprint')
                        mass+=bytes[k]
                    }
                    assert(mass>previous,name)
                    last=bytes
                    previous=mass
                }
            }
        }
    }
    assert.deepEqual(new Set(readdirSync(media)),seen)
})

test('continuous snowfall and drift cells move and keep a transparent gutter',()=>{
    for(const bar of master.bars) for(const part of parts) for(const layer of master.layers) {
        if(layer.stages) continue
        const id=bar.id+part+layer.id
        const {book:[cols,rows,frames],cell:[cw,ch]}=part==='Head'?layer.head:layer.side
        const {width,height,bytes}=readTexture(id,media)
        assert.deepEqual([width,height],[cw*cols,ch*rows])
        assert.equal(cols*rows,frames)
        const cells=new Set()
        for(let i=0;i<frames;i++) {
            const cell=Buffer.alloc(cw*ch)
            const origin=cw*(i%cols)+width*ch*Math.floor(i/cols)
            for(let y=0;y<ch;y++) for(let x=0;x<cw;x++) {
                const alpha=bytes[4*(origin+y*width+x)+3]
                if(alpha) assert(x>0 && y>0 && x<cw-1 && y<ch-1,id)
                cell[y*cw+x]=alpha
            }
            assert(cell.some(a=>a>0),id)
            cells.add(cell.toString('base64'))
        }
        assert.equal(cells.size,frames,id)
    }
})
