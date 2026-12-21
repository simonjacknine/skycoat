import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {readTexture} from './helpers/winter.mjs'

const {profiles}=JSON.parse(readFileSync('docs/art/ImmersiveHUD/master.json'))
const media='Skycoat_Palettes/Media/'
const hud='Immersive/HUD/'
const target='Target/PortraitOnC60/'
const cached=new Map()
function read(id) {
    if(!cached.has(id)) cached.set(id,readTexture(id,media))
    return cached.get(id)
}

function layers(prefix,stages,suffix='') {
    const full=read(prefix+'Full'+suffix).bytes
    let next=full
    for(let n=stages-1;n>=1;n--) {
        const wet=read(prefix+'Thaw'+n+suffix).bytes
        const dry=read(prefix+'Grow'+n+suffix).bytes
        assert.equal(dry.length,full.length)
        assert.equal(wet.length,full.length)
        for(let i=3;i<full.length;i+=4) {
            if(wet[i]>dry[i] || wet[i]>next[i])
                assert.fail(prefix+suffix+' gained material on thaw at stage '+n+' pixel '+(i-3)/4)
        }
        next=wet
    }
}

test('receding snow and ice stay within their landing masks',()=>{
    for(const [path,count] of [['S03',7],['I01',5],['I03',7],['I03Tip',10]])
        layers('PlayerFrame/Winter/'+path,count)
    for(const [path,count] of [['S03',5],['I01',5],['I02',5],['I03',7],['I03Compact',7]])
        layers(target+path,count)
    for(const unit of ['Player','Target']) {
        layers(hud+unit+'Fringe',6)
        layers(hud+unit+'Lip',6)
    }
    layers(hud+'TargetLip',6,'V02')
})

function alpha(id,[left,top,w,h]) {
    const {bytes,width,height}=read(id)
    return (x,y)=>{
        const i=Math.floor((x-left)/w*width),j=Math.floor((y-top)/h*height)
        if(i<0||j<0||i>=width||j>=height) return 0
        return bytes[4*(j*width+i)+3]
    }
}

// Probe the straight name rail independently of the exporter. On reversal
// one row can be held while the other one has already crossed a threshold.
for(const unit of ['Player','Target']) {
    const player=unit==='Player'
    const {box,contact,rails}=profiles[unit.toLowerCase()]
    const [start,end]=player?[69,191]:[6,120]
    const top=rails[0][2]
    const counts=[contact.stages,player?7:5,6]
    const bounds=new Set(counts.flatMap(n=>Array.from({length:n},(_,i)=>(i+1)/n)))
    assert.equal(bounds.size,player?18:16)
    for(const motif of [...contact.variants,...Object.values(contact.byCover||{})]) {
        test(unit+' '+motif+' upper lip rests on the bank throughout growth and melt',()=>{
            for(const mass of bounds) {
                const c=Math.ceil(mass*contact.stages),l=Math.ceil(mass*6)
                const number=String(c).padStart(2,'0')
                const cover=wet=>player?(c===12?'PlayerFrame/PlayerFrameS02'+motif+'Full':
                    (wet?'PlayerFrame/Surface/S02'+motif+'R05Thaw':'PlayerFrame/PlayerFrameS02'+motif+'Grow')+number):
                    target+(c===9?'S02Full':(wet?'R05Thaw':'S02Grow')+c)+(motif==='V01'?'':motif)
                const lip=hud+unit+'Lip'+(l===6?'Full':'Grow'+l)+(!player&&motif==='V02'?'V02':'')
                // The wet lip is a subset of its dry image (asserted above).
                const L=alpha(lip,box),C=alpha(cover(true),contact.coverBox),D=alpha(cover(false),contact.coverBox)
                for(let x=start;x<end;x+=.5) {
                    let inside=0,dry=0,wet=0
                    for(let y=-13;y<top+7;y+=.5) {
                        if(y>top-2) inside=Math.max(inside,L(x,y))
                        wet=Math.max(wet,C(x,y))
                        dry=Math.max(dry,D(x,y))
                    }
                    if(inside>=51 && Math.min(dry,wet)<51)
                        assert.fail('unsupported lip at x='+x+' cover '+c+' lip '+l)
                }
            }
        })
    }
}
