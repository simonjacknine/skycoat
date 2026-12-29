// Run from the repository root with node --test tests/assets/particles.mjs
import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,readdirSync} from 'node:fs'
import {raster} from '../../dev/pipeline/atlas.mjs'
import {readTGA} from '../../dev/pipeline/tga.mjs'
import {particles} from '../../dev/particles.mjs'
import {playerFlurries} from '../../dev/player_flurries.mjs'
import {featherMotion} from '../../dev/motion_edges.mjs'
import {readTexture} from '../helpers/winter.mjs'

const read = file=>JSON.parse(readFileSync(file))
const brushes=read('dev/particle_brushes.json')
const master=read('docs/art/PlayerFrame-Winter/master.json')
const player=read('docs/art/PlayerFrame-Winter/particles.json')
const map=read('docs/art/Minimap-Standardring/particles.json')

function intersects(zones,x,y) {
    return Object.values(zones).some(z=>z.length===3
        ? Math.hypot(x-z[0],y-z[1])<z[2]
        : x>=z[0] && y>=z[1] && x<=z[2] && y<=z[3])
}

const winter='Skycoat_Palettes/Media/PlayerFrame/Winter/'
// A bright texel surrounded by transparent neighbours reads like a stuck pixel.
function neighbours({width,bytes},offset) {
    return [-1,1,-width,width,-width-1,-width+1,width-1,width+1]
        .filter(d=>bytes[offset+4*d+3]>20).length
}
test('all shipped S01 sheets keep bright flakes connected to their soft edges',()=>{
    const root='Skycoat_Palettes/Media/'
    const paths=readdirSync(root,{recursive:true}).filter(p=>/S01(?:D[1-4])?\.tga$/.test(p))
    assert(paths.length>=29)
    for(const path of paths) {
        const sheet=readTexture(path.slice(0,-4),root)
        let visible=false
        for(let i=0;i<sheet.bytes.length;i+=4) {
            const alpha=sheet.bytes[i+3]
            if(alpha>=115) assert(neighbours(sheet,i)>0,path+' isolated bright pixel')
            if(alpha>20) visible=true
        }
        assert(visible,path+' empty')
    }
})
for(const [profile,folder,stages] of [
    ['player',winter,master.layers.S03.stages],
    ['target','Skycoat_Palettes/Media/Target/PortraitOnC60/',5],
    ['minimap','Skycoat_Palettes/Media/Minimap/StandardRing/',5],
]) test(profile+' S03 has no detached white pinpricks during buildup, hold or thaw',()=>{
    const poses=['S03Full']
    for(let n=1;n<stages;n++) poses.push('S03Grow'+n,'S03Thaw'+n)
    for(const id of poses) {
        const sheet=readTexture(id,folder)
        let visible=0
        for(let i=0;i<sheet.bytes.length;i+=4) if(sheet.bytes[i+3]>=140) {
            assert(neighbours(sheet,i)>0,id+' isolated grain')
            visible++
        }
        assert(visible>0,id+' empty')
    }
})

test('a player flake drifts sideways at the shared fall speed and fades at the rim',()=>{
    const layer=master.layers.S01,recipe=player.sheets.S01
    const near=recipe.planes.find(p=>p.id==='foreground')
    const draw=playerFlurries(layer,{...recipe,planes:[{...near,paths:[[0,140,-18,2.8]]}]},brushes.flake)
    const [left,top,w,h]=layer.box
    function centre(time) {
        const cell=raster(layer.size)
        draw(cell,time)
        let x=0,y=0,m=0
        for(let i=0;i<cell.width*cell.height;i++) {
            const a=cell.bytes[4*i+3]
            x+=(i%cell.width+.5)*a
            y+=(Math.floor(i/cell.width)+.5)*a
            m+=a
        }
        return m && [left+x*w/(cell.width*m),top+y*h/(cell.height*m)]
    }
    const [x0,y0]=centre(.4),[x1,y1]=centre(.9)
    assert(x1<x0 && Math.abs(y1-y0-12)<.4)
    assert.equal(centre(0),0)
    assert.equal(centre(1.45),0)
})

test('player S01 full snowfall stays continuous with no bright single pixels or UI overlap',()=>{
    const layer=master.layers.S01
    const {size:[w,h],box:[left,top,width,height],loop:[cols,rows,frames,period]}=layer
    const sheet=readTexture('S01',winter)
    assert.deepEqual([sheet.width,sheet.height],[cols*w,rows*h])
    const draw=playerFlurries(layer,player.sheets.S01,brushes.flake)
    const masses=[]
    for(let n=0;n<=frames;n++) {
        const cell=raster(layer.size)
        draw(cell,n*period/frames)
        // Include t=period to compare the wraparound with the actual first cell.
        const x0=n%frames%cols*w,y0=Math.floor(n%frames/cols)*h
        let mass=0,peak=0
        for(let y=0;y<h;y++) for(let x=0;x<w;x++) {
            const p=4*((y+y0)*sheet.width+x+x0),a=sheet.bytes[p+3]
            assert.equal(a,cell.bytes[4*(y*w+x)+3],'stale S01 export')
            if(!a) continue
            assert(x>0 && x<w-1 && y>0 && y<h-1,'frame bleed')
            assert(!intersects(master.protected,left+(x+.5)*width/w,top+(y+.5)*height/h))
            if(a>130) assert(neighbours(sheet,p)>=3,'hard spark')
            mass+=a
            peak=Math.max(peak,a)
        }
        assert(peak>150 && peak<255,'missing foreground or clipped white')
        if(n) assert(Math.abs(mass-masses[n-1])<mass*.15,'snow flashes between cells')
        masses.push(mass)
    }
})

