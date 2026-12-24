import {test} from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,readdirSync} from 'node:fs'
import {readTGA} from '../dev/tga.mjs'

const media='Skycoat_Palettes/Media/Rain/'
const master=JSON.parse(readFileSync('docs/art/Rain/master.json'))
const meta=readFileSync('Skycoat_Palettes/RainData.lua','utf8')

test('concept surfaces include showers, wind, runoff and a single protected lightning pulse',()=>{
    for(const name of ['Player','Target','Ring','Tracker','Main','Grid','GridB','XP','XPLeft','XPRight','Sill']){
        const layers=master[name]
        const get=id=>layers.find(r=>r.effects.includes(id))
        assert.ok(get('R01').density.length===2 && get('W02') && get('R04'),name)
        assert.ok(get('W01').lanes.length>0,name)
        const flash=get('L03')
        assert.equal(flash.frames,8)
        assert.equal(flash.seconds,.45)
        for(const row of [flash,get('W01')]){
            if(['Main','Grid','GridB','XP','XPLeft','XPRight'].includes(name)){
                assert.ok(row.box[1]+row.box[3]<=0,name+' reaches the button faces')
            }else if(name==='Sill'){
                assert.ok(row.box[1]+row.box[3]<=32,name+' enters chat')
            }else assert.ok(row.protect.length>0,name+' missing text or portrait guard')
        }
    }
})

test('only level ledges retain film, rounded and upright contours drain downhill',()=>{
    const curved=['Ring','Compass','Tracking','Calendar','Addons','Left','Right','WyvernLeft','WyvernRight']
    const upright=['Rail','NextV','West','East','Column']
    assert.deepEqual(master.Head.flatMap(r=>r.effects),['R01','W02','W01','L03'])
    assert.ok(master.Head.every(r=>!r.rails||r.wall))
    for(const name of [...curved,...upright,'Player','Target']){
        const layers=master[name]
        assert.ok(layers.some(r=>r.effects.includes('R03') && r.flow?.length),name)
        if(name==='Player'||name==='Target') continue
        for(const row of layers){
            if(row.effects.includes('R03')) assert.ok(row.flow,name)
            if(row.rails) assert.ok(row.wall,name+' would generate a splash ring')
            for(const drop of row.drops||[]) assert.ok(drop[2]>0 && (drop[4] || row.wall),name)
        }
    }
    for(const [name,layers] of Object.entries(master)) for(const row of layers){
        if(!row.effects.includes('R03')||row.flow) continue
        for(const line of row.rails)
            for(let i=3;i<line.length;i+=2) assert.equal(line[i],line[1],name+' standing water off a ledge')
    }
})

function* plates(){
    for(const [name,rows] of Object.entries(master)){
        for(const row of rows) for(const id of row.effects){
            const count=row.independent?(row.drops||row.flow).length:row.streams||1
            for(let i=0;i<count;i++){
                const key=name+(row.tag||'')+id+(i?'Lane'+(i+1):'')
                yield {name,row,key,id}
            }
        }
    }
}

test('rain plates ship straight-alpha cells with safe boundaries, real motion and nested wet stages',()=>{
    const seen=new Set()
    let bytes=0
    for(const {name,row,key,id} of plates()){
        const entry=meta.split('\n').find(line=>line.includes('id="'+key+'"'))
        assert.ok(entry,key)
        const density=id==='R01' && row.density
        if(id==='R01') assert.equal(density.length,2,key)
        if(density) assert.match(entry,/byAmount=true/)
        const [x,y,width,height]=entry.match(/,x=([^,]+),y=([^,]+),width=([^,]+),height=([^,]+)/).slice(1).map(Number)
        const [left,top,span,depth]=row.box
        const [cw,ch]=row.cell
        const cell=[width*cw/span,height*ch/depth]
        assert.ok(x>=left && -y>=top && x+width<=left+span && height-y<=top+depth,key+' outside its master')
        assert.ok(cell.every(Number.isInteger) && Number.isInteger((x-left)*cw/span) &&
            Number.isInteger((-y-top)*ch/depth),key+' shifted off the original pixel grid')
        if(!row.independent) assert.deepEqual(cell,row.cell)
        const stat=id==='R03'&&!row.flow
        const frames=stat?1:row.frames||16
        const [cols,lines]=stat?[1,1]:entry.match(/columns=(\d+),rows=(\d+)/).slice(1).map(Number)
        assert.equal(frames,cols*lines)
        let previous=0
        for(const phase of stat?[1,2,3,4]:density?['Light','Medium','']:['']){
            const [w,h]=phase==='Light'?density[0]:phase==='Medium'?density[1]:cell
            const file=key+phase+'.tga'
            assert.ok(!seen.has(file))
            seen.add(file)
            const raw=readTGA(media+file)
            bytes+=raw.length
            assert.deepEqual([raw[2],raw[16],raw[17]],[2,32,40])
            assert.equal(raw.length,18+w*h*4*frames)
            assert.equal(raw.readUInt16LE(12),w*cols)
            assert.equal(raw.readUInt16LE(14),h*lines)
            for(const size of [w*cols,h*lines]) assert.ok(size<=2048 && (size&(size-1))===0)
            const mass=Array(frames).fill(0)
            const occupied=!stat && new Uint8Array(w*h)
            for(let j=0;j<h*lines;j++) for(let i=0;i<w*cols;i++){
                const alpha=raw[21+4*(i+j*w*cols)]
                if(!alpha) continue
                if(occupied) occupied[i%w+(j%h)*w]++
                assert.ok(i%w && j%h && i%w!==w-1 && j%h!==h-1,file+' edge bleed')
                const u=x+(i%w+.5)*width/w,v=-y+(j%h+.5)*height/h
                for(const [a,b,c,d] of row.protect||[]){
                    assert.ok(d==null?Math.hypot(u-a,v-b)>=c:u<a||u>c||v<b||v>d,file+' guard')
                }
                if(name==='Row'||name==='Column'||name==='Button'){
                    const dx=u%47,dy=v%47
                    assert.ok(!(dx>=9&&dx<=43&&dy>=5&&dy<=15 ||
                        dx>=10&&dx<=35&&dy>=15&&dy<=31 ||
                        dx>=3&&dx<=42&&dy>=31&&dy<=41.5),file+' obscures a button')
                }
                mass[Math.floor(i/w)+cols*Math.floor(j/h)]+=alpha
            }
            const coverage=mass.reduce((sum,n)=>sum+n,0)/(w*h*frames)
            assert.ok(coverage>previous,file+' is blank or did not grow')
            if(entry.includes('pulse=true')){
                assert.equal(mass[0]+mass.at(-1),0,file+' visible at a rest boundary')
            }else if(!row.independent) assert.ok(mass[0]>0,file+' blank first frame')
            if(!stat) assert.ok(new Set(mass).size>=4,file+' is static')
            if(id==='L03'){
                assert.equal(mass.at(-1),0,file+' visible after flash')
                assert.equal(mass[0],Math.max(...mass),file+' does not start with the strike')
            }
            if(occupied) assert.ok(!occupied.includes(frames),file+' has a permanent water pixel')
            previous=coverage
        }
    }
    assert.deepEqual([...seen].sort(),readdirSync(media).sort())
    assert.ok(bytes<64*1024*1024,'review texture budget before adding new atlases')
})
