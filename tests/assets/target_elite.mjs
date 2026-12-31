import test from 'node:test'
import assert from 'node:assert/strict'
import {execFileSync} from 'node:child_process'
import {mkdtempSync,readFileSync,readdirSync,rmSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {readTGA} from '../../dev/pipeline/tga.mjs'

const source='docs/art/TargetFrame-PortraitOn-C60/'
const media='Skycoat_Palettes/Media/Target/PortraitOnC60/Elite/'
const {protected:zones,compactLimits:limits}=JSON.parse(readFileSync(source+'Winter/master.json'))
const witnesses={
    gold:{rail:8.4,crest:[151,-6],outer:[201,20.5],right:207},
    winged:{rail:8.4,crest:[151,-6],outer:[211,19.25],right:219},
    rareWinged:{rail:9.5,crest:[151,-6],outer:[211,19.25],right:219},
    silver:{rail:9.5,crest:[148,-3.25],outer:[208,22],right:216}
}
const shapes=Object.keys(witnesses)
const stages={R03:4,I01:6,D02:8,D03:8,S02:10}
const file=(shape,kind,n)=>shape+kind+'V01P'+n+'.tga'

test('Native C60 elite contacts reproduce all four independent sets of packed stages',t=>{
    const out=mkdtempSync(join(tmpdir(),'skycoat-target-elite-'))
    t.after(()=>rmSync(out,{recursive:true,force:true}))
    execFileSync(process.execPath,['dev/export_target_elite.mjs',out])
    const expected=[]
    for(const shape of shapes)for(const [kind,count] of Object.entries(stages)){
        for(let i=1;i<=count;i++) expected.push(file(shape,kind,i))
    }
    assert.deepEqual(readdirSync(out).sort(),expected.sort())
    assert.deepEqual(readdirSync(media).sort(),expected)
    for(const name of expected){
        const bytes=readFileSync(media+name)
        assert.equal(bytes[2],10,name+' should use RLE')
        assert.ok(bytes.equals(readFileSync(join(out,name))),name+' differs from the contact master')
    }
})

test('A rare boss uses the rare upper and lower ledges with the unchanged gold wing',()=>{
    const master=JSON.parse(readFileSync(source+'Elite/master.json'))
    const [width,height]=master.canvasPx,[ox,oy]=master.originUI
    const railEnd=(117-ox)*master.scale,wingStart=(120-ox)*master.scale
    for(const [kind,count] of Object.entries(stages))for(let n=1;n<=count;n++){
        const load=shape=>readTGA(media+file(shape,kind,n))
        const rare=load('rareWinged'),silver=load('silver'),gold=load('winged')
        for(let v=0;v<height;v++){
            const start=18+v*width*4,end=start+width*4
            // Below the wing the foot runs past the snout and follows the
            // lower rare rail across its entire width.
            const lower=oy+v/master.scale>=50
            const left=lower?end:start+railEnd*4,right=lower?end:start+wingStart*4
            assert.ok(rare.subarray(start,left).equals(silver.subarray(start,left)),kind+' rare rail '+n)
            assert.ok(!rare.subarray(left,right).some(Boolean),kind+' snout clearance '+n)
            assert.ok(rare.subarray(right,end).equals(gold.subarray(right,end)),kind+' gold wing '+n)
        }
        assert.ok(!rare.equals(gold),kind+' reused the normal rail at stage '+n)
    }
})

test('Gold, winged gold and winged silver build on both contacts without touching the HUD interior',()=>{
    const master=JSON.parse(readFileSync(source+'Elite/master.json'))
    assert.deepEqual(master.originUI,[-12,-32])
    assert.deepEqual(master.canvasPx,[512,256])
    assert.equal(master.scale,2)
    const [w,h]=master.canvasPx,[ox,oy]=master.originUI
    const panels=[zones.name,zones.health,zones.resource]
    const circles=[zones.level,zones.portrait]
    for(const shape of shapes)for(const [kind,count] of Object.entries(stages)){
        const witness=witnesses[shape]
        const deposit=kind==='D02'||kind==='D03'||kind==='S02'
        let lastRail=0,lastDragon=0
        for(let n=1;n<=count;n++){
            const name=file(shape,kind,n),data=readTGA(media+name)
            const dry=kind==='D03'&&readTGA(media+file(shape,'D02',n))
            assert.deepEqual([data.readUInt16LE(12),data.readUInt16LE(14)],[w,h],name)
            let rail=0,dragon=0,right=0
            for(let i=0;i<w*h;i++){
                const a=data[21+i*4]
                if(dry&&a!==dry[21+i*4]) assert.fail(name+' shifted the wet sand')
                if(!a)continue
                const u=i%w,v=Math.floor(i/w)
                const x=ox+(u+.5)/master.scale,y=oy+(v+.5)/master.scale
                if(!u||!v||u===w-1||v===h-1)assert.fail(name+' hits the canvas boundary')
                for(const [cx,cy,r] of circles)if((x-cx)**2+(y-cy)**2<=r*r)assert.fail(name+' covers the portrait or level')
                for(const [l,t,r,b] of panels)if(x>=l&&x<=r&&y>=t&&y<=b)assert.fail(name+' covers the name or bars')
                if(y>=limits.secondaryTop||x<limits.auraRight&&y>=limits.auraTop)assert.fail(name+' covers the lower row')
                if(x<120){
                    if(deposit&&y>witness.rail+1.2)assert.fail(name+' deposits on the side or underside')
                    if(y<11)rail+=a
                }else if(y<5)dragon+=a
                right=Math.max(x,right)
            }
            assert.ok(rail>lastRail&&dragon>lastDragon,name+' does not build on both contacts')
            lastRail=rail
            lastDragon=dragon
            if(n===count){
                assert.ok(Math.abs(right-witness.right)<2,name+' has the wrong outer contour')
                if(deposit){
                    // Fixed witness points on the native rail, crest and
                    // outer spine/wing catch a misplaced or floating layer.
                    for(const [x,y] of [[27,witness.rail],[98,witness.rail],witness.crest,witness.outer]){
                        const u=Math.floor((x-ox)*master.scale),v=Math.floor((y-oy)*master.scale)
                        const pixel=21+4*(v*w+u)
                        assert.ok(data[pixel]||data[pixel-4*w]||data[pixel+4*w],name+' misses '+x+','+y)
                    }
                }
            }
        }
    }
})
