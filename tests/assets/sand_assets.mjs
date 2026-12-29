import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,readdirSync} from 'node:fs'
import {readTexture} from '../helpers/winter.mjs'
import {readMotionBLP} from '../../dev/motion_blp.mjs'
import {zones} from '../../dev/wind_paths.mjs'
import {master as action} from '../../dev/action_studio.mjs'
import {gravityPaths,shed} from '../../dev/sand_gravity.mjs'

const dir='Skycoat_Palettes/Media/Sand/'
const master=JSON.parse(readFileSync('docs/art/Sand/master.json'))
const sheets=['D01Light','D01Medium','D01Gale','D01']
const sides=['Rail','Flank','ShortFlank']
const ledges=['Player','Target','Ring','Header','Tracker','Left','Right','WyvernLeft','WyvernRight']
const spills=['D01SpillA','D01SpillB','D01SpillC','D01SpillD','D01SpillE','D01SpillF']
const names=['Player','Target','Ring','Header','Tracker','Sill','Main','Grid','GridB','Head',
    'Left','Right','WyvernLeft','WyvernRight','XP','XPLeft','XPRight']
const suffixes=[...sheets]
for(let i=1;i<=8;i++) suffixes.push('D02P'+i,'D03P'+i)
const read=name=>readTexture(name,dir)

test('D01–D03 include all native surfaces and only the expected production TGAs',()=>{
    const expected=names.flatMap(id=>suffixes.map(end=>id+end+'.tga'))
    for(const id of ledges) expected.push(...spills.map(end=>id+end+'.tga'))
    for(const id of sides) {
        assert(master.profiles[id].motionOnly)
        expected.push(...sheets.map(end=>id+end+'.tga'))
    }
    assert.deepEqual(readdirSync(dir).sort(),expected.sort())
    assert.equal(master.stages,8)
    assert.equal(master.frames,16)
    assert.equal(Object.keys(master.poses).length,5)
})

test('D01 shares one set of motion variants between both wind directions',()=>{
    const expected=[]
    for(const id of [...names,...sides]) {
        const versions=sides.includes(id)?[2,3,4,5,6]:[2,3,4]
        for(const v of versions) expected.push(...sheets.map(end=>id+end+'V'+v+'.blp'))
    }
    assert.deepEqual(readdirSync('Skycoat_Palettes/Media/Motion/Sand').sort(),expected.sort())
})

// This uses the Studio contours, independently of the generator's sampling.
function supported(id,s,x,y) {
    if(s.arc) {
        const [cx,cy,r]=s.arc
        if(Math.hypot(x-cx,y-cy)>=r-1 && Math.abs(Math.atan2(x-cx,cy-y))*180/Math.PI<=34) return true
    }
    if(s.contact) {
        const crown=action.surfaces[s.contact].contacts[1]
        for(let i=1;i<crown.length;i++) {
            const [a,b]=crown[i-1],[c,d]=crown[i]
            const slope=(d-b)/(c-a)
            if(x>=a&&x<=c&&Math.abs(Math.atan(slope))<=34*Math.PI/180&&y<=b+(x-a)*slope+1) return true
        }
        return false
    }
    const [a,b,top]=s.ledges?.[0]||[]
    const limit={Player:12,Target:9.4,Tracker:8,Header:2.7}[id]
    return x>=a&&x<=b&&y<=(limit??top+1)
}

// Independently classify protected texels once per canvas. No filtering may
// pull pixels from a neighbouring cell into the HUD.
function guards(id,s,[w,h],air) {
    const [left,baseTop,width,baseHeight]=s.box
    const height=air&&s.airHeight||baseHeight,top=baseTop+baseHeight-height
    const blocked=new Uint8Array(w*h)
    const holes=s.protect||Object.values(zones[id]||{})
    for(let j=0;j<h;j++) for(let i=0;i<w;i++) {
        const x=left+(i+.5)*width/w,y=top+(j+.5)*height/h
        if(!i||!j||i===w-1||j===h-1||!air&&!supported(id,s,x,y)||
            holes.some(([a,b,c,d])=>d===undefined?Math.hypot(x-a,y-b)<c:x>=a&&x<=c&&y>=b&&y<=d))
            blocked[j*w+i]=1
    }
    return blocked
}

test('every dune grows on its fixed footprint, washing darkens and erodes the same material',()=>{
    for(const [id,s] of Object.entries(master.profiles)) {
        if(s.motionOnly) continue
        const blocked=guards(id,s,s.size,false)
        let dryMass=0,wetMass=0,lastDry,lastWet
        for(let stage=1;stage<=8;stage++) {
            const dry=read(id+'D02P'+stage),wet=read(id+'D03P'+stage)
            for(const image of [dry,wet]) assert.deepEqual([image.width,image.height],s.size)
            let a=0,b=0,light=0,dark=0
            for(let k=3;k<dry.bytes.length;k+=4) {
                const d=dry.bytes[k],w=wet.bytes[k]
                if(w>d||d&&blocked[k>>2]||lastDry&&(lastDry[k]>d||lastWet[k]>w))
                    assert.fail(id+' phase '+stage+' invalid alpha at byte '+k)
                a+=d
                b+=w
                light+=dry.bytes[k-2]*d
                dark+=wet.bytes[k-2]*w
            }
            assert(a>dryMass&&b>wetMass&&a>b&&light/a>dark/b,id+' phase '+stage)
            dryMass=a
            wetMass=b
            lastDry=dry.bytes
            lastWet=wet.bytes
        }
    }
})

