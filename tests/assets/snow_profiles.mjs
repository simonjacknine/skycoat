import assert from 'node:assert/strict'
import test from 'node:test'
import {readTexture} from '../helpers/winter.mjs'

// Measure the shipped texture at subpixel precision. A high-frequency saw
// edge can have the correct total alpha and still look cut off at Grow8.
const media='Skycoat_Palettes/Media/'
const poses=['S02Full']
for(let n=1;n<9;n++) poses.push('S02Grow'+n,'R05Thaw'+n)
const variants=['','V02','V03','V04']

function contour(id) {
    const {width:w,height:h,bytes}=readTexture(id,media)
    const depth=new Float64Array(w),top=new Float64Array(w).fill(h)
    for(let y=0;y<h;y++) for(let x=0;x<w;x++) {
        const a=bytes[4*(y*w+x)+3]
        depth[x]+=a/255
        if(a>=128) top[x]=Math.min(top[x],y)
    }
    let turns=0,squares=0
    // Exclude the bevels, which must taper to a clear gutter.
    const edge=Math.ceil(w*.04)
    for(let x=edge;x<w-edge;x++) {
        if((top[x]-top[x-1])*(top[x+1]-top[x])<0) turns++
        squares+=(depth[x-1]-2*depth[x]+depth[x+1])**2
    }
    return {turns,roughness:Math.sqrt(squares/(w-2*edge)),depth}
}

test('straight banks have broad folds throughout growth, full cover and thaw',()=>{
    for(const [prefix,suffixes,limit] of [
        ['ActionBar/Grid',variants,.10],['ActionBar/Main',variants,.06],
        ['ActionBar/XP',variants,.10],['Tracker/Rail',[''],.12],
        ['ActionBarVertical/Bar4Head',[''],.22],['ActionBarVertical/Bar5Head',[''],.22]
    ]) for(const suffix of suffixes) for(const pose of poses) {
        const id=prefix+pose+suffix
        const {turns,roughness,depth}=contour(id)
        assert(roughness<limit && turns<=3,id+' has a serrated crest: '+[roughness,turns])
        if(pose==='S02Full') {
            const middle=depth.slice(depth.length*.08,depth.length*.92)
            assert(Math.max(...middle)>1.4*Math.min(...middle),id+' lost its relief')
        }
    }
})

test('curved banks keep the early and late growth fronts free of grain',()=>{
    for(const path of ['Target/PortraitOnC60/','Minimap/StandardRing/'])
        for(const suffix of variants) for(const pose of poses) {
            const id=path+pose+suffix
            // Separate shoulders, wind gaps and curls create real turns.
            const {turns}=contour(id)
            assert(turns<40,id+' has '+turns+' adjacent height reversals')
        }
})
