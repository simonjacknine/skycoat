import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {particles} from '../dev/particles.mjs'
import {raster,pixels} from '../dev/atlas.mjs'
import {readTexture} from './helpers/winter.mjs'

const read=p=>JSON.parse(readFileSync(p))
const brushes=read('dev/particle_brushes.json')
const master=read('docs/art/WinterHarmony/master.json')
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
            if(id==='Sill') assert(py>6 && py<16 && px>3 && px<424)
            if(id==='Main') assert(py>1.5 && py<5.5)
            if(id.startsWith('XP')) assert(py<-1 && py>-5)
        })
        assert(used.size>=frames*.75,id+' sparse loop')
    }
})