test('player snowfall densities accumulate whole trajectories on the same 64-cell clock',()=>{
    const layer=master.layers.S01, recipe=player.sheets.S01
    const {size:[w,h],loop:[cols,rows,frames,period]}=layer
    const steps=recipe.planes.flatMap(plane=>{
        const starts=recipe.firstDensity[plane.id]
        assert.equal(starts.length,plane.paths.length)
        return starts
    })
    let previous
    for (let d=1;d<=5;d++) {
        assert.equal(steps.filter(s=>s<=d).length,[10,16,22,29,36][d-1])
        const sheet=readTexture(d===5?'S01':'S01D'+d,winter)
        assert.deepEqual([sheet.width,sheet.height],[cols*w,rows*h])
        const draw=playerFlurries(layer,recipe,brushes.flake,d)
        const masses=[]
        for(let n=0;n<frames;n++) {
            const cell=raster(layer.size)
            draw(cell,n*period/frames)
            if(d<5) featherMotion(cell,1,1)
            const x0=n%cols*w,y0=Math.floor(n/cols)*h
            let mass=0
            for(let y=0;y<h;y++) for(let x=0;x<w;x++){
                const p=4*((y+y0)*sheet.width+x+x0)+3,a=sheet.bytes[p]
                assert.equal(a,cell.bytes[4*(y*w+x)+3],'stale density export')
                if(previous && a<previous[p]) assert.fail('an existing flake disappeared at density '+d)
                mass+=a
            }
            masses.push(mass)
        }
        const mean=masses.reduce((a,b)=>a+b)/frames
        for(let i=0;i<frames;i++) {
            assert(masses[i]>.6*mean && masses[i]<1.35*mean,'uneven flurry density')
            assert(Math.abs(masses[i]-masses[(i+1)%frames])<.13*mean,'flash at a cell boundary')
        }
        previous=sheet.bytes
    }
})

for (const layout of [player,map]) {
    for (const [id,layer] of Object.entries(layout.layers)) {
        test(id+' uses the measured edge, leaves the UI clear and drops below the release point',()=>{
            const [columns,rows,frames,period]=layer.loop
            const [cw,ch]=layer.size
            const [left,top,w,h]=layer.box
            const data=readTGA('Skycoat_Palettes/Media/Particles/'+id+'.tga')
            assert.equal(data.readUInt16LE(12),cw*columns)
            assert.equal(data.readUInt16LE(14),ch*rows)
            assert.equal(data.length,18+4*cw*ch*rows*columns)
            assert.equal(data[17],40)
            const zones=layout.protected || master.protected
            const [x0,y0]=layer.emitters[0].path
            let near=false,low=false
            for (let frame=0;frame<frames;frame++) {
                const offset=18+4*(cw*(frame%columns)+cw*columns*ch*Math.floor(frame/columns))
                for (let j=0;j<ch;j++) for (let i=0;i<cw;i++) {
                    if (!data[offset+4*(j*cw*columns+i)+3]) continue
                    assert(i>0 && j>0 && i<cw-1 && j<ch-1,'missing atlas gutter')
                    const x=left+(i+.5)*w/cw,y=top+(j+.5)*h/ch
                    assert(!intersects(zones,x,y),'intrusion into protected region')
                    near ||= Math.hypot(x-x0,y-y0)<5
                    low ||= y>y0+(id==='I04Chips' ? 23 : 55)
                }
            }
            assert(near && low)
            const draw=particles(layer,brushes,period)
            const a=raster(layer.size),b=raster(layer.size)
            draw(a,0)
            draw(b,period)
            assert.deepEqual(a.bytes,b.bytes,'loop boundary')
        })
    }
}

test('I04 adds chips only after the crack and retires them before the clip ends',()=>{
    const draw=particles(player.burst,brushes)
    for (const t of [0,.08,.23,.65]) {
        const cell=raster(master.break.cell)
        draw(cell,t)
        assert.equal(cell.bytes.some(v=>v>0),t===.23)
    }
})

test('custom materials follow slip, release, acceleration and expiry',()=>{
    const layer={box:[0,0,64,64],seed:123,emitters:[{brush:'custom',path:[4,8,12,8,18,8,24,8],
        slide:1,velocity:[0,0],gravity:64,life:2,count:1,radius:[1.6,1.6]}]}
    const draw=particles(layer,{custom:brushes.water})
    const poses=[.5,1,1.5,1.75,2].map(age=>{
        const tile=raster([64,64])
        draw(tile,age)
        let x=0,y=0,m=0
        for(let i=0;i<4096;i++){
            const a=tile.bytes[4*i+3]
            x+=(i%64+.5)*a
            y+=(Math.floor(i/64)+.5)*a
            m+=a
        }
        return m && [x/m,y/m]
    })
    assert(poses[0][0]<poses[1][0] && poses[0][1]===poses[1][1])
    assert.equal(poses[2][1],16)
    assert.equal(poses[3][1],26)
    assert.equal(poses[4],0)
})
