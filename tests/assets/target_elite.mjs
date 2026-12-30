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
const shapes=['gold','winged']
const stages={R03:4,I01:6,D02:8,D03:8,S02:10}
const file=(shape,kind,n)=>shape+kind+'V01P'+n+'.tga'

test('Native C60 elite contacts reproduce both independent sets of packed stages',t=>{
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

test('Mounted gold and winged materials build on both the rail and dragon without touching the HUD interior',()=>{
    const master=JSON.parse(readFileSync(source+'Elite/master.json'))
    assert.deepEqual(master.originUI,[-12,-32])
    assert.deepEqual(master.canvasPx,[512,256])
    assert.equal(master.scale,2)
    const [w,h]=master.canvasPx,[ox,oy]=master.originUI
    const panels=[zones.name,zones.health,zones.resource]
    const circles=[zones.level,zones.portrait]
    for(const shape of shapes)for(const [kind,count] of Object.entries(stages)){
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
                    if(deposit&&y>9.6)assert.fail(name+' deposits on the side or underside')
                    if(y<11)rail+=a
                }else if(y<5)dragon+=a
                right=Math.max(x,right)
            }
            assert.ok(rail>lastRail&&dragon>lastDragon,name+' does not build on both contacts')
            lastRail=rail
            lastDragon=dragon
            if(n===count){
                assert.ok(shape==='gold'?right>205&&right<209:right>217&&right<221,name+' has the wrong outer contour')
                if(deposit){
                    // Fixed witness points on the native rail, crest and
                    // outer spine/wing catch a misplaced or floating layer.
                    const outer=shape==='gold'?[201,20.5]:[211,19.25]
                    for(const [x,y] of [[27,8.4],[98,8.4],[151,-6],outer]){
                        const u=Math.floor((x-ox)*master.scale),v=Math.floor((y-oy)*master.scale)
                        const pixel=21+4*(v*w+u)
                        assert.ok(data[pixel]||data[pixel-4*w]||data[pixel+4*w],name+' misses '+x+','+y)
                    }
                }
            }
        }
    }
})
