import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,readdirSync} from 'node:fs'
import {checkSeam,readTexture} from '../helpers/winter.mjs'

const dir='docs/art/TargetFrame-PortraitOn-C60/Winter/'
const media='Skycoat_Palettes/Media/Target/PortraitOnC60/'
const player='Skycoat_Palettes/Media/PlayerFrame/Winter/'
const json=name=>JSON.parse(readFileSync(dir+name))
const master=json('master.json')
const {layers,plate,protected:zones,release}=master
const motifs=[master,...(master.alternatives||[]).map(json)]
const suffix=id=>id==='V01'?'':id
const snowPath=id=>json((suffix(id)?id+'/':'')+'S04-path-ui.json')
const texture=name=>readTexture(name,media)
const panels=[zones.name,zones.health,zones.resource]
const circles=[zones.level,zones.portrait]

function checkCells(image,box,size,grid=[1,1,1],checkPoint) {
    const [cols,rows,frames]=grid,[cw,ch]=size,[left,top,w,h]=box
    assert.deepEqual([image.width,image.height],[cols*cw,rows*ch])
    const bounds=[]
    for(let n=0;n<frames;n++) {
        const base=(n%cols)*cw+Math.floor(n/cols)*ch*image.width
        let minX=Infinity,maxX=-Infinity,minY=Infinity,maxY=-Infinity
        for(let j=0;j<ch;j++) for(let i=0;i<cw;i++) {
            if(!image.bytes[4*(base+j*image.width+i)+3]) continue
            assert(i && j && i<cw-1 && j<ch-1,'pixel on cell boundary')
            const x=left+(i+.5)*w/cw,y=top+(j+.5)*h/ch
            if(checkPoint) checkPoint(x,y)
            for(const [cx,cy,r] of circles) assert(Math.hypot(x-cx,y-cy)>r,'portrait or level')
            for(const [l,t,right,b] of panels) assert(x<l || x>right || y<t || y>b,'name or bars')
            minX=Math.min(minX,x)
            maxX=Math.max(maxX,x)
            minY=Math.min(minY,y)
            maxY=Math.max(maxY,y)
        }
        assert(minX<=maxX,'empty cell '+n)
        bounds.push({minX,maxX,minY,maxY})
    }
    return bounds
}

test('Target C60 art and every FlipBook cell clear the portrait, level, name and bars',()=>{
    const ice=texture(plate.id+'Intact')
    const [l,t,w,h]=plate.box
    const [cx,cy]=master.ring.center
    function clearIce(x,y) {
        const u=Math.floor((x-l)*ice.width/w),v=Math.floor((y-t)*ice.height/h)
        if(u>=0 && u<ice.width && v>=0 && v<ice.height) {
            assert.equal(ice.bytes[4*(u+v*ice.width)+3],0,'snow crosses the ice plate')
        }
    }
    function clearRim(x,y) {
        assert(Math.hypot(x-cx,y-cy)>master.ring.contact,'snow crosses the supporting rim')
    }
    const files=readdirSync(media).filter(f=>f.endsWith('.tga'))
    assert.deepEqual(motifs.map(m=>m.variant),['V01','V02','V03','V04'])
    assert.equal(files.length,93+3*33+13)
    for(const file of files) {
        const name=file.slice(0,-4),id=name.slice(0,3)
        if(id==='S04' && name.endsWith('Motion')) {
            const tag=name.slice(3,6)
            const {lip}=motifs.find(m=>m.variant===tag)
            const bounds=checkCells(texture(name),snowPath(tag).box,release.cell,release.book,
                lip.side===1?clearRim:clearIce)
            assert(lip.side===1 ? bounds.at(-1).minX>194 : bounds.at(-1).maxX<0)
            assert(bounds.at(-1).maxY>bounds[0].maxY+30)
            if(lip.side===-1) {
                for(const cell of bounds) assert(cell.maxX<master.rail.left,'snow fell across the rail')
            }
            continue
        }
        const spec=layers[name] || (id==='I05'?plate:layers[id==='R05'||id==='S04'?'S02':id])
        const motion=name===plate.id+'Motion'
        const bounds=checkCells(texture(name),spec.box,spec.size,motion?plate.book:spec.loop)
        if(motion) assert(bounds.at(-1).maxX<0 && bounds.at(-1).minY>bounds[0].minY+25)
    }
})

test('the shared rainfilm stages clear the portrait, level, name and bars',()=>{
    const {Target}=JSON.parse(readFileSync('docs/art/Rain/master.json'))
    const {box,cell}=Target.find(r=>r.effects.includes('R03')&&!r.flow)
    for(let phase=1;phase<=4;phase++){
        checkCells(readTexture('TargetR03'+phase,'Skycoat_Palettes/Media/Rain/'),box,cell)
    }
})