test('D02 and D03 have continuous, rounded silhouettes at every stage',()=>{
    // Sum alpha vertically to measure subpixel coverage. A straight slope
    // has zero second difference, while saw teeth and blunt cuts spike.
    for(const id of names) for(const material of ['D02P','D03P']) for(let stage=1;stage<=8;stage++) {
        const key=id+material+stage
        const {width,height,bytes}=read(key)
        const depth=new Float64Array(width)
        let columns=0,bending=0
        for(let x=0;x<width;x++) {
            let previous
            for(let y=0;y<height;y++) {
                const alpha=bytes[4*(y*width+x)+3]
                if(!alpha) continue
                if(previous!==undefined && previous+1!==y) assert.fail(key+' detached grain at '+[x,y])
                previous=y
                depth[x]+=alpha/255
            }
            if(depth[x]>0) columns++
        }
        for(let x=1;x<width-1;x++) {
            const change=Math.abs(depth[x-1]+depth[x+1]-2*depth[x])
            if(change>=2) assert.fail(key+' abrupt step at column '+x)
            bending+=change
        }
        assert(bending/columns<.26,key+' jagged silhouette')
    }
})

test('D01 wind stays continuous, independent releases have clear seams and protected contents',()=>{
    for(const [id,s] of Object.entries(master.profiles)) {
        const blocked=guards(id,s,s.cell,true),[cw,ch]=s.cell
        // The space below a circular rim is crossed only by detached grains.
        // A combined wind + spill sheet here defeats even a perfect Lua pause.
        const below=s.arc&&(s.arc[1]+s.arc[2]+2-s.box[1])*ch/s.box[3]
        const seen=new Set()
        const banks=ledges.includes(id)?[...sheets,...spills]:sheets
        for(const suffix of banks) {
            const {bytes,width,height}=read(id+suffix)
            const cols=width/cw
            const frames=s.motionOnly?32:16
            assert.equal(cols*(height/ch),frames)
            assert(Number.isInteger(cols)&&Number.isInteger(height/ch))
            const loads=Array(frames).fill(0)
            let detached=false
            for(let y=0;y<height;y++) for(let x=0;x<width;x++) {
                const a=bytes[4*(y*width+x)+3]
                if(!a) continue
                if(s.arc&&y%ch+.5>below) detached=true
                if(blocked[(y%ch)*cw+x%cw]) assert.fail(id+suffix+' spills at '+[x,y])
                loads[Math.floor(y/ch)*cols+Math.floor(x/cw)]+=a
            }
            if(s.arc) assert.equal(detached,spills.includes(suffix),id+suffix+' below rim')
            if(spills.includes(suffix)) {
                assert.equal(loads[0]+loads.at(-1),0,id+suffix+' must switch on empty frames')
                assert(loads.filter(n=>n>0).length>=4,id+suffix+' empty release')
            } else assert(loads.every(n=>n>0)&&new Set(loads).size>=8,id+suffix)
            seen.add(loads.join())
        }
        assert.equal(seen.size,banks.length,id)
    }
})

test('grains travel downhill, detach above the equator and accelerate in free fall',()=>{
    for(const id of ['Player','Target','Ring','Header','Tracker','Left','Right','WyvernLeft','WyvernRight',...sides]) {
        const s=master.profiles[id],tracks=gravityPaths(s)
        assert(tracks.length>0,id)
        for(const [i,t] of tracks.entries()) {
            assert(t.releaseTime>0 && t.releaseTime<t.duration && t.duration<s.seconds,id)
            let last=t.at(0)
            for(let step=1;step<=100;step++) {
                const p=t.at(step*t.duration/100)
                assert(p[1]>last[1] && p[3]>0,id)
                last=p
            }
            const [x,y,vx,vy]=t.at(t.releaseTime)
            assert(last[3]>vy && last[2]===vx && Math.abs(last[1]-s.box[1]-s.box[3])<1e-6,id)
            if(i>=(s.slides?.length||0)) {
                const [cx,cy,r]=s.arc
                assert(y<cy && Math.abs(Math.hypot(x-cx,y-cy)-r)<1e-6,id)
                assert((x-cx)*vx>0 && Math.hypot(last[0]-cx,last[1]-cy)>r,id)
            }
        }
    }
})

