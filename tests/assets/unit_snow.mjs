import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {readTexture} from '../helpers/winter.mjs'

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

test('portrait crowns roll onto the bevel without hanging snow at the outside end',()=>{
    for(const unit of ['player','target']) {
        const player=unit==='player',cx=player?36:157.5,end=player?195:2.7
        const {contact}=profiles[unit]
        for(const v of [...contact.variants,...Object.values(contact.byCover||{})]) {
            const id=player?'PlayerFrame/PlayerFrameS02'+v+'Full':target+'S02Full'+(v==='V01'?'':v)
            const sample=alpha(id,contact.coverBox)
            // A vertical step in the cap is conspicuous even at one pixel per UI unit.
            let last
            for(let x=cx-16;x<=cx+16;x+=.5) {
                let y=-16
                while(y<10 && sample(x,y)<100) y+=.25
                assert(y<10 && (last===undefined||Math.abs(last-y)<=1.6),id+' discontinuity at '+x)
                last=y
            }
            const railTop=player?12:8.4
            assert(sample(end,railTop-1)>100,id+' unsupported rail end')
            for(let x=end-4;x<=end+4;x+=.25) for(let y=railTop+2.5;y<25;y+=.25)
                assert.equal(sample(x,y),0,id+' hanging corner')
        }
    }
})

test('the ice-only glaze rounds both corners and the horizontal fringe ends inside the side',()=>{
    for(const player of [true,false]) {
        const root=player?'PlayerFrame/Winter/':target
        const [end,top,bottom,sign]=player?[195,12,58.4,1]:[2.7,8.4,55.2,-1]
        const glaze=player?alpha('PlayerFrame/Surface/I02V01Full',[-3,-5,204,84]):
            alpha(target+'I02Full',[-8,-10,216,86])
        for(const [y,d] of [[top,-1],[bottom,1]]) {
            for(let i=0;i<=12;i++) {
                const a=i*Math.PI/24
                assert(glaze(end-sign*3*(1-Math.cos(a)),y-d*3*(1-Math.sin(a)))>60,'open corner '+root)
            }
            assert(glaze(end+sign*1.6,y+d*1.6)<16,'square corner '+root)
        }
        for(const variant of player?['I03']:['I03','I03Compact']) {
            const fringe=alpha(root+variant+'Full',player?[30,54,170,32]:[-1,50,160,40])
            for(let x=0;x<5;x+=.25) for(let y=bottom-3;y<bottom+14;y+=.25)
                assert.equal(fringe(end+sign*x,y),0,root+' fringe crossed side')
        }
    }
})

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
