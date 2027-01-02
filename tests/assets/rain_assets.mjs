import {test} from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,readdirSync} from 'node:fs'
import {readTGA} from '../../dev/pipeline/tga.mjs'
import {readMotionBLP} from '../../dev/motion_blp.mjs'
import {buttonRim} from '../../dev/water_material.mjs'

const media='Skycoat_Palettes/Media/Rain/'
const master=JSON.parse(readFileSync('docs/art/Rain/master.json'))
const meta=readFileSync('Skycoat_Palettes/Blizzard/RainData.lua','utf8')
const bbfMedia='Skycoat_BetterBlizzFrames/Media/Rain/'
const bbfMaster=JSON.parse(readFileSync('docs/art/BetterBlizzFrames/Rain/master.json'))
const bbfMeta=readFileSync('Skycoat_BetterBlizzFrames/Palettes/BBFRainData.lua','utf8')

test('The native and BBF rain packs have disjoint sources, tables and playback books',()=>{
    assert.ok(Object.keys(master).every(name=>!name.startsWith('BBF')))
    assert.equal(Object.keys(bbfMaster).length,11)
    assert.doesNotMatch(meta,/BBF/)
    for(const name of Object.keys(bbfMaster)){
        assert.ok(name.startsWith('BBF'))
        assert.ok(bbfMeta.includes('palette.rainData.'+name+'={'))
    }
    const motion=[]
    for(const {name,key,id} of plates()){
        if(!Object.hasOwn(bbfMaster,name)) continue
        const takes={R01:3,W02:3,R04:6}[id]
        if(!takes) continue
        for(const level of id==='R01'?['Light','Medium','']:['']){
            for(let i=2;i<=takes;i++) motion.push(key+level+'V'+i+'.blp')
        }
    }
    assert.deepEqual(readdirSync('Skycoat_BetterBlizzFrames/Media/Motion/Rain').sort(),motion.sort())
})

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
            }else if((name==='Player'||name==='Target') && row===get('W01')){
                assert.equal(row.protect,undefined,name+' masks wind with the unit artwork')
            }else if(name==='Sill'){
                assert.ok(row.box[1]+row.box[3]<=32,name+' enters chat')
            }else assert.ok(row.protect.length>0,name+' missing text or portrait guard')
        }
    }
})

test('only level ledges retain film, rounded and upright contours drain downhill',()=>{
    const curved=['Ring','Tracking','Calendar','Addons','Left','Right','WyvernLeft','WyvernRight']
    const upright=['Rail','West','East','Column']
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
    for(const [name,layers] of Object.entries({...master,...bbfMaster})) for(const row of layers){
        if(!row.effects.includes('R03')||row.flow) continue
        if(row.rim){
            assert.ok(row.effects.includes('R04') && row.protect.length>0,name)
            continue
        }
        for(const line of row.rails)
            for(let i=3;i<line.length;i+=2) assert.equal(line[i],line[1],name+' standing water off a ledge')
    }
})

