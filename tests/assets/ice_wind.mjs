import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,readdirSync} from 'node:fs'
import {readTexture} from '../helpers/winter.mjs'
import {allowed,zones as masks} from '../../dev/wind_paths.mjs'

const read=path=>JSON.parse(readFileSync('docs/art/'+path+'/master.json'))
const media='Skycoat_Palettes/Media/'
const wind=read('IceWind')
const maps=read('Minimap-Standardring/Controls')
test('minimap control art keeps the symbols and count clear through growth and thaw',()=>{
    const [left,top,w,h]=maps.box
    for(const [name,button] of Object.entries(maps.buttons)) {
        for(const id of ['I01','I03','S02']) {
            let last=0
            for(const phase of ['Grow1','Grow2','Grow3','Full','Thaw3','Thaw2','Thaw1']) {
                const img=readTexture(name+id+phase,media+'Minimap/Controls/')
                let mass=0
                for(let j=0;j<img.height;j++) for(let i=0;i<img.width;i++) {
                    const a=img.bytes[4*(j*img.width+i)+3]
                    if(!a) continue
                    const x=left+(i+.5)*w/img.width,y=top+(j+.5)*h/img.height
                    assert(x<=2.65||x>=20.35||y<=2.65||y>=button.height-2.65)
                    if(name==='Calendar') assert(y<=24||x<=1.8||x>=19.2)
                    mass+=a
                }
                assert(mass>0 && (phase.startsWith('Thaw')?mass<last:mass>last),name+id+phase)
                last=mass
            }
        }
    }
})
test('cold wind can cross the unit artwork without opening the fog and sand masks',()=>{
    for(const [id,path] of [['Player','PlayerFrame-Winter'],['Target','TargetFrame-PortraitOn-C60/Winter']]){
        assert.deepEqual(masks[id],read(path).protected)
        const {portrait:[x,y],name:[l,t,r,b]}=masks[id]
        assert.ok(allowed(id,x,y) && allowed(id,(l+r)/2,(t+b)/2),id+' clips cold wind')
    }
})

test('one-shot books fade in and out, keep cell gutters and miss protected artwork',()=>{
    const zones={
        Ring:read('Minimap-Standardring/Winter').protected,
    }
    const folder=media+'IceWind/'
    const [cols,rows,n]=wind.book
    assert.deepEqual(readdirSync(folder).filter(f=>f.endsWith('.tga')).sort(),Object.keys(wind.tracks).map(id=>id+'.tga').sort())
    for(const [id,spec] of Object.entries(wind.tracks)) {
        const {width,height,bytes}=readTexture(id,folder)
        const [cw,ch]=spec.cell,[left,top,w,h]=spec.box
        assert.equal(width,cw*cols)
        assert.equal(height,ch*rows)
        const masses=Array(n).fill(0)
        for(let j=0;j<height;j++) for(let i=0;i<width;i++) {
            const a=bytes[4*(j*width+i)+3]
            if(!a) continue
            const u=i%cw,v=j%ch
            assert(u&&v&&u<cw-1&&v<ch-1,id)
            const x=left+(u+.5)*w/cw,y=top+(v+.5)*h/ch
            for(const [l,t,r,b] of Object.values(zones[id]||{})) {
                assert(b===undefined?Math.hypot(x-l,y-t)>r:x<l||y<t||x>r||y>b,id)
            }
            masses[Math.floor(i/cw)+cols*Math.floor(j/ch)]+=a
        }
        assert.equal(masses[0]+masses.at(-1),0,id)
        assert(masses.filter(m=>m>0).length>=24,id)
    }
})
