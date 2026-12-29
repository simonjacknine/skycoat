import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {readTexture} from '../helpers/winter.mjs'

const master=JSON.parse(readFileSync('docs/art/PlayerFrame-Winter/master.json'))
const media='Skycoat_Palettes/Media/'
const player=name=>readTexture(name,media+'PlayerFrame/Winter/')

// Sample the shipped BGRA pixels in the frame's UI coordinates, including
// transparent padding at the top of the separate falling needle.
function coverage(image,[left,top,width,height]) {
    return (x,y)=>{
        const i=Math.floor((x-left)*image.width/width),j=Math.floor((y-top)*image.height/height)
        if(i<0 || j<0 || i>=image.width || j>=image.height) return 0
        return image.bytes[4*(i+j*image.width)+3]
    }
}

test('player ice follows the lower portrait onto the rail and touches all three sockets',()=>{
    const {I03,I03Tip}=master.layers
    const ice=coverage(player('I03Full'),I03.box)
    for(let x=39;x<=75;x+=.5) {
        const y=Math.max(58.4,35+Math.sqrt(Math.max(0,32.2**2-(x-36)**2)))
        assert(Math.max(ice(x,y-.5),ice(x,y),ice(x,y+.5))>45,'open joint at '+x)
        assert(ice(x,y-2.6)===0,'squared upper shoulder at '+x)
    }
    for(const [x,y] of I03Tip.sockets) {
        const [dx,dy,w,h]=I03Tip.box
        const tip=coverage(player('I03TipFull'),[x+dx,y+dy,w,h])
        let overlap=0
        for(let i=x-3;i<x+3;i+=.5) for(let j=y;j<y+5;j+=.5)
            if(ice(i,j)>60 && tip(i,j)>60) overlap++
        assert(overlap>=10,'floating needle at '+x)
    }
    for(let x=122;x<145;x++) assert.equal(ice(x,58.4),0,'mid-rail should expose metal')
})

test('dry frost leaves gaps and builds visible clusters on horizontal and vertical bars',()=>{
    for(const id of ['Grid','GridV02','Main','XP','Bar4Head','Bar4Left','Bar4Right','Bar5Head','Bar5Left','Bar5Right']) {
        const folder=id.startsWith('Bar')?'ActionBarVertical/':'ActionBar/'
        const {bytes,width:w,height:h}=readTexture(id==='GridV02'?'GridI01FullV02':id+'I01Full',media+folder)
        const depths=[]
        for(let i=0;i<Math.max(w,h);i++) {
            let depth=0
            for(let j=0;j<Math.min(w,h);j++) {
                if(bytes[4*(w<h?j+w*i:i+w*j)+3]>=72) depth++
            }
            depths.push(depth)
        }
        const strong=id.startsWith('Grid')||id.endsWith('Head')?7:4
        assert(depths.filter(d=>d>=strong).length>depths.length*.04,id+' lacks ridges')
        assert(depths.filter(d=>!d).length>depths.length*.12,id+' lacks exposed bevel')
    }
})
