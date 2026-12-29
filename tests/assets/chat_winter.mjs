import {test} from 'node:test'
import assert from 'node:assert/strict'
import {createHash} from 'node:crypto'
import {readFileSync,readdirSync} from 'node:fs'
import {readTexture} from '../helpers/winter.mjs'

const dir='docs/art/ChatFrame1-RightRail/',media='Skycoat_Palettes/Media/Chat/'
const master=JSON.parse(readFileSync(dir+'Winter/master.json'))
test('Chat V01 sits on the measured right edge outside the native scrollbar',()=>{
    const ref=JSON.parse(readFileSync(dir+'reference.json'))
    const studio=JSON.parse(readFileSync(dir+ref.studioExport))
    const original=ref.capture.originals[0]
    assert.equal(createHash('sha256').update(readFileSync(dir+original.filename)).digest('hex'),original.sha256)
    assert.equal(studio.profileId,ref.studioProfileID)
    assert.equal(master.anchor,ref.rendererAnchor.region)
    assert.deepEqual(master.profiles,ref.candidateLayoutIDs)
    const rail=studio.regions.find(r=>r.id===ref.rendererAnchor.studioRegion)
    assert.equal(rail.resource,'file:'+ref.rendererAnchor.textureFileID)
    for(const [suffix,id] of [['Background',130937],['ChatFrame1TopRightTexture',374189],
        ['ChatFrame1BottomRightTexture',374189],['ChatFrame1RightTexture',374190]]) {
        assert.equal(studio.regions.find(r=>r.id==='ChatFrame1.'+suffix).resource,'file:'+id)
    }
    const {left,right,top,bottom}=rail.localUI
    const edge=studio.regions.find(r=>r.id==='ChatFrame1.Background').localUI.right
    assert.deepEqual([right-left,bottom-top].map(Math.round),master.ui)
    assert(Math.abs(edge-left-master.contact)<.001)
    const [x,y,w,h]=master.box
    assert(left+x>studio.nativeFrameBounds.localUI.right+8+1)
    assert(x+w<master.ui[0] && y>0 && (1-(y+h)/master.ui[1])*121>31)
})

test('deposits stay attached and recede through registered masks without moving',()=>{
    const files=[]
    for(const layer of master.layers) {
        if(layer.book) {
            for(const suffix of layer.levels||['']) files.push(layer.id+suffix+'.tga')
            continue
        }
        for(const thaw of [false,true]) {
            let last,mass=0
            for(let i=1;i<=layer.stages;i++) {
                const id=i===layer.stages ? layer.id+'Full'
                    : thaw ? (layer.thaw||layer.id)+'Thaw'+i : layer.id+'Grow'+i
                files.push(id+'.tga')
                const {bytes,width,height}=readTexture(id,media)
                assert.deepEqual([width,height],master.size)
                let area=0,contact=0
                for(let y=0;y<height;y++) for(let x=0;x<width;x++) {
                    const k=4*(y*width+x)+3
                    if(last && last[k]>bytes[k]) assert.fail(id+' moved')
                    if(!bytes[k]) continue
                    assert(x && y && x<width-1 && y<height-1)
                    area+=bytes[k]
                    const d=master.box[0]+(x+.5)*master.box[2]/width-master.contact
                    if(Math.abs(d)<.55) contact++
                }
                assert(contact>0 && area>mass,id)
                mass=area
                last=bytes
            }
        }
    }
    assert.deepEqual(new Set(readdirSync(media)),new Set(files))
})

test('the chat trim fades down from one dominant shoulder',()=>{
    for(const id of ['RailS02Full','RailI01Full','RailI03Full']) {
        const {bytes}=readTexture(id,media)
        const opacity=part=>{
            let total=0
            for(let i=3;i<part.length;i+=4) total+=part[i]
            return total
        }
        assert(opacity(bytes.subarray(0,bytes.length/2))>2*opacity(bytes.subarray(bytes.length/2)),id)
    }
})

test('chat motion stays within padded cells and denser slides add releases',()=>{
    for(const layer of master.layers.filter(r=>r.book)) {
        const [cols,rows,frames]=layer.book,[w,h]=layer.cell
        let previous=0
        for(const suffix of layer.levels||['']) {
            const {bytes,width,height}=readTexture(layer.id+suffix,media)
            assert.deepEqual([width,height,frames],[w*cols,h*rows,cols*rows])
            const poses=new Set()
            let mass=0
            for(let i=0;i<frames;i++) {
                const start=i%cols*w+Math.floor(i/cols)*h*width
                const pose=Buffer.alloc(w*h)
                for(let y=0;y<h;y++) for(let x=0;x<w;x++) {
                    const a=bytes[(start+x+y*width)*4+3]
                    if(a) assert(x && y && x<w-1 && y<h-1,layer.id)
                    pose[y*w+x]=a
                    mass+=a
                }
                poses.add(pose.toString('base64'))
            }
            assert(poses.size>=12 && mass>previous,layer.id+suffix)
            previous=mass
        }
    }
})
