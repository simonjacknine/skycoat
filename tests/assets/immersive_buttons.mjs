// node --test tests/assets/immersive_buttons.mjs
import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {readTexture} from '../helpers/winter.mjs'
import {master as native} from '../../dev/action_studio.mjs'

const master=JSON.parse(readFileSync('docs/art/ImmersiveButtons/master.json'))
const root='Skycoat_Palettes/Media/Immersive/Buttons/'
const {slot,states,strips,ornaments,motion}=master
const guards=Object.values(slot.protected)
const inside=(x,y,[l,t,r,b])=>x>=l&&x<=r&&y>=t&&y<=b

// Test shipped pixels, including all resampled strip slots and atlas cells.
function inspect(name,spec,loop=false) {
    const {bytes,width,height}=readTexture(name,root)
    const [w,h]=loop?spec.cell:spec.size
    const [cols,rows]=loop?spec.book:[1,1]
    assert.deepEqual([width,height],[w*cols,h*rows])
    const [,,sw,sh]=spec.box
    const cap=ornaments.ids.find(key=>name.startsWith(key))
    const across=sw===562,down=sh===562
    const slots=new Array(spec.slots??(across||down?12:1)).fill(0)
    const frames=new Set()
    let mass=0
    for(let frame=0;frame<cols*rows;frame++) for(let j=0;j<h;j++) for(let i=0;i<w;i++) {
        const col=frame%cols,row=Math.floor(frame/cols)
        const alpha=bytes[4*((row*h+j)*width+col*w+i)+3]
        if(!alpha) continue
        if(!i||!j||i===w-1||j===h-1) assert.fail(name+' bleeds across texture or frame')
        const u=(i+.5)*sw/w,v=(j+.5)*sh/h
        let n=Math.floor((across?u:down?v:0)/47)
        let x=across?u%47:u,y=down?v%47:v
        if(name.startsWith('Menu')) {
            n=Math.floor((u-2.5)/27)
            x=(u-2.5-27*n)*45/27
            y=(v-3.5)*45/33
            assert(y>=0)
        } else if(name.startsWith('Bags')) {
            n=u<35?0:1+Math.floor((u-35)/47)
            x=n===0?u*45/33:u-35-47*(n-1)
        }
        assert(n>=0&&n<slots.length)
        if(cap) {
            const rects=native.surfaces[cap].protectedUI
            const a=cap.endsWith('Right')?154-x:x
            assert(!(rects?Object.values(rects).some(rect=>inside(x,y,rect)):a>=139||a>=105&&y>=15),name)
        } else {
            if(x>=45||y>=45||guards.some(rect=>inside(x,y,rect))) assert.fail(name+' obscures '+[n,x,y])
        }
        slots[n]+=alpha
        frames.add(frame)
        mass+=alpha
    }
    assert(mass>0,name)
    if(loop) assert(frames.size>=20,name+' motion missing')
    return {mass,slots,coverage:mass/(width*height*255)}
}

for(const id of [...Object.keys(master.variants),...ornaments.ids,'Row','Column','Menu','Bags']) {
    const cap=ornaments.ids.includes(id)
    const spec=cap?ornaments:strips[id]||slot
    test(id+' builds and melts without obscuring controls or spilling between slots',()=>{
        const full=inspect(id+'Full',spec)
        if(!cap) assert(full.coverage>.18&&full.coverage<.27,id+' coverage '+full.coverage)
        assert(full.slots.every(s=>s>0))
        for(const sequence of [states.growth,[...states.thaw].reverse()]) {
            let previous=0
            for(const stage of sequence) {
                const {mass}=stage==='Full'?full:inspect(id+stage,spec)
                assert(mass>previous,id+stage)
                previous=mass
            }
        }
    })
}
for(const id of ['Button','Row','Column','Menu','Bags']) test(id+' animated layers preserve keybinds, counts and labels',()=>{
    const spec=strips[id]||{...slot,...motion}
    assert.equal(spec.book[0]*spec.book[1],motion.frames)
    const snow=inspect(id+'S01',spec,true)
    const melt=inspect(id+'R04',spec,true)
    assert(snow.slots.every(s=>s>0))
    if(id!=='Button') assert.deepEqual(melt.slots.flatMap((s,i)=>s?[i]:[]),strips.drips.filter(i=>i<melt.slots.length))
})
