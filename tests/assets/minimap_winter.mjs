import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,readdirSync} from 'node:fs'

import {readTexture,checkSeam} from "../helpers/winter.mjs"

const json=path=>JSON.parse(readFileSync(path))
const dir='docs/art/Minimap-Standardring/Winter/'
const master=json(dir+'master.json')
const {layers,plate,protected:zones}=master
const out='Skycoat_Palettes/Media/Minimap/StandardRing/'
const player='Skycoat_Palettes/Media/PlayerFrame/Winter/'
const tip=json(dir+master.tip.source)
const files=readdirSync(out).filter(f=>f.endsWith('.tga'))
const motifs=[master,...master.alternatives.map(name=>json(dir+name))]
const suffix=id=>id==='V01'?'':id
const flight=id=>json(dir+(suffix(id)?id+'/':'')+'S04-path-ui.json')
const texture=(name,folder=out)=>readTexture(name,folder)
test('lower fringe follows the metal and leaves the coordinate readout clear',()=>{
    const [cx,cy]=master.ring.center
    const [left,top,w,h]=layers.I03.box
    const image=texture('I03Full')
    let west=0,east=0
    for(let i=0;i<image.width;i++) {
        const x=left+(i+.5)*w/image.width
        let first=Infinity,last=-Infinity
        for(let j=0;j<image.height;j++) {
            if(image.bytes[4*(j*image.width+i)+3]<55) continue
            const y=top+(j+.5)*h/image.height
            first=Math.min(first,y)
            last=Math.max(last,y)
        }
        if(last<=0) continue
        const edge=cy+Math.sqrt(master.ring.contact**2-(x-cx)**2)
        if(x>101&&x<152) assert(last<=edge+1,'coordinate area')
        if(last>edge+8) {
            assert(first<edge+.7&&first>edge-4,'unattached shoulder at '+x)
            if(x<cx) west++
            else east++
        }
    }
    assert(west>12&&east>12)
    assert(Math.abs(master.tip.socket[0]-cx)>28)
})
function checkCells(image,box,size,grid=[1,1,1]) {
    const [columns,rows,frames]=grid
    const [cw,ch]=size
    const [left,top,w,h]=box
    const [x0,y0,r]=zones.disc
    const [l,t,right,b]=zones.north
    assert.deepEqual([image.width,image.height],[cw*columns,ch*rows])
    for(let frame=0;frame<frames;frame++) {
        let mass=0
        const base=(frame%columns)*cw+Math.floor(frame/columns)*ch*image.width
        for(let j=0;j<ch;j++) for(let i=0;i<cw;i++) {
            const alpha=image.bytes[4*(base+j*image.width+i)+3]
            if(!alpha) continue
            const x=left+(i+.5)*w/cw,y=top+(j+.5)*h/ch
            assert(Math.hypot(x-x0,y-y0)>r,'disc')
            assert(x<l||x>right||y<t||y>b,'north')
            if(frames>1) assert(i>0&&i<cw-1&&j>0&&j<ch-1,'atlas boundary')
            mass+=alpha
        }
        assert(mass>0,'empty cell '+frame)
    }
}
test('all ring textures and native cells preserve the disc and the north marker',()=>{
    for(const file of files.filter(f=>!f.startsWith('Header'))) {
        const name=file.slice(0,-4),id=name.slice(0,3)
        if(id==='S04' && name.endsWith('Motion')) {
            const spec=flight(name.slice(3,6))
            checkCells(texture(name),spec.box,master.release.cell,master.release.book)
            continue
        }
        const spec=id==='I05'?plate:layers[id==='R05'||id==='S04'?'S02':id]
        checkCells(texture(name),spec.box,spec.size,name.endsWith('Motion')?plate.book:spec.loop)
    }
})
test('deep snow forms separate lower banks outside the metal at both shoulders',()=>{
    const {box:[x,y,w,h]}=layers.S03
    const {bytes,width,height}=texture('S03Full')
    let left=0,right=0
    for(let j=0;j<height;j++) for(let i=0;i<width;i++) {
        if(bytes[(j*width+i)*4+3]<120) continue
        const dx=x+(i+.5)*w/width-126.5,dy=y+(j+.5)*h/height-126.5
        if(dy>52 && Math.hypot(dx,dy)>108 && Math.abs(dx)>25) {
            if(dx<0) left++
            else right++
        }
    }
    assert(left>20 && right>20,'missing overhangs at 5 and 7 o’clock')
})
test('the side pockets meet the crown without repainting its crest or the released snow',()=>{
    const side=texture('S03Full')
    const [sx,sy,sw,sh]=layers.S03.box
    const [left,top,w,h]=layers.S02.box
    for(const {variant} of motifs) {
        const crown=texture('S02Full'+suffix(variant))
        const rest=texture('S04'+variant+'Rest9')
        let contact=0
        for(let j=0;j<crown.height;j++) for(let i=0;i<crown.width;i++) {
            const k=4*(i+j*crown.width)+3
            if(crown.bytes[k]<60) continue
            const x=left+(i+.5)*w/crown.width,y=top+(j+.5)*h/crown.height
            const u=Math.floor((x-sx)*side.width/sw),v=Math.floor((y-sy)*side.height/sh)
            if(side.bytes[4*(u+v*side.width)+3]<60) continue
            assert(y>master.ring.center[1]-master.ring.contact*.5,variant+' double crest')
            assert.equal(rest.bytes[k],crown.bytes[k],variant+' side underneath a loose lip')
            contact++
        }
        assert(contact>0,variant+' disconnected side pockets')
    }
})

