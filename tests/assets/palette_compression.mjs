import test from 'node:test'
import assert from 'node:assert/strict'
import {differences,indexedBLP,sameReverseCycle} from '../../dev/measure_palette_compression.mjs'

test('Indexed candidates retain every color, including transparent ones, and independent alpha',()=>{
    const pixels=Buffer.alloc(257*4)
    for(let i=0;i<256;i++){
        pixels[i*4]=i
        pixels[i*4+3]=255-i
    }
    const indexed=indexedBLP(pixels,257,1)
    assert.equal(indexed.readUInt32LE(20),1172)
    assert.equal(indexed.readUInt32LE(84),514)
    assert.equal(indexed[1172],indexed[1172+256])
    assert.equal(indexed[1172+257],255)
    assert.equal(indexed[1172+257+256],0)
    pixels[256*4+1]=1
    assert.equal(indexedBLP(pixels,257,1),undefined)
})

test('Composite error ignores invisible color and counts lost and introduced pixels once',()=>{
    const a=Buffer.from([1,2,3,0, 0,0,0,255, 0,0,0,0, 20,30,40,255])
    const b=Buffer.from([3,2,1,0, 0,0,0,0, 255,255,255,255, 28,30,40,255])
    assert.deepEqual(differences(a,b),{
        visible:3,emerged:1,lost:1,changedAlpha:2,over8:2,peak:243,total:491,
    })
})

for(const bc3 of [false,true]) for(const columns of [2,4]){
    const rows=16/columns
    test(`D01 ${columns}×${rows} keeps cell zero and compares every ${bc3?'BC3 block':'TGA pixel'}`,()=>{
        const header=bc3?1172:18,unit=bc3?16:4,block=bc3?4:1
        // Model the two production grids with two units per axis in each cell.
        function sheet(source){
            const data=Buffer.alloc(header+64*unit)
            data.writeUIntLE(columns*2*block,12,bc3?4:2)
            data.writeUIntLE(rows*2*block,bc3?16:14,bc3?4:2)
            for(let i=0;i<64;i++){
                const index=Math.floor(i/(4*columns))*columns+Math.floor(i/2)%columns
                data[header+(i+1)*unit-1]=source(index)*4+(i%2)+2*(Math.floor(i/(2*columns))%2)
            }
            return data
        }
        const original=sheet(i=>i),west=sheet(i=>(16-i)%16)
        assert.ok(sameReverseCycle(original,west,columns,rows,bc3))
        assert.ok(!sameReverseCycle(original,sheet(i=>15-i),columns,rows,bc3))
        west[west.length-1]^=1
        assert.ok(!sameReverseCycle(original,west,columns,rows,bc3))
    })
}
