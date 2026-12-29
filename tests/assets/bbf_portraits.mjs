import test from 'node:test'
import assert from 'node:assert/strict'
import {readdirSync} from 'node:fs'
import {master,paint} from '../../dev/export_bbf_portraits.mjs'
import {readTGA} from '../../dev/pipeline/tga.mjs'

const media='Skycoat_BetterBlizzFrames/Media/BBFPortrait'
const shared='Skycoat_Palettes/Media/PortraitArc'
const folder=stem=>/^Arc(I01|D02|D03|S02)/.test(stem)?shared:media

test('BBF portrait stages stay inside the canvas and preserve the level cutout as they build up',()=>{
    const expected={[media]:[],[shared]:[]}
    function verify(stem,stages,size,render){
        let prior=0
        for(let stage=1;stage<=stages;stage++){
            const file=stem+master.variant+'P'+stage+'.tga'
            expected[folder(stem)].push(file)
            const b=readTGA(folder(stem)+'/'+file)
            const [w,h]=size
            assert.deepEqual([b.readUInt16LE(12),b.readUInt16LE(14)],size)
            const pixels=render?.(stage/stages).bytes
            let mass=0
            for(let i=0;i<w*h;i++){
                const a=b[21+4*i]
                if(pixels&&pixels[4*i+3]!==a)assert.fail(file+' does not match master')
                if(!a)continue
                mass+=a
                const u=i%w,v=Math.floor(i/w)
                if(!u||!v||u===w-1||v===h-1)assert.fail(file+' clipped by canvas')
                const scale=pixels?3:128/60
                const x=(u+.5-w/2)/scale,y=(v+.5-h/2)/scale
                if(Math.hypot(x+21,y-23.5)<17.9||Math.hypot(x+22,y-21)<16.9)
                    assert.fail(file+' on level badge')
            }
            assert.ok(mass>prior,file+' empty or missing buildup')
            prior=mass
        }
    }
    for(const layer of master.layers){
        for(const shape of layer.foot?['Arc','Flat']:['Arc']){
            for(const id of [layer.id,layer.wet].filter(Boolean)){
                verify(shape+id,layer.stages,[256,256],mass=>paint(id,mass,shape==='Flat'))
            }
        }
    }
    for(const id of master.glass.variants)verify('PortraitFrost'+id,12,[128,128])
    assert.equal(expected[shared].length,32)
    for(const [dir,files] of Object.entries(expected)){
        assert.deepEqual(readdirSync(dir).filter(f=>f.endsWith('.tga')).sort(),files.sort())
    }
})

test('The Retail player has a straight lip where the target keeps the round rim',()=>{
    for(const id of ['I01V01P6','R03V01P4']){
        const arc=readTGA(folder('Arc'+id)+'/Arc'+id+'.tga')
        const flat=readTGA(media+'/Flat'+id+'.tga')
        function samples(image,at){
            let hit=0
            for(let x=10;x<=17;x++)for(let y=-1;y<1.6;y+=.33){
                const i=128+x*3+256*(128+Math.floor((at(x)+y)*3))
                if(image[21+i*4]>20)hit++
            }
            return hit
        }
        const round=x=>Math.sqrt(32**2-x*x)
        assert.ok(samples(arc,round)>8)
        assert.ok(samples(flat,()=>32)>8)
        assert.equal(samples(arc,()=>32),0)
    }
})
