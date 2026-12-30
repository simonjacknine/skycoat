import assert from 'node:assert/strict'
import {readTGA} from '../../dev/pipeline/tga.mjs'

export function readTexture(name,folder) {
    const data=readTGA(folder+name+'.tga')
    const width=data.readUInt16LE(12),height=data.readUInt16LE(14)
    assert.equal(data[2],2)
    assert.equal(data[16],32)
    assert.equal(data[17],40)
    assert.equal(data.length,18+4*width*height)
    assert.equal(width&(width-1),0)
    assert.equal(height&(height-1),0)
    return {width,height,bytes:data.subarray(18)}
}

// The held cells at the beginning of each release must equal the cracked
// artwork in actual draw order, including semi-transparent edge pixels.
export function checkSeam({original,rest,crack,atlas,hold,origin=[0,0],size,cell=size}) {
    const [ox,oy]=origin,[w,h]=size,[cw,ch]=cell
    for(let j=0;j<h;j++) for(let i=0;i<w;i++) {
        const k=4*(i+w*j),u=i-ox,v=j-oy
        assert.equal(original[k+3],crack[k+3])
        for(let frame=0;frame<hold;frame++) {
            const p=4*(v*atlas.width+frame*cw+u)
            const a=u>=0&&u<cw&&v>=0&&v<ch?atlas.bytes[p+3]:0
            assert.equal(rest[k+3]+a,crack[k+3])
            assert(!(rest[k+3] && a))
            if(!crack[k+3]) continue
            for(const light of [12,240]) for(let c=0;c<3;c++) {
                const base=light+(rest[k+c]-light)*rest[k+3]/255
                const actual=a?base+(atlas.bytes[p+c]-base)*a/255:base
                assert.equal(Math.round(actual),Math.round(light+(crack[k+c]-light)*crack[k+3]/255))
            }
        }
    }
}
