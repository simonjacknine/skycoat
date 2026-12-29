import test from 'node:test'
import assert from 'node:assert/strict'
import {existsSync,readFileSync} from 'node:fs'
import {readTexture} from '../helpers/winter.mjs'
import {master,reference} from '../../dev/action_studio.mjs'
import {actionBackground} from '../../dev/previews/action_preview.mjs'
import {particles} from '../../dev/particles.mjs'
import {raster} from '../../dev/pipeline/atlas.mjs'

const brushes=JSON.parse(readFileSync('dev/particle_brushes.json'))
test('powder inherits the actual airborne position, not the top of the rail',()=>{
    const e={brush:'clump',path:[3,3,7,5,10,7,14,10],count:1,slide:.4,life:.8,
        velocity:[10,8],gravity:40,radius:[1.5,1.5]}
    const split={after:.25,count:8,life:.45,spread:[8,5],radius:[.5,.9],brush:'powder'}
    const sample=(time,part)=>{
        const img=raster([128,128])
        particles({box:[0,0,32,32],seed:31,emitters:[part]},brushes)(img,time)
        const dots=[]
        for(let i=0;i<128*128;i++) if(img.bytes[i*4+3]) dots.push([(i%128+.5)/4,(Math.floor(i/128)+.5)/4])
        return dots
    }
    const clump={...e,split}
    assert.deepEqual(sample(.6,clump),sample(.6,e))
    assert.equal(sample(.84,e).length,0)
    const powder=sample(.84,clump)
    assert(powder.length>20,'the parent disappeared without shedding powder')
    assert(powder.every(([x,y])=>x>14 && x<23 && y>13 && y<22))
    assert.equal(sample(1.11,clump).length,0)
    assert.throws(()=>sample(.2,{...e,split:{...split,after:.6}}))
})

test('a group of tufts erodes and sheds a wider powder trail after release',()=>{
    const part={brush:'clump',path:[16,3,16,5,16,7,16,9],count:2,
        slide:.4,life:1.55,velocity:[0,12],gravity:30,radius:[2.6,2.6]}
    const draw=particles({box:[0,0,32,32],seed:31,emitters:[part]},brushes)
    function footprint(time) {
        const tile=raster([128,128])
        draw(tile,time)
        let spread=0,mass=0
        for(let i=0;i<128*128;i++) {
            const a=tile.bytes[i*4+3]
            if(a>10) spread=Math.max(spread,Math.abs((i%128+.5)/4-16))
            mass+=a
        }
        return {spread,mass}
    }
    const rail=footprint(.4),air=footprint(.98)
    assert(air.spread>rail.spread+1,'dust should separate from the core')
    const {after,life}=brushes.clump.crumble
    const core=footprint(part.slide+after+life)
    assert(core.mass>0 && core.mass<rail.mass*.5,'a solid snowball survived the slide')
    assert.equal(footprint(part.life).mass,0)
})

test('horizontal flank strips clear slots, XP, the micro menu and each other on every Studio composition',()=>{
    for(const name of master.references){
        const ref=reference(name)
        const {regions,px,anchors}=ref
        const base=regions.mainFrame.localUI
        assert(base.left+5.5<regions.mainSlot1.localUI.left)
        assert(base.left+568.5>regions.mainSlot12.localUI.right)
        assert(base.top+1.5>regions.xpTrack.localUI.bottom)
        assert(base.right<regions.microCharacter.localUI.left)
        const second=regions.bar2Slot12?.localUI,third=regions.bar3Slot1?.localUI
        for(const row of [second,third]) if(row) assert(row.bottom<regions.xpTrack.localUI.top)
        if(second && third) assert(second.right+5<third.left-5)
        // Verify the beak clearance on the unmodified greenscreen captures.
        // The extra rows sit just above the tips of the two gryphons.
        const {raw}=actionBackground(ref,2688,344,576,888)
        for(const n of [2,3]) {
            const a=anchors['actionbar'+n]
            if(!a) continue
            const x0=a.left-576+px*(n===2?-5:562)
            for(let x=Math.floor(x0);x<x0+5*px;x++) for(let y=Math.floor(a.top-888);y<a.top-888+37*px;y++) {
                const k=3*(y*2688+x)
                assert(raw[k+1]-Math.max(raw[k],raw[k+2])>12,'beak inside slide path')
            }
        }
    }
})

function coverage(image,cols,rows,topOnly) {
    const {width,height,bytes}=image
    const w=width/cols,h=height/rows
    const hits=[],heights=[]
    for(let i=0;i<cols*rows;i++) {
        const origin=i%cols*w+Math.floor(i/cols)*h*width
        let mass=0,bottom=-1
        for(let y=0;y<h;y++) for(let x=0;x<w;x++){
            const alpha=bytes[4*(origin+y*width+x)+3]
            if(!alpha) continue
            assert(x>0 && x<w-1 && y>0 && y<h-1,'cell bleed')
            heights.push(y/h)
            if(!topOnly || y/h<.14) {
                mass+=alpha
                bottom=y
            }
        }
        hits.push({mass,bottom})
    }
    const starts=hits.filter((p,i)=>p.mass>0 && !hits.at(i-1).mass).length
    return {starts,total:hits.reduce((a,b)=>a+b.mass,0),min:Math.min(...heights),max:Math.max(...heights)}
}
for(const bar of ['Main','Grid','Bar4','Bar5','']) for(const side of ['Left','Right']) {
    const vertical=bar.startsWith('Bar')
    const media='Skycoat_Palettes/Media/'+(vertical?'ActionBarVertical/':'ActionBar/')
    const id=bar+side+'S04Slide'
    test(id+' · fixed duration, more releases with rising weather load',()=>{
        let last=0
        for(const [i,suffix] of ['Light','Medium',''].entries()) {
            assert(existsSync(media+id+suffix+'.tga'),'missing '+id+suffix)
            const img=readTexture(id+suffix,media)
            const stats=coverage(img,vertical?32:bar?8:4,vertical?2:8,vertical)
            assert(stats.total>last,'density must add visible material')
            last=stats.total
            if(bar) {
                assert.equal(stats.starts,i+1,'distinct slides from the upper corner')
                assert(stats.min<.18 && stats.max>(vertical ? .68 : .65),'slide must travel down the edge')
                if(bar==='Grid') assert(stats.max*53-8<37,'powder crossed the beak at the end of the bar')
            }
        }
    })
}
