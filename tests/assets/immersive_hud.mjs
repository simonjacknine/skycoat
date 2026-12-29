import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,readdirSync} from 'node:fs'
import {readTGA} from '../../dev/pipeline/tga.mjs'

const root=new URL('../../',import.meta.url)
const media=new URL('Skycoat_Palettes/Media/Immersive/HUD/',root)
const {profiles}=JSON.parse(readFileSync(new URL('docs/art/ImmersiveHUD/master.json',root)))
const lua=readFileSync(new URL('Skycoat_Palettes/Blizzard/ImmersiveHUD.lua',root),'utf8')
const inside=(x,y,l,t,r,b)=>x>=l&&x<=r&&y>=t&&y<=b

// Independent landmark probes in the four measured TOPLEFT coordinate systems.
function blocked(key,x,y) {
    if(key==='minimap') return Math.hypot(x-126.5,y-126.5)<=60||inside(x,y,110,7,143,34)
    if(key==='tracker') return inside(x,y,27,13.1,235,26.9)||inside(x,y,261,10.5,279,29.5)
    if(key==='player') return Math.hypot(x-36,y-35)<=16||Math.hypot(x-15,y-59)<=12.5
        ||inside(x,y,82,16,183,26)
    return Math.hypot(x-157.5,y-32.5)<=16||Math.hypot(x-180.5,y-57.5)<=16.3
        ||inside(x,y,15,13,114,24.5)
}

function probe(key,id,size,[l,t,w,h],cols=1,rows=1) {
    const b=readTGA(new URL(id+'.tga',media))
    const [cw,ch]=size
    const width=cw*cols,height=ch*rows
    assert.deepEqual([b[2],b.readUInt16LE(12),b.readUInt16LE(14),b[16],b[17]],[2,width,height,32,40],id)
    assert.equal(b.length,18+width*height*4,id)
    const masses=Array(cols*rows).fill(0)
    for(let j=0;j<height;j++) for(let i=0;i<width;i++) {
        const a=b[21+4*(j*width+i)]
        if(!a) continue
        const u=i%cw,v=j%ch
        const x=l+(u+.5)*w/cw,y=t+(v+.5)*h/ch
        if(!u||!v||u===cw-1||v===ch-1||blocked(key,x,y)) assert.fail(id+' guard at '+[x,y])
        if(key==='minimap'&&Math.hypot(x-126.5,y-126.5)>100) assert.fail('overflow '+id)
        masses[Math.floor(j/ch)*cols+Math.floor(i/cw)]+=a
    }
    return masses
}

for(const [key,p] of Object.entries(profiles)) test(key+' inner glass, guarded motion and accumulation',()=>{
    const prefix=key[0].toUpperCase()+key.slice(1)
    assert.ok(lua.includes(key+' = {'))
    const lines=lua.split(key+' = {')[1].split('\n    },')[0].trim().split('\n')
    assert.equal(lines.length,4)
    for(const [suffix,kind] of [['Lip','snow'],['Fringe','ice'],['Flakes','snowfall'],['Streams','meltwater']]) {
        const id=prefix+suffix
        const binding=lines.find(s=>s.includes('id="'+id+'"'))
        const box=suffix==='Streams'&&p.runoffBox||p.box
        const [l,t,w,h]=box
        assert.ok(binding.includes('class="'+kind+'", minEffect=3, x='+l+', y='+(-t)+', width='+w+', height='+h))
        if(kind==='snow'||kind==='ice') {
            assert.ok(binding.includes('stages=6'))
            const [full]=probe(key,id+'Full',p.size,box)
            for(const phase of ['Grow','Thaw']) {
                let previous=0
                for(let step=1;step<6;step++) {
                    const [mass]=probe(key,id+phase+step,p.size,box)
                    assert.ok(previous<mass&&mass<full,id+phase+step)
                    previous=mass
                }
            }
        } else {
            const rows=kind==='snowfall'?8:4
            assert.ok(binding.includes('columns=4,rows='+rows+',frames='+(rows*4)))
            const masses=probe(key,id,kind==='meltwater'&&p.runoffTile||p.tile,box,4,rows)
            assert.ok(masses.every(m=>m>0)&&new Set(masses).size>rows*3,id+' motion')
        }
    }
})

test('Target V02 uses the existing lip slot and preserves the wind gap in every pose',()=>{
    const p=profiles.target
    assert.deepEqual(p.contact.byCover,{'2':'V02'})
    assert.match(lua,/id="TargetLip".*byCover=\{\[2\]="V02"\}/)
    const [left,top,w,h]=p.box,[width,height]=p.size
    for(const direction of ['Grow','Thaw']) {
        let prior=0
        for(let stage=1;stage<=6;stage++){
            const id='TargetLip'+(stage===6?'Full':direction+stage)+'V02'
            const [mass]=probe('target',id,p.size,p.box)
            assert(mass>prior,id+' did not grow')
            prior=mass
            const b=readTGA(new URL(id+'.tga',media))
            let l=0,r=0
            for(let i=0;i<width;i++) for(let j=0;j<height;j++) {
                const x=left+(i+.5)*w/width,y=top+(j+.5)*h/height
                if(y<5.4||y>15.4) continue
                const a=b[21+4*(i+j*width)]
                if(x>=63.25&&x<=73.5) assert(a<=51,id+' bridges bare metal')
                if(x<63.25) l+=a
                if(x>73.5) r+=a
            }
            if(stage===6) assert(l>0&&r>0,'both sides of the gap must hold snow')
        }
    }
})

test('Bounded HUD budgets at full strength',()=>{
    const files=readdirSync(media).filter(f=>f.endsWith('.tga'))
    const alternate=files.filter(f=>/^TargetLip(Full|Grow[1-5]|Thaw[1-5])V02\.tga$/.test(f))
    assert.equal(alternate.length,11)
    assert.equal(files.length-alternate.length,96)
    const active=files.filter(f=>!/(Grow|Thaw)\d/.test(f)&&!alternate.includes(f))
    assert.equal(active.length,16)
    assert.equal(readTGA(new URL('TargetLipFullV02.tga',media)).length,
        readTGA(new URL('TargetLipFull.tga',media)).length)
    const bytes=active.reduce((n,f)=>n+readTGA(new URL(f,media)).length-18,0)
    assert.ok(bytes<=21*1024**2,'active RGBA bytes '+bytes)
})