function* plates(){
    for(const [name,rows] of Object.entries({...master,...bbfMaster})){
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
        const bbf=Object.hasOwn(bbfMaster,name)
        const entry=(bbf?bbfMeta:meta).split('\n').find(line=>line.includes('id="'+key+'"'))
        assert.ok(entry,key)
        const density=id==='R01' && row.density
        if(id==='R01') assert.equal(density.length,2,key)
        if(density) assert.match(entry,/byAmount=true/)
        const [x,y,width,height]=entry.match(/,x=([^,]+),y=([^,]+),width=([^,]+),height=([^,]+)/).slice(1).map(Number)
        const [left,top,span,depth]=row.box
        const stat=id==='R03'&&!row.flow
        const [cw,ch]=stat && row.filmCell ? row.filmCell : row.cell
        const cell=[width*cw/span,height*ch/depth]
        assert.ok(x>=left && -y>=top && x+width<=left+span && height-y<=top+depth,key+' outside its master')
        assert.ok(cell.every(Number.isInteger) && Number.isInteger((x-left)*cw/span) &&
            Number.isInteger((-y-top)*ch/depth),key+' shifted off the original pixel grid')
        if(!row.independent) assert.deepEqual(cell,[cw,ch])
        const frames=stat?1:row.frames||16
        const [cols,lines]=stat?[1,1]:entry.match(/columns=(\d+),rows=(\d+)/).slice(1).map(Number)
        assert.equal(frames,cols*lines)
        let previous=0
        for(const phase of stat?[1,2,3,4]:density?['Light','Medium','']:['']){
            const [w,h]=phase==='Light'?density[0]:phase==='Medium'?density[1]:cell
            const file=key+phase+'.tga'
            assert.ok(!seen.has(file))
            seen.add(file)
            const raw=readTGA((bbf?bbfMedia:media)+file)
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
    assert.deepEqual([...seen].sort(),[...readdirSync(media),...readdirSync(bbfMedia)].sort())
    assert.ok(bytes<64*1024*1024,'review texture budget before adding new atlases')
})

test('all unit wind variants pass in front of portraits and text',()=>{
    for(const name of ['Player','Target']){
        const {box:[left,top,w,h],cell:[cw,ch]}=master[name].find(r=>r.effects.includes('W01'))
        const [cx,cy]=name==='Player'?[36,35]:[157.5,32.5]
        for(let take=1;take<=3;take++){
            const key=name+'W01'
            const sheet=take===1?readTGA(media+key+'.tga'):
                readMotionBLP('Skycoat_Palettes/Media/Motion/Rain/'+key+'V'+take+'.blp')
            const data=take===1?sheet:sheet.d
            const width=take===1?data.readUInt16LE(12):sheet.width
            let face=false,bar=false
            for(let k=0;k<(data.length-18)/4;k++){
                if(data[21+4*k]<12) continue
                const x=left+(k%cw+.5)*w/cw,y=top+(Math.floor(k/width)%ch+.5)*h/ch
                if(Math.hypot(x-cx,y-cy)<26) face=true
                if(y>16 && y<48 && (name==='Player'?x>82 && x<185:x>10 && x<120)) bar=true
            }
            assert.ok(face && bar,key+' take '+take+' has a cutout')
        }
    }
})

test('round minimap drops pool at the rim, break cleanly and accelerate in every take',()=>{
    const row=master.Ring.find(r=>r.effects.includes('R04'))
    assert.equal(row.drops.length,9)
    for(const [lane,[x,y,fall]] of row.drops.entries()){
        const key='RingR04'+(lane?'Lane'+(lane+1):'')
        const entry=meta.split('\n').find(line=>line.includes('id="'+key+'"'))
        const [left,up,w,h]=entry.match(/,x=([^,]+),y=([^,]+),width=([^,]+),height=([^,]+)/).slice(1).map(Number)
        const [cols,rows,frames,seconds]=entry.match(/columns=(\d+),rows=(\d+),frames=(\d+),seconds=([\d.]+)/).slice(1).map(Number)
        const releases=new Set(),sizes=new Set()
        for(let take=1;take<=6;take++){
            const label=key+' take '+take
            const book=take===1?readTGA(media+key+'.tga'):
                readMotionBLP('Skycoat_Palettes/Media/Motion/Rain/'+key+'V'+take+'.blp').d
            const cw=w*row.cell[0]/row.box[2],ch=h*row.cell[1]/row.box[3]
            const poses=[]
            for(let f=0;f<frames;f++){
                let top=Infinity,bottom=-Infinity,mass=0,dx=0,dy=0
                for(let j=0;j<ch;j++) for(let i=0;i<cw;i++){
                    const k=(Math.floor(f/cols)*ch+j)*cw*cols+f%cols*cw+i
                    const alpha=book[21+4*k]
                    if(alpha<32) continue
                    const u=left+(i+.5)*w/cw-x,v=(j+.5)*h/ch-up-y
                    top=Math.min(top,v)
                    bottom=Math.max(bottom,v)
                    mass+=alpha
                    dx+=alpha*u
                    dy+=alpha*v
                }
                if(mass){
                    assert.ok(bottom-top<8,label+' trails a long strand')
                    assert.ok(Math.abs(dx/mass)<1,label+' drifts from its outlet')
                    poses.push({f,top,mass,y:dy/mass})
                }
            }
            // Continuous tracks can start mid-fall. A short transparent gap
            // can fall between samples, so find the return to the outlet.
            const gap=poses.findIndex((p,i)=>i && poses[i-1].y-p.y>fall*.5)
            if(gap>0) poses.push(...poses.splice(0,gap))
            const release=poses.findIndex(p=>p.top>1)
            assert.ok(release>=4,label+' detached before pooling')
            const pool=poses.slice(0,release),air=poses.slice(release)
            const full=Math.max(...pool.map(p=>p.mass))
            assert.ok(full>pool[0].mass*1.5,label+' never grew')
            assert.ok(air.length>=4 && air.every(p=>p.top>1),label+' reattached or vanished')
            const mid=air[Math.floor((air.length-1)/2)]
            assert.ok(air.at(-1).y>fall*.75 && air.at(-1).y-mid.y>mid.y-air[0].y,label+' no accelerating fall')
            releases.add(air[0].f)
            sizes.add(Math.round(full/500))
        }
        assert.ok(releases.size>=2 && sizes.size>=2,key+' repeats one take')
        assert.equal(frames,32)
        assert.equal(seconds,1.48)
    }
})

test('gamepad film keeps a thin reflection at the outlets without permanent lenses',()=>{
    const ref=JSON.parse(readFileSync('docs/art/ActionBar-Gamepad/reference.json'))
    const px=ref.baseUnitToPixels*ref.effectiveScale
    for(const name of ['PadSquare','PadRound']){
        const [row]=master[name]
        const {outlet}=buttonRim(row.rim)
        const [l,t,w,h]=row.box
        const [fw,fh]=row.filmCell
        for(let stage=1;stage<=4;stage++){
            const film=readTGA(media+name+'R03'+stage+'.tga')
            const wet=[]
            for(let j=0;j<fh;j++) for(let i=0;i<fw;i++){
                const alpha=film[21+4*(j*fw+i)]
                assert.ok(alpha<=176,name+' has a permanent opaque bead')
                if(alpha>=26) wet.push([l+(i+.5)*w/fw,t+(j+.5)*h/fh])
            }
            for(let take=1;take<=6;take++){
                const [x,y]=outlet(take).at(1)
                for(const side of [-1,1]) assert.ok(wet.some(([u,v])=>
                    Math.hypot(u-x*side,v-y)*px<1),name+' dry outlet at stage '+stage)
            }
        }
    }
})

test('all gamepad takes gather, detach vertically and clear the rim before restarting',()=>{
    for(const name of ['PadSquare','PadRound','PadSquareUpper','PadRoundUpper']){
        const [row]=master[name]
        const {outlet}=buttonRim(row.rim)
        const [l,t,w,h]=row.box
        const [cw,ch]=row.cell
        const cols=Number(meta.split('\n').find(line=>line.includes('id="'+name+'R04"')).match(/columns=(\d+)/)[1])
        const positions=new Set(),releaseFrames=new Set()
        for(let take=1;take<=6;take++){
            const stem=name+'R04'
            const data=take===1?readTGA(media+stem+'.tga'):
                readMotionBLP('Skycoat_Palettes/Media/Motion/Rain/'+stem+'V'+take+'.blp').d
            const [x,y]=outlet(take).at(1)
            let flank=false,gather=0,flight=0
            for(let f=0;f<row.frames;f++){
                let touches=false,weight=0,dx=0
                for(let j=0;j<ch;j++) for(let i=0;i<cw;i++){
                    const k=(Math.floor(f/cols)*ch+j)*cw*cols+f%cols*cw+i
                    const alpha=data[21+4*k]
                    if(alpha<26) continue
                    const u=l+(i+.5)*w/cw,v=t+(j+.5)*h/ch
                    if(name.endsWith('Upper')){
                        // Compact and focused layouts share the same art.
                        const limit=name.includes('Square')?Math.min(34*40/32,46)-20:Math.min(36*38/30,46)-19
                        assert.ok(v<limit,name+' intrudes on the lower button')
                    }
                    if(Math.abs(v)<3 && Math.abs(u)>row.rim.size/2-3) flank=true
                    if(Math.hypot(u-x,v-y)<1) touches=true
                    if(v>y+4){
                        weight+=alpha
                        dx+=alpha*u
                    }
                }
                if(touches){
                    assert.ok(flank && !flight,name+' drop skipped its flank or reattached')
                    gather++
                }else if(weight){
                    assert.ok(gather>=3 && Math.abs(dx/weight-x)<1,name+' detached outside its outlet')
                    if(!flight){
                        positions.add(Math.round(dx/weight*2))
                        releaseFrames.add(f)
                    }
                    flight++
                }
            }
            assert.ok(flight>=(name.endsWith('Upper')?2:4),name+' insufficient flight in take '+take)
        }
        assert.ok(positions.size>=3 && releaseFrames.size>=2,name+' repeats one release')
    }
})
