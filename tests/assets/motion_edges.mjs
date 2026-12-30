import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {featherMotion} from '../../dev/motion_edges.mjs'
import {readMotionBLP} from '../../dev/motion_blp.mjs'
import {readTGA} from '../../dev/pipeline/tga.mjs'

test('Moving art fades locally on every cell without tinting it or dimming the core',()=>{
    for(const size of [8,16,64]){
        const width=2*size,height=3*size
        const bytes=Buffer.alloc(4*width*height,255)
        featherMotion({width,height,bytes},2,3,'air')
        for(let top=0;top<height;top+=size) for(let left=0;left<width;left+=size){
            const alpha=(x,y)=>bytes[4*((top+y)*width+left+x)+3]
            const mid=size/2
            assert.equal(alpha(0,mid),0)
            assert.ok(alpha(1,mid)>0 && alpha(1,mid)<alpha(2,mid))
            assert.equal(alpha(mid,mid),255)
            for(let i=0;i<mid;i++){
                const a=alpha(i,mid)
                assert.ok(a<=alpha(i+1,mid))
                assert.equal(a,alpha(size-1-i,mid))
                assert.equal(a,alpha(mid,i))
                assert.equal(a,alpha(mid,size-1-i))
            }
        }
        assert.ok(bytes.every((v,i)=>i%4===3 || v===255))
    }
    assert.throws(()=>featherMotion({width:8,height:16},2,1),/grid/)
})

test('Water keeps its upper attachment and softens only towards free edges',()=>{
    for(const mode of ['fall','bead']){
        const bytes=Buffer.alloc(4*32*32,255)
        featherMotion({width:32,height:32,bytes},1,1,mode)
        const alpha=(x,y)=>bytes[4*(y*32+x)+3]
        assert.equal(alpha(16,0),0)
        assert.equal(alpha(16,1),255)
        assert.equal(alpha(16,31),0)
        assert.ok(alpha(16,30)>0 && alpha(16,30)<64)
        assert.equal(alpha(1,16),alpha(16,30))
    }
})

// A clear filter gutter alone still allows a bright, straight line one
// pixel further in. Check the actual shipped pixels after BC3 encoding.
test('Wind, rain, squalls and lightning taper before the filter gutter in every take',()=>{
    const packs=[
        ['Skycoat_Palettes','Blizzard/RainData.lua'],
        ['Skycoat_BetterBlizzFrames','Palettes/BBFRainData.lua'],
    ]
    const checked=new Set()
    for(const [addon,data] of packs) for(const line of readFileSync(addon+'/'+data,'utf8').split('\n')){
        const root=addon+'/Media/'
        const match=line.match(/id="(\w+)",class="(wind|rain|storm|lightning)".+columns=(\d+),rows=(\d+)/)
        if(!match) continue
        const [,name,kind,cols,rows]=match
        const levels=kind==='rain'?['Light','Medium','']:['']
        for(const level of levels) for(let take=1;take<=(kind==='lightning'?1:3);take++){
            const id='Rain/'+name+level
            const file=take===1?id+'.tga':'Motion/'+id+'V'+take+'.blp'
            const book=take===1?null:readMotionBLP(root+file)
            const d=book?book.d:readTGA(root+file)
            const width=book?book.width:d.readUInt16LE(12)
            const height=book?book.height:d.readUInt16LE(14)
            const w=width/cols,h=height/rows
            assert.ok(Number.isInteger(w)&&w>=8&&Number.isInteger(h)&&h>=8,file)
            const limit=kind==='wind'?16:Math.min(w,h)===8?64:32
            let outer=0,inner=0
            for(let y=0;y<height;y++)for(let x=0;x<width;x++){
                const depth=Math.min(x%w,w-1-x%w,y%h,h-1-y%h)
                const alpha=d[21+4*(y*width+x)]
                if(depth===0) outer=Math.max(outer,alpha)
                if(depth===1) inner=Math.max(inner,alpha)
            }
            assert.equal(outer,0,file+' lost its gutter')
            assert.ok(inner<=limit,file+' hard edge at alpha '+inner)
            checked.add(kind)
        }
    }
    assert.deepEqual(checked,new Set(['wind','rain','storm','lightning']))
})
