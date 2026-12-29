import test from 'node:test'
import assert from 'node:assert/strict'
import {readdirSync} from 'node:fs'
import {readTexture} from '../helpers/winter.mjs'
import {master,motifs,media,reference} from '../../dev/action_studio.mjs'

const texture=name=>readTexture(name,media+'/')
test('all four 71346 references fit the measured main rim, additional rows and centered XP atlas',()=>{
    for(const [index,name] of master.references.entries()) {
        const {regions,anchors,px}=reference(name)
        const {Main,Grid,XP}=master.surfaces
        assert.equal(!!anchors.actionbar2,!!(index&1))
        assert.equal(!!anchors.actionbar3,!!(index&2))
        const mainTop=anchors.actionbar.top+px*Main.box[1]
        assert(mainTop>regions.xpTrack.previewPx.bottom)
        assert(mainTop+px*Main.box[3]<regions.mainSlot1.previewPx.top)
        const xpTop=anchors.xp.top+px*XP.box[1]
        assert(xpTop+px*XP.box[3]<regions.xpTrack.previewPx.top)
        for(const n of [2,3]) {
            const grid=anchors['actionbar'+n]
            if(!grid) continue
            assert(grid.bottom<xpTop)
            const edge=grid.top+px*(Grid.box[1]+Grid.box[3])
            assert(edge<=grid.top+1.5*px)
            for(const r of Object.values(regions)) {
                if(r.id.startsWith('bar'+n+'Slot') && r.id.endsWith('Key')) assert(edge<r.previewPx.top)
            }
        }
    }
})

for(const [id,spec] of Object.entries(master.surfaces)) {
    test(id+' · aligned frost and four distinct monotone S02/R05 masks',()=>{
        const [l,t,w,h]=spec.box
        const outlines=[]
        function sequence(name,stages,suffix='') {
            const full=texture(id+name+'Full'+suffix)
            assert.deepEqual([full.width,full.height],spec.size)
            const outline=new Set()
            for(let j=0;j<full.height;j++) for(let i=0;i<full.width;i++) {
                const at=i+j*full.width
                if(!full.bytes[4*at+3]) continue
                const x=l+w*(i+.5)/full.width,y=t+h*(j+.5)/full.height
                if(id==='Left') assert(x<=139 && (x<=105 || y<=15))
                if(id==='Right') assert(x>=15 && (x>=49 || y<=15))
                if(id==='Main') assert(x>=12 && x<=563 && y<5.5 && y>1)
                if(id==='Grid') assert(y<1.5)
                if(id==='XP') assert(y< -1)
                outline.add(at)
            }
            assert(outline.size>0)
            for(const kind of ['Grow','Thaw']) {
                const prefix=id+(kind==='Thaw' && name==='S02'?'R05':name)+kind
                let prev=Buffer.alloc(full.bytes.length)
                for(let i=1;i<=stages;i++) {
                    const tex=i===stages?full:texture(prefix+i+suffix)
                    assert.deepEqual([tex.width,tex.height],spec.size)
                    let gain=0
                    for(let k=3;k<prev.length;k+=4) {
                        assert(tex.bytes[k]>=prev[k],'alpha loss on '+prefix+i)
                        gain+=tex.bytes[k]-prev[k]
                    }
                    assert(gain>0)
                    prev=tex.bytes
                }
            }
            return outline
        }
        const frost=sequence('I01',4)
        if(id==='Grid') {
            const alternate=sequence('I01',4,'V02')
            let shared=0
            for(const k of alternate) if(frost.has(k)) shared++
            assert(shared/(alternate.size+frost.size-shared)<.8,'repeated frost on adjacent bars')
        }
        for(const {variant} of motifs) {
            const outline=sequence('S02',9,variant==='V01'?'':variant)
            for(const other of outlines) {
                let shared=0
                for(const k of outline) if(other.has(k)) shared++
                assert(shared/(outline.size+other.size-shared)<.92,'duplicate silhouette')
            }
            outlines.push(outline)
        }
    })
}

test('all four XP snowbanks taper to a continuous, thin contact at the split',()=>{
    for(const {variant} of motifs) {
        const {height,width,bytes}=texture('XPS02Full'+(variant==='V01'?'':variant))
        for(const x of [width/2-1,width/2]) {
            let depth=0
            for(let y=0;y<height;y++) depth+=bytes[4*(x+y*width)+3]/255
            assert(depth>.5 && depth<1.5,variant+' should taper at '+x)
            assert(bytes[4*(x+(height-1)*width)+3]>127,variant+' seam detached')
        }
    }
})

test('every XP half is pixel-identical to its part of the full atlas',()=>{
    const full=readdirSync(media).filter(name=>/^XP[ISR]\d/.test(name))
    assert.equal(full.length,4*17+7)
    for(const file of full) {
        const id=file.slice(2,-4)
        const {height,width,bytes}=texture('XP'+id)
        for(const [i,side] of ['Left','Right'].entries()) {
            const half=texture('XP'+side+id)
            assert.equal(half.width*2,width)
            assert.equal(half.height,height)
            for(let y=0;y<height;y++) {
                const p=2*y*width,q=2*(2*y+i)*width
                assert(half.bytes.subarray(p,p+2*width).equals(bytes.subarray(q,q+2*width)))
            }
        }
    }
})

test('native particle books stay outside the controls and keep transparent gutters',()=>{
    for(const [id,spec] of Object.entries(master.movies)) {
        const [w,h]=spec.cell,[cols,rows,n]=spec.book
        const {width,height,bytes}=texture(id)
        assert.deepEqual([width,height],[w*cols,h*rows])
        const [x,y,bw,bh]=spec.box
        if(id.startsWith('Grid')) assert(y+bh<=0)
        if(id.startsWith('Left')) assert(x+bw<105)
        if(id.startsWith('Right')) assert(x>49)
        for(let frame=0;frame<n;frame++) {
            const base=(frame%cols)*w+Math.floor(frame/cols)*h*width
            let visible=false
            for(let j=0;j<h;j++) for(let i=0;i<w;i++) {
                if(!bytes[(base+j*width+i)*4+3]) continue
                assert(i>0 && j>0 && i<w-1 && j<h-1)
                visible=true
            }
            assert(visible,id+' empty at '+frame)
        }
    }
})
