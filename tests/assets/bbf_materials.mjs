import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,readdirSync} from 'node:fs'
import {master,media,paint} from '../../dev/export_bbf_materials.mjs'
import {readTGA} from '../../dev/pipeline/tga.mjs'

const root='docs/art/BetterBlizzFrames/'
const contacts=JSON.parse(readFileSync(root+'Dragon/contacts.json'))
const [w,h]=master.canvasPx
const [ox,oy]=master.originUI
const scale=master.scale

test('Exclusive BBF textures are shipped only by the optional sibling',()=>{
    assert.equal(media,'Skycoat_BetterBlizzFrames/Media/BBF')
    const native=readdirSync('Skycoat_Palettes/Media',{recursive:true})
    assert.deepEqual(native.filter(name=>/BBF/i.test(name)),[])
})

test('BBF water retains wet patches as it grows, with dark metal and short reflections on every rim',()=>{
    for(const dir of [media,media+'Elite',media+'Portrait']){
        const rims=readdirSync(dir).filter(name=>name.endsWith('R03V01P1.tga'))
        assert.ok(rims.length,dir)
        for(const first of rims){
            let previous
            for(let stage=1;stage<=4;stage++){
                const file=first.replace('P1.tga','P'+stage+'.tga')
                const b=readTGA(dir+'/'+file)
                let dark=0,light=0
                for(let i=18;i<b.length;i+=4){
                    const alpha=b[i+3]
                    // A glint can shift within a bead, but an occupied
                    // patch must not dry out as more water arrives.
                    if(previous&&previous[i+3]>35&&alpha<12)assert.fail(file+' lost a wet patch')
                    if(alpha<=35)continue
                    const green=b[i+1]
                    if(green<80)dark++
                    if(green>175)light++
                }
                assert.ok(dark>light&&light>0,file+' lost the wet surface contrast')
                previous=b
            }
        }
    }
})

test('Classic dragon sheets mirror on the original Studio border, including the padding',()=>{
    for(const dir of ['Classic','Classic-Elite','Classic-Rare']){
        for(const unit of ['player','target']){
            const spec=JSON.parse(readFileSync(root+dir+'/studio-export-'+unit+'.json'))
            const rim=spec.regions.find(row=>row.id==='border')
            const {dx,dy,point}=rim.layoutAnchor
            assert.equal(point,'TOPLEFT')
            assert.deepEqual([dx,dy],master.anchorUI[unit])
            const {left,right,top,bottom}=rim.localUI
            assert.ok(Math.abs(right-left-master.anchorUI.width)<.001)
            assert.ok(Math.abs(bottom-top-master.anchorUI.height)<.001)
        }
    }
    assert.equal(w/scale+2*ox,master.anchorUI.width)
    assert.equal(h/scale+2*oy,master.anchorUI.height)
})

function checkContact(b,id,label){
    const alpha=(x,y)=>b[21+4*(Math.floor((x-ox)*scale)+w*Math.floor((y-oy)*scale))]
    for(const name of master.contours[id].shelves){
        const points=contacts[id][name]
        const margin=Math.min(5,Math.ceil(points.length*.2))
        for(const [x,y] of points.slice(margin,-margin)){
            let hit=false
            for(let d=-1;d<=1;d+=.5)if(alpha(x+.5,y+d)>32)hit=true
            assert.ok(hit,label+' missing '+name+' at '+x+','+y)
        }
    }
}
test('Every Classic stage matches the master, grows in mass and keeps protected pixels clear',()=>{
    const expected=[]
    for(const id of Object.keys(master.contours)){
        for(const layer of master.layers){
            if(layer.shared&&id!=='classic')continue
            for(const kind of [layer.id,layer.wet].filter(Boolean)){
                let previous=0
                for(let stage=1;stage<=layer.stages;stage++){
                    const file=(layer.shared?'common':id)+kind+master.variant+'P'+stage+'.tga'
                    expected.push(file)
                    const b=readTGA(media+'/'+file)
                    assert.deepEqual([b.readUInt16LE(12),b.readUInt16LE(14)],[w,h])
                    const rgba=paint(id,kind,stage/layer.stages).bytes
                    let mass=0,wing=0
                    for(let i=0;i<w*h;i++){
                        const p=4*i,j=18+p,a=b[j+3]
                        if(rgba[p+3]!==a||rgba[p]!==b[j+2]||rgba[p+1]!==b[j+1]||rgba[p+2]!==b[j])
                            assert.fail(file+' differs from the editable master at pixel '+i)
                        if(!a)continue
                        const u=i%w,v=Math.floor(i/w),x=ox+(u+.5)/scale,y=oy+(v+.5)/scale
                        if(!u||!v||u===w-1||v===h-1)assert.fail(file+' reaches the canvas edge')
                        if((x>8&&x<122&&y>26&&y<61)||Math.hypot(x-178,y-65)<10||Math.hypot(x-157,y-45)<24)
                            assert.fail(file+' covers protected content at '+x+','+y)
                        mass+=a
                        if(x>216&&y>0&&y<52)wing+=a
                    }
                    assert.ok(mass>previous,file+' does not build up')
                    previous=mass
                    if(stage===layer.stages&&['S02','D02','D03'].includes(kind)){
                        checkContact(b,id,file)
                        assert.equal(wing>0,id==='elite'||id==='rareElite',file+' wrong wing')
                    }
                }
            }
        }
    }
    assert.equal(expected.length,167)
    assert.deepEqual(readdirSync(media).filter(f=>f.endsWith('.tga')).sort(),expected.sort())
})