test('sand spills in small bursts with a shared pause across all tracks of one surface',()=>{
    for(const [id,s] of Object.entries(master.profiles)) {
        const frames=s.frames||master.frames
        const tracks=gravityPaths(s)
        // Count grains before rasterization, independent of tint, clipping and
        // the additional soft halo. Each live grain samples its trajectory once.
        const counts=tracks.map(()=>new Uint16Array(frames))
        let frame
        const lanes=tracks.map((t,i)=>({...t,at(age){
            counts[i][frame]++
            return t.at(age)
        }}))
        const cases=s.motionOnly?[[0,12],[1,26],[2,48],[3,20]]:spills.map((_,i)=>[i<3?2:1,48,i%3])
        for(const [strength,limit,motif] of cases) {
            for(const row of counts) row.fill(0)
            for(frame=0;frame<frames;frame++) shed(s,lanes,strength,frame/frames,()=>{},motif)
            for(const [i,row] of counts.entries()) {
                const label=id+' lane '+i+' '+(s.motionOnly?'strength '+strength:spills[motif])
                if(!s.motionOnly&&motif<tracks.length&&motif!==i) {
                    assert(!row.some(Boolean),label+' used another release path')
                    continue
                }
                // Mean occupancy divided by travel time gives grains per second.
                const rate=row.reduce((a,b)=>a+b)/frames/tracks[i].duration
                assert(rate>0 && rate<=limit,label+' emits '+rate+' grains/s')
                if(!s.motionOnly) assert(row[0]===0&&row.at(-1)===0,label+' never pauses')
            }
        }
    }
})

test('side sheets carry grains downwards across successive native frames',()=>{
    for(const id of sides) for(const sheet of sheets) {
        const {bytes,width}=read(id+sheet)
        const {cell:[w,h],frames,seconds,box}=master.profiles[id]
        const lanes=Array.from({length:frames},(_,frame)=>{
            const row=new Float64Array(h)
            const offset=frame%(width/w)*w+Math.floor(frame/(width/w))*h*width
            for(let y=0;y<h;y++) for(let x=0;x<w;x++) row[y]+=bytes[4*(offset+y*width+x)+3]
            return row
        })
        // Remove the steady silhouette. A static strip, even a bright one,
        // should contribute nothing to the motion signal.
        for(let y=0;y<h;y++) {
            const mean=lanes.reduce((sum,row)=>sum+row[y],0)/frames
            for(const row of lanes) row[y]-=mean
        }
        // Predict one frame of near-vertical fall from v² = v0² + 2gy.
        // Compare with the same displacement upwards, including the loop seam.
        const dt=seconds/frames,scale=h/box[3]
        let down=0,up=0,energy=0
        for(const [f,a] of lanes.entries()) {
            const b=lanes[(f+1)%frames]
            for(let y=0;y<h;y++) {
                const speed=Math.sqrt(18**2+2*375*(y+.5)/scale)
                const next=y+Math.round(scale*(speed*dt+.5*375*dt*dt))
                if(next>=h) break
                down+=a[y]*b[next]
                up+=a[next]*b[y]
                energy+=a[y]*a[y]
            }
        }
        assert(down>.5*energy && down>2*Math.abs(up),id+sheet+' should move down')
    }
})

test('XP sand plumes use the same vertical range as the adjacent action bars',()=>{
    // Measure the middle 90% of airborne alpha across the loop, ignoring faint outliers.
    function span({width,height,bytes},cellHeight,uiHeight) {
        assert.equal(height,8*cellHeight)
        const rows=new Float64Array(cellHeight)
        for(let y=0;y<height;y++) for(let x=0;x<width;x++)
            rows[y%cellHeight]+=bytes[(y*width+x)*4+3]
        const total=rows.reduce((a,b)=>a+b,0)
        assert(total>0)
        function quantile(p) {
            let mass=0
            return rows.findIndex(alpha=>(mass+=alpha)>=p*total)
        }
        return (quantile(.95)-quantile(.05)+1)*uiHeight/cellHeight
    }
    const {Grid,XP}=master.profiles
    for(const sheet of sheets) {
        const reference=span(read('Grid'+sheet),Grid.cell[1],Grid.box[3])
        for(const id of ['XP','XPLeft','XPRight']) {
            const key=id+sheet
            for(let v=1;v<=4;v++) {
                const tex=v===1?read(key):readMotionBLP('Skycoat_Palettes/Media/Motion/Sand/'+key+'V'+v+'.blp')
                if(v!==1) tex.bytes=tex.d.subarray(18)
                assert.equal(tex.width,XP.cell[0]*(id==='XP'?2:1))
                const ratio=span(tex,XP.cell[1],XP.airHeight)/reference
                assert(ratio>=.8&&ratio<=1.25,key+' V'+v+' height ratio '+ratio)
            }
        }
    }
})

test('each XP half is the corresponding window of every full contact and FlipBook frame',()=>{
    for(const suffix of suffixes) {
        const full=read('XP'+suffix)
        const columns=sheets.includes(suffix)?2:1
        for(const [side,name] of ['XPLeft','XPRight'].entries()) {
            const half=read(name+suffix)
            assert.equal(half.width*2,full.width)
            assert.equal(half.height,full.height)
            const bytes=half.width*4/columns
            for(let i=0;i<half.height*columns;i++) {
                const start=(2*i+side)*bytes
                assert(half.bytes.subarray(i*bytes,(i+1)*bytes).equals(full.bytes.subarray(start,start+bytes)),name+suffix)
            }
        }
    }
})
