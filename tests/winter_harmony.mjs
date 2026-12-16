import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {particles} from '../dev/particles.mjs'
import {raster,pixels} from '../dev/atlas.mjs'
import {readTexture} from './helpers/winter.mjs'

const read=p=>JSON.parse(readFileSync(p))
const brushes=read('dev/particle_brushes.json')
const master=read('docs/art/WinterHarmony/master.json')
test('S01 V02 drifts with the player, loops cleanly and fades out before the contact line',()=>{
    const box=[0,0,180,48],period=2.4
    const draw=particles({box,seed:820,emitters:[{brush:'flurry',count:1,rim:[[0,38],[180,38]]}]},brushes,period)
    const sample=t=>{
        const tile=raster([360,96])
        draw(tile,t)
        let mass=0,x=0,y=0
        pixels(tile,(u,v,k)=>{
            const a=tile.bytes[k+3]
            mass+=a
            x+=(u+.5)*a
            y+=(v+.5)*a
        })
        return {mass,x:x/(2*mass),y:y/(2*mass),tile}
    }
    const samples=Array.from({length:64},(_,i)=>sample(i*period/64))
    const a=samples.findIndex(s=>s.y>=10 && s.y<12)
    assert(a>=0)
    const b=(a+16)%64
    assert(samples[b].x<samples[a].x)
    assert(Math.abs(samples[b].y-samples[a].y-.6*24)<.6)
    assert(Math.max(...samples.filter(s=>s.mass).map(s=>s.y))<38)
    assert(samples.some(s=>!s.mass))
    assert.deepEqual(sample(.6).tile.bytes,sample(.6+period).tile.bytes)
})
test('both XP widths follow the full flurry, with a soft cut at the occupied half',()=>{
    const readXP=name=>readTexture(name+'S01','Skycoat_Palettes/Media/Harmony/')
    const full=readXP('XP')
    for(const id of ['XPLeft','XPRight']) {
        const half=readXP(id),{cell:[w],cropX}=master.surfaces[id]
        assert.equal(half.width*2,full.width)
        let tapered=0
        for(let y=0;y<half.height;y++) for(let x=0;x<half.width;x+=w) {
            const i=4*(y*half.width+x),j=4*(y*full.width+2*x+cropX)
            const a=cropX ? 14*4 : 0,b=4*(w-14)+a
            assert(half.bytes.subarray(i+a,i+b).equals(full.bytes.subarray(j+a,j+b)))
            for(let u=0;u<14;u++) {
                const k=4*(cropX?u:w-1-u)+3
                assert(half.bytes[i+k]<=full.bytes[j+k])
                if(half.bytes[i+k]>0 && half.bytes[i+k]<full.bytes[j+k]) tapered++
            }
        }
        assert(tapered>50,id)
    }
})
test('S01 falls at 24 UI/s on both a rail and a portrait, without vertical scatter or gravity',()=>{
    for(const [w,h] of [[256,128],[32,256]]) {
        const emitter={brush:'flake',path:[10,4],count:1,life:2,radius:[1.1,1.1],velocity:[3,0]}
        const layer={box:[0,0,w/2,h/2],seed:19,emitters:[emitter]}
        const draw=particles(layer,brushes,2.4)
        const height=t=>{
            const tile=raster([w,h])
            draw(tile,t)
            let a=0,b=0
            pixels(tile,(_,y,i)=>{a+=(y+.5)*tile.bytes[i+3];b+=tile.bytes[i+3]})
            return a/(2*b)
        }
        assert(Math.abs(height(1.4)-height(.4)-24)<.1)
        for(const extra of [{velocity:[0,9]},{gravity:2},{spread:[2,3]}]) {
            assert.throws(()=>particles({...layer,emitters:[{...emitter,...extra}]},brushes,2.4),/vertical/)
        }
    }
})
test('new S01 contact sheets have clear gutters and stay outside icons, labels, XP and chat text',()=>{
    const [cols,rows,frames,period]=master.book
    assert.equal(period,2.4)
    for(const [id,s] of Object.entries(master.surfaces)) {
        const [cw,ch]=s.cell,[left,top,w,h]=s.box
        const file=readTexture(id+'S01','Skycoat_Palettes/Media/Harmony/')
        assert.deepEqual([file.width,file.height],[cols*cw,rows*ch])
        const used=new Set()
        pixels(file,(x,y,k)=>{
            if(!file.bytes[k+3]) return
            const u=x%cw,v=y%ch
            assert(u>0&&v>0&&u<cw-1&&v<ch-1,id+' gutter')
            used.add(Math.floor(x/cw)+cols*Math.floor(y/ch))
            const px=left+(u+.5)*w/cw,py=top+(v+.5)*h/ch
            if(['Tracking','Calendar','Addons','Header'].includes(id)) assert(py<2,id)
            if(id==='Compass') assert(Math.hypot(px-30,py-30)>30)
            if(id==='Sill') assert(py>7.75 && py<31.75 && px>4 && px<423)
            if(id==='Main') assert(py>1.5 && py<5.5)
            if(id.startsWith('XP')) assert(py<-1.25 && py>-39.25)
        })
        assert(used.size>=frames*.75,id+' sparse loop')
        if(id==='Sill' || id.startsWith('XP')) {
            assert.equal(h,id==='Sill'?24:38,id+' needs room for falling snow')
            assert(ch>=h,id+' stretched snowflakes')
        }
    }
})