test('both ends of the intact ice plate return to the edge of the compass',()=>{
    const full=texture(plate.id+'Intact')
    const [left,top,w,h]=plate.box,[cx,cy]=master.ring.center
    const depths=[]
    for(let j=0;j<full.height;j++) {
        let depth=0
        for(let i=0;i<full.width;i++) {
            if(full.bytes[4*(i+j*full.width)+3]<100) continue
            const x=left+(i+.5)*w/full.width,y=top+(j+.5)*h/full.height
            depth=Math.max(depth,Math.hypot(x-cx,y-cy)-master.ring.contact)
        }
        if(depth>0) depths.push(depth)
    }
    assert(depths[0]<1.5&&depths.at(-1)<1.5)
    assert(Math.max(...depths)>4,'lost the curved ice shoulder')
    for(let i=1;i<depths.length;i++)
        assert(Math.abs(depths[i]-depths[i-1])<1.4,'step in the outer ice contour')
})
test('the header accumulates on both edges while clearing the entire zone label',()=>{
    const header=files.filter(f=>f.startsWith('Header'))
    assert(header.includes('HeaderS02Full.tga') && header.includes('HeaderI03Full.tga'))
    for(const file of header) {
        const id=file.slice(6,9)
        const spec=master.header.layers[id==='R05'?'S02':id]
        const image=texture(file.slice(0,-4))
        const [x,y,w,h]=spec.box
        checkCells(image,[x+50.5,y-30,w,h],spec.size,spec.loop)
        const [cw,ch]=spec.size
        let upper=false,lower=false
        for(let j=0;j<image.height;j++) for(let i=0;i<image.width;i++) {
            if(!image.bytes[4*(j*image.width+i)+3]) continue
            const u=x+(i%cw+.5)*w/cw,v=y+(j%ch+.5)*h/ch
            assert(u<7 || u>119 || v<5.5 || v>19.5,file+' overlapped zone name')
            upper ||= v< -3
            lower ||= v>29
        }
        if(file==='HeaderS02Full.tga') assert(upper)
        if(file==='HeaderI03Full.tga') assert(lower)
    }
})
test('all four shared rainfilm poses clear the entire zone label',()=>{
    const [l,t,r,b]=master.header.protectedUI
    const {box:[x,y,w,h],cell:[cw,ch]}=json('docs/art/Rain/master.json').Header.find(row=>row.effects.includes('R03'))
    for(let n=1;n<=4;n++) {
        const image=texture('HeaderR03'+n,'Skycoat_Palettes/Media/Rain/')
        assert.deepEqual([image.width,image.height],[cw,ch])
        for(let j=0;j<ch;j++) for(let i=0;i<cw;i++) {
            if(!image.bytes[4*(j*cw+i)+3]) continue
            const u=x+(i+.5)*w/cw,v=y+(j+.5)*h/ch
            assert(u<l || u>r || v<t || v>b,'water on the zone name')
        }
    }
})
test('every shared powder gust travels past both outer shoulders of the ring',()=>{
    const {variants,tracks,book:[cols,rows,frames]}=json('docs/art/StormGusts/master.json')
    const {cell:[w,h],box:[x,,width]}={...json('docs/art/IceWind/master.json').tracks.Ring,...tracks.Ring}
    const [cx]=master.ring.center
    for(const variant of Object.keys(variants)){
        const a=texture('RingW02'+variant,'Skycoat_Palettes/Media/Gusts/')
        assert.deepEqual([a.width,a.height],[w*cols,h*rows])
        let left=0,right=0
        const poses=new Set()
        for(let frame=0;frame<frames;frame++){
            const start=frame%cols*w+Math.floor(frame/cols)*h*a.width
            let moment=0
            for(let j=0;j<h;j++) for(let i=0;i<w;i++){
                const alpha=a.bytes[4*(start+j*a.width+i)+3]
                const u=x+(i+.5)*width/w
                if(u<cx-master.ring.contact) left+=alpha
                if(u>cx+master.ring.contact) right+=alpha
                moment+=i*alpha
            }
            // The first and last cells are transparent between gusts.
            if(frame===0 || frame===frames-1) assert.equal(moment,0)
            else {
                assert(moment>0)
                poses.add(moment)
            }
        }
        assert(left && right && poses.size===frames-2,variant)
    }
})
test('the shared icicle and its entire release stay below the round map',()=>{
    const [x,y]=master.tip.socket
    const spec=tip.layers.I03Tip
    const [dx,dy,w,h]=spec.box
    for(const file of readdirSync(player).filter(f=>/^I03Tip.*\.tga$|^I04Rest\.tga$/.test(f))) {
        checkCells(texture(file.slice(0,-4),player),[x+dx,y+dy,w,h],spec.size)
    }
    const {columns,rows,frames,cell}=tip.break
    checkCells(texture('I04Fall',player),[x+dx,y+dy,w,h*cell[1]/spec.size[1]],cell,[columns,rows,frames])
})
for(const id of ['S02','S03','HeaderS02']) for(const motif of id==='S03'?[master]:motifs) {
    const tail=suffix(motif.variant)
    test(id+tail+' reserves visible growth for deep snow and thaws inside the same footprint',()=>{
        const stages=id==='S03'?5:9
        let previous=0
        const full=texture(id+'Full'+tail).bytes
        let mass=0
        for(let k=3;k<full.length;k+=4) mass+=full[k]
        for(let i=1;i<stages;i++) {
            const grow=texture(id+'Grow'+i+tail).bytes
            const thaw=texture(id.replace('S02','R05')+'Thaw'+i+tail).bytes
            let current=0
            for(let k=3;k<grow.length;k+=4) {
                assert(thaw[k]<=grow[k] && grow[k]<=full[k])
                current+=grow[k]
            }
            assert(current>previous && current<mass)
            if(i===Math.ceil(.62*stages)) assert(current<.85*mass,'medium snow already covers '+Math.round(100*current/mass)+'%')
            previous=current
        }
    })
}
test('four distinct banks have matching headers, cracks and single outward releases',()=>{
    const {book:[cols,,frames],cell:[cw,ch],phases}=master.release
    const [w,h]=layers.S02.size
    const shapes={S02:[],HeaderS02:[]}
    assert.equal(motifs.length,4)
    for(const {variant,lip} of motifs) {
        const tail=suffix(variant),key='S04'+variant
        for(const [id,previous] of Object.entries(shapes)) {
            const full=texture(id+'Full'+tail).bytes
            for(const other of previous) {
                let delta=0,mass=0
                for(let k=3;k<full.length;k+=4) {
                    delta+=Math.abs(full[k]-other[k])
                    mass+=full[k]
                }
                assert(delta>.2*mass,'silhouettes too similar '+id+variant)
            }
            previous.push(full)
        }
        const {box,path}=flight(variant)
        const [ox,oy]=lip.originPx
        const [left,top,width,height]=layers.S02.box
        assert.deepEqual(box,[left+ox*width/w,top+oy*height/h,cw*width/w,ch*height/h])
        assert(path.at(-1)[1]*lip.side>18 && path.at(-1)[2]<-50)
        const atlas=texture(key+'Motion')
        for(const n of phases) {
            const rest=texture(key+'Rest'+n).bytes
            const crack=texture(key+'Crack'+n).bytes
            const original=texture((n===9?'S02Full':'S02Grow'+n)+tail).bytes
            checkSeam({original,rest,crack,atlas,hold:3,origin:lip.originPx,size:layers.S02.size,cell:master.release.cell})
        }
        let last=0
        for(const name of ['Rest9','Repair1','Repair2','Repair3','Full']) {
            const image=texture(name==='Full'?'S02Full'+tail:key+name)
            let mass=0
            for(let k=3;k<image.bytes.length;k+=4) mass+=image.bytes[k]
            assert(mass>last,'recovery must add snow each step')
            last=mass
        }
        for(let frame=0;frame<frames;frame++) {
            const base=frame%cols*cw+Math.floor(frame/cols)*ch*atlas.width
            let outer=Infinity
            for(let j=0;j<ch;j++) for(let i=0;i<cw;i++) {
                if(!atlas.bytes[4*(base+j*atlas.width+i)+3]) continue
                const x=box[0]+(i+.5)*box[2]/cw-126.5,y=box[1]+(j+.5)*box[3]/ch-126.5
                outer=Math.min(outer,Math.hypot(x,y))
            }
            assert(outer>master.ring.contact+(frame===frames-1?6:0),variant+' entered metal at '+frame+': '+outer)
        }
    }
})
test('the right arc breaks at zero offset, then moves clear of the supporting ring',()=>{
    const full=texture(plate.id+'Intact'),rest=texture(plate.id+'RestFull')
    const motion=texture(plate.id+'Motion')
    const [w,h]=plate.size
    const [x,y,width,height]=plate.box
    const [cx,cy]=master.ring.center
    const [columns,,frames]=plate.book
    let minRadius=Infinity
    for(let j=0;j<h;j++) for(let i=0;i<w;i++) {
        const k=4*(j*w+i)
        const a=rest.bytes[k+3]
        for(let n=0;n<4;n++) {
            const b=motion.bytes[4*((j*motion.width)+n*w+i)+3]
            assert(!(a&&b))
            assert.equal(a+b,full.bytes[k+3])
        }
        const offset=(frames-1)%columns*w+Math.floor((frames-1)/columns)*h*motion.width
        if(motion.bytes[4*(offset+j*motion.width+i)+3]) {
            minRadius=Math.min(minRadius,Math.hypot(x+(i+.5)*width/w-cx,y+(j+.5)*height/h-cy))
        }
    }
    assert(Number.isFinite(minRadius)&&minRadius>master.ring.contact+12)
})
