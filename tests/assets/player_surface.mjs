import test from 'node:test'
import assert from 'node:assert/strict'
import {readTexture} from '../helpers/winter.mjs'

const dir='Skycoat_Palettes/Media/PlayerFrame/'
const original=id=>readTexture('PlayerFrame'+id,dir).bytes
const surface=id=>readTexture(id,dir+'Surface/').bytes
const pad=n=>String(n).padStart(2,'0')
function mass(image) {
    let m=0
    for(let i=3;i<image.length;i+=4) m+=image[i]
    return m
}
function within(smaller,larger,id) {
    assert.equal(smaller.length,larger.length)
    for(let i=3;i<smaller.length;i+=4) {
        if(smaller[i]>larger[i]) assert.fail(id+' reintroduced snow at pixel '+(i-3)/4)
    }
}

for(const variant of ['V01','V02','V03','V04','V05']) {
    const bank='S02'+variant,lip='S04'+variant+'P1'
    test(variant+' wet snow keeps the landing contour and thins to islands',()=>{
        let next=original(bank+'Full')
        const total=mass(next)
        for(let stage=11;stage>0;stage--) {
            const growth=original(bank+'Grow'+pad(stage))
            const wet=surface(bank+'R05Thaw'+pad(stage))
            within(wet,growth,'wet vs. attached')
            within(wet,next,'wet vs. previous')
            const coverage=mass(wet)/mass(growth)
            assert(coverage<1 && coverage>0)
            if(stage>=5) assert(coverage>.90,'early loss at stage '+stage+' ('+coverage+')')
            assert(mass(next)-mass(wet)<total*.16,'abrupt mass loss at stage '+stage)
            if(stage===1) assert(mass(wet)<total*.04,'last wet patches are too heavy')
            next=wet
        }
    })
    test(variant+' all four S04 breaks can rejoin one continuous repair sequence',()=>{
        const full=original(bank+'Full')
        let attached=original(lip+'Stage09Rest')
        for(let stage=9;stage<=12;stage++) {
            const rest=original(lip+'Stage'+pad(stage)+'Rest')
            const growth=stage===12?full:original(bank+'Grow'+pad(stage))
            within(attached,rest,'backing')
            within(rest,growth,'cut')
            const first=surface(lip+'Stage'+pad(stage)+'R05Thaw'+pad(stage-1))
            within(first,rest,'first wet rest')
            attached=rest
        }
        for(let step=1;step<=3;step++) {
            const repair=surface(lip+'Repair'+step)
            within(attached,repair,'repair')
            within(repair,full,'recovered')
            assert(mass(attached)<mass(repair) && mass(repair)<mass(full))
            attached=repair
        }
    })
}
