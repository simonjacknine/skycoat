import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,readdirSync} from 'node:fs'
import {createHash} from 'node:crypto'
import {readMotionBLP} from '../../dev/motion_blp.mjs'
import {release} from '../../dev/motion_art.mjs'

const packs=[
    ['Skycoat_Palettes','Blizzard/RainData.lua'],
    ['Skycoat_BetterBlizzFrames','Palettes/BBFRainData.lua'],
]
const pulses=new Map()
const outlets=new Map()
for(const [addon,data] of packs) for(const line of readFileSync(addon+'/'+data,'utf8').split('\n')){
    const outlet=line.match(/id="(\w+)".+class="runoff".+columns=(\d+),rows=(\d+)/)
    if(outlet) outlets.set('Rain/'+outlet[1],outlet.slice(2).map(Number))
    const match=line.match(/id="(\w+)".+pulse=true,columns=(\d+),rows=(\d+),frames=(\d+)/)
    if(match) pulses.set('Rain/'+match[1],match.slice(2).map(Number))
}

function* sheets(){
    for(const [addon] of packs){
        const media=addon+'/Media/',root=media+'Motion/'
        for(const file of readdirSync(root,{recursive:true}).sort()){
            if(file.endsWith('.blp')) yield {media,root,file}
        }
    }
}

test('Motion BC3 sheets match V01, have distinct visible pixels and preserve runoff pauses',()=>{
    const seen=new Map()
    let tested=0
    for(const {media,root,file} of sheets()){
        const base=file.replaceAll('\\','/').replace(/V\d+\.blp$/,'')
        const {width,height,d}=readMotionBLP(root+file)
        if(!seen.has(base)){
            const original=readFileSync(media+base+'.tga')
            seen.set(base,{w:original.readUInt16LE(12),h:original.readUInt16LE(14),hashes:new Set()})
        }
        const {w,h,hashes}=seen.get(base)
        assert.deepEqual([width,height],[w,h],file)
        const alpha=Buffer.alloc(w*h)
        for(let i=0;i<alpha.length;i++)alpha[i]=d[21+4*i]
        assert.ok(alpha.some(a=>a>0),file+' empty')
        const digest=createHash('sha256').update(alpha).digest('hex')
        assert.ok(!hashes.has(digest),file+' duplicates previous alpha')
        hashes.add(digest)
        if(outlets.has(base)){
            const [cols,rows]=outlets.get(base)
            const cw=w/cols,ch=h/rows
            for(let y=0;y<h;y++)for(let x=0;x<w;x++){
                if(x%cw===0 || x%cw===cw-1 || y%ch===0 || y%ch===ch-1)
                    assert.equal(alpha[y*w+x],0,file+' lost its gutter')
            }
        }
        if(pulses.has(base)){
            const [cols,rows,frames]=pulses.get(base)
            for(const cell of [0,frames-1]){
                const x=cell%cols*w/cols,y=Math.floor(cell/cols)*h/rows
                for(let j=0;j<h/rows;j++){
                    const start=(y+j)*w+x
                    assert.ok(!alpha.subarray(start,start+w/cols).some(a=>a),file+' visible at pause '+cell)
                }
            }
            tested++
        }
    }
    assert.ok(pulses.size>0)
    assert.equal(tested,5*pulses.size)
})

test('Snow powder and parent clumps keep authored release offsets and trajectories',()=>{
    const layers=JSON.parse(readFileSync('docs/art/PlayerFrame-Winter/particles.json')).layers
    let pairs=0
    for(const layer of Object.values(layers)){
        if(layer.class!=='snowslide'||layer.emitters.length<2)continue
        for(let take=2;take<=6;take++){
            const copy=release(layer,take,layer.loop[3])
            const shift=copy.emitters[0].at-(layer.emitters[0].at||0)
            for(const [i,e] of layer.emitters.entries()){
                const changed=copy.emitters[i]
                assert.ok(Math.abs(changed.at-(e.at||0)-shift)<1e-8)
                assert.deepEqual({...changed,radius:e.radius,at:e.at},{...e,at:e.at})
            }
            pairs++
        }
    }
    assert.ok(pairs>0)
})