test('compact fringe leaves the aura row, cast bar and target of target clear in all poses',()=>{
    const names=readdirSync(media).filter(f=>/^I03Compact.*\.tga$/.test(f))
    assert.equal(names.length,13)
    for (const file of names) {
        const [bounds]=checkCells(texture(file.slice(0,-4)),layers.I03.box,layers.I03.size,undefined,(x,y)=>{
            assert(y<72 && (x>=130 || y<58),file+' crosses a protected lower row')
        })
        if (file==='I03CompactFull.tga') assert(bounds.maxY>68,'missing short portrait icicles')
    }
})

test('the reused icicle stays in the free socket below the left rail until the last cell',()=>{
    const tip=json(master.tip.source)
    const {size,box:[dx,dy,w,h]}=tip.layers.I03Tip
    const [x,y]=master.tip.socket
    for(const file of readdirSync(player).filter(f=>/^I03Tip.*\.tga$|^I04Rest\.tga$/.test(f))) {
        checkCells(readTexture(file.slice(0,-4),player),[x+dx,y+dy,w,h],size)
    }
    const {columns,rows,frames,cell}=tip.break
    checkCells(readTexture('I04Fall',player),[x+dx,y+dy,w,h*cell[1]/size[1]],cell,[columns,rows,frames])
})

test('all four banks have distinct silhouettes on both the rail and the portrait',()=>{
    const {size:[w],box:[left,,width]}=layers.S02
    const previous=[]
    for(const {variant} of motifs) {
        const full=texture('S02Full'+suffix(variant)).bytes
        for(const other of previous) {
            const mass=[0,0],delta=[0,0]
            for(let k=3;k<full.length;k+=4) {
                const x=left+(Math.floor(k/4)%w+.5)*width/w
                const side=x<master.rail.right?0:1
                mass[side]+=(full[k]+other[k])/2
                delta[side]+=Math.abs(full[k]-other[k])
            }
            for(let i=0;i<2;i++) assert(delta[i]>.20*mass[i],variant+' too similar on section '+i)
        }
        previous.push(full)
    }
})

for(const {variant,lip} of motifs) test(variant+' has three exact seams on light and dark backgrounds',()=>{
    const {size,box}=layers.S02
    const origin=lip.originPx
    const path=snowPath(variant)
    assert.deepEqual(path.box,[box[0]+origin[0]*box[2]/size[0],box[1]+origin[1]*box[3]/size[1],
        release.cell[0]*box[2]/size[0],release.cell[1]*box[3]/size[1]])
    assert(path.path.at(-1)[1]*lip.side>15 && path.path.at(-1)[2]<-30)
    const key='S04'+variant
    const atlas=texture(key+'Motion')
    for(const n of release.phases) {
        checkSeam({original:texture((n===9?'S02Full':'S02Grow'+n)+suffix(variant)).bytes,rest:texture(key+'Rest'+n).bytes,
            crack:texture(key+'Crack'+n).bytes,atlas,hold:3,origin,size,cell:release.cell})
    }
})

test('the left ice plate starts on its seam and each recovery step adds material',()=>{
    const [w,h]=plate.size
    const full=texture(plate.id+'Intact'),rest=texture(plate.id+'RestFull'),atlas=texture(plate.id+'Motion')
    for(let j=0;j<h;j++) for(let i=0;i<w;i++) {
        const k=4*(i+j*w)+3
        for(let n=0;n<4;n++) {
            const fragment=atlas.bytes[4*(i+j*atlas.width+n*w)+3]
            assert.equal(rest.bytes[k]+fragment,full.bytes[k])
            assert(!fragment || !rest.bytes[k])
        }
    }
    function growing(names) {
        let previous=0
        for(const name of names) {
            const {bytes}=texture(name)
            let mass=0
            for(let k=3;k<bytes.length;k+=4) mass+=bytes[k]
            assert(mass>previous,name)
            previous=mass
        }
    }
    const snow=motifs.map(({variant})=>['S04'+variant,'Rest9','S02Full'+suffix(variant)])
    for(const [key,start,end] of [...snow,[plate.id,'RestFull',plate.id+'Intact']]) {
        growing([key+start,key+'Repair1',key+'Repair2',key+'Repair3',end])
    }
    for(const {variant} of motifs) {
        const tail=suffix(variant),key='S04'+variant
        growing(Array.from({length:9},(_,i)=>key+'Rest'+(i+1)))
        for(const phase of ['S02Grow','R05Thaw']) {
            growing([...Array.from({length:8},(_,i)=>phase+(i+1)+tail),'S02Full'+tail])
        }
    }
    for(const [name,spec] of Object.entries(layers)) {
        if(spec.loop || name==='S02') continue
        for(const phase of [name+'Grow',(spec.thaw||name)+'Thaw']) {
            growing([...Array.from({length:spec.stages-1},(_,i)=>phase+(i+1)),name+'Full'])
        }
    }
})
