import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,readdirSync} from 'node:fs'
import {createHash} from 'node:crypto'
import {readTexture} from '../helpers/winter.mjs'

const read=path=>JSON.parse(readFileSync('docs/art/'+path+'/master.json'))
const base=read('IceWind').tracks
const {tracks,variants,book:[cols,rows,n]}=read('StormGusts')
const folder='Skycoat_Palettes/Media/Gusts/'
const zones={Player:read('PlayerFrame-Winter').protected,
    Target:read('TargetFrame-PortraitOn-C60/Winter').protected,
    Ring:read('Minimap-Standardring/Winter').protected}

test('storm variants follow every measured breeze path and the lower chat lip',()=>{
    assert.deepEqual(Object.keys(tracks).sort(),[...Object.keys(base),'Sill'].sort())
    const files=[]
    for(const id of Object.keys(tracks)) for(const [suffix,variant] of Object.entries(variants)) {
        const {fronts}=variant
        assert(fronts.length>=3&&fronts.every(([a,b],i)=>i===0||a<fronts[i-1][1]&&a<b))
        files.push(id+'W02'+suffix+'.tga')
    }
    assert.deepEqual(readdirSync(folder).filter(f=>f.endsWith('.tga')).sort(),files.sort())
})

test('snow gusts have clear seams, narrow footprints, soft guards and distinct moving fronts',()=>{
    for(const [id,overrides] of Object.entries(tracks)) {
        const {cell:[cw,ch],box:[left,top,w,h]}={...base[id],...overrides}
        const guards=Object.values(zones[id]||{})
        const signatures=new Set()
        // The fronts differ in height. Only some dip into the portrait.
        let crossesUnit=false
        for(const [suffix,{direction}] of Object.entries(variants)) {
            const name=id+'W02'+suffix
            const {bytes,width,height}=readTexture(name,folder)
            assert.equal(width,cw*cols)
            assert.equal(height,ch*rows)
            assert(width<=2048&&height<=2048)
            signatures.add(createHash('sha256').update(bytes).digest('hex'))
            const mass=Array(n).fill(0),area=Array(n).fill(0),position=Array(n).fill(0)
            for(let j=0;j<height;j++) for(let i=0;i<width;i++) {
                const a=bytes[4*(j*width+i)+3]
                if(!a) continue
                const u=i%cw,v=j%ch,f=Math.floor(i/cw)+cols*Math.floor(j/ch)
                assert(u>0&&v>0&&u<cw-1&&v<ch-1,name+' tile bleed')
                const x=left+(u+.5)*w/cw,y=top+(v+.5)*h/ch
                for(const [l,t,r,b] of guards) {
                    const d=b===undefined?Math.hypot(x-l,y-t)-r-2:
                        Math.hypot(Math.max(0,l-x-1,x-r-1),Math.max(0,t-y-1,y-b-1))
                    if(id==='Player'||id==='Target'){
                        if(d<=0) crossesUnit=true
                        continue
                    }
                    assert(d>0,name+' protected art')
                    if(d<1) assert(a<18,name+' sharp cutoff at a protected edge')
                }
                if(a>12) area[f]++
                mass[f]+=a
                position[f]+=a*(w>h?u/cw:v/ch)
            }
            assert.equal(mass[0]+mass[n-1],0,name)
            assert(mass.filter(a=>a>0).length>=26,name+' static sheet')
            assert(Math.max(...area)<cw*ch*.35,name+' filled the canvas')
            const center=f=>position[f]/mass[f]
            assert(direction*(center(23)-center(8))>.08,name+' wrong travel')
        }
        if(id==='Player'||id==='Target') assert.ok(crossesUnit,id+' gusts cut out over frame')
        assert.equal(signatures.size,3,id)
    }
})
