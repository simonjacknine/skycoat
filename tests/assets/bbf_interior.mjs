import test from 'node:test'
import assert from 'node:assert/strict'
import {readTGA} from '../../dev/pipeline/tga.mjs'
import {readFileSync} from 'node:fs'

const media=new URL('../../Skycoat_BetterBlizzFrames/Media/',import.meta.url)
const native=new URL('../../Skycoat_Palettes/Media/',import.meta.url)
const read=path=>readTGA(new URL(path+'.tga',path.startsWith('Target/')?native:media))
const alpha=(data,x,y)=>data[21+4*(y*data.readUInt16LE(12)+x)]
const master=JSON.parse(readFileSync(new URL('../../docs/art/BetterBlizzFrames/Interior/master.json',import.meta.url)))
test('BBF health interior preserves both rails and the protected portrait centre',()=>{
    for(const id of ['Fringe','Lip']) {
        for(const step of ['Grow','Thaw']) {
            let last=0
            for(let n=1;n<=6;n++) {
                const name=id+(n===6?'Full':step+n)
                const d=read('Immersive/BBF/'+name)
                const ring=read('Immersive/BBF/PortraitFrost'+name)
                let total=0,upper=0,lower=0
                for(let y=0;y<64;y++) for(let x=0;x<128;x++) {
                    const value=alpha(d,x,y)
                    if(y<16) upper+=value
                    if(y>35&&y<53) lower+=value
                    if(x<64&&Math.hypot(x-31.5,y-31.5)<16) assert.equal(alpha(ring,x,y),0)
                    total+=value
                }
                assert.ok(total>last,name+' growth')
                if(n===6) assert.ok(upper>5000&&lower>5000,name+' missing an inner contact')
                last=total
            }
        }
    }
})
test('Interior animation cells have transparent gutters and no lost frames',()=>{
    for(const layer of master.layers.filter(x=>x.cells)) {
        const d=read('Immersive/BBF/'+layer.id)
        const [w,h]=layer.size,[cols,rows]=layer.cells
        assert.equal(d.readUInt16LE(12),w*cols)
        assert.equal(d.readUInt16LE(14),h*rows)
        for(let cy=0;cy<rows;cy++) for(let cx=0;cx<cols;cx++) {
            let mass=0
            for(let y=0;y<h;y++) for(let x=0;x<w;x++) {
                const a=alpha(d,cx*w+x,cy*h+y)
                if(!x||!y||x===w-1||y===h-1) assert.equal(a,0)
                mass+=a
            }
            assert.ok(mass>0,layer.id+' '+cx+','+cy)
        }
    }
})
test('Mirroring the BBF corner also mirrors each native release cell without reversing time',()=>{
    for(const [a,b,cols] of [['Target/PortraitOnC60/S04V02Motion','BBFRelease/player/S04V02Motion',4],
        ['BBFRelease/target/S02FullV02','BBFRelease/player/S02FullV02',1]]) {
        const left=read(a),right=read(b)
        const w=left.readUInt16LE(12),h=left.readUInt16LE(14)
        const cw=w/cols
        for(let y=0;y<h;y++) for(let x=0;x<w;x++)
            assert.equal(alpha(left,x,y),alpha(right,x+cw-1-2*(x%cw),y))
    }
})
test('Bodify preserves the small target portrait through snow, melt and wet sand',()=>{
    for(const [step,count] of [['S02Grow',9],['S02Thaw',9],['D02P',8],['D03P',8]]) {
        for(let i=1;i<=count;i++) {
            const d=read('BBFLedge/Badge'+(i===9?'S02Full':step+i))
            for(let y=0;y<32;y++) for(let x=0;x<256;x++) {
                if(Math.hypot((x+.5)*130/256,(y+.5)*.5-2.5)<11.6) assert.equal(alpha(d,x,y),0)
            }
        }
    }
})
