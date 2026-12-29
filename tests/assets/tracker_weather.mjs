import {test} from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,readdirSync} from 'node:fs'
import {readTexture} from '../helpers/winter.mjs'

const dir='docs/art/QuestTracker-PrimaryHeader-C60/'
const media='Skycoat_Palettes/Media/Tracker/'
const master=JSON.parse(readFileSync(dir+'Weather/master.json'))
const [left,right,top,bottom]=master.rails

test('open and collapsed primary header retain the measured control clearances',()=>{
    for(const mode of ['native','one-line']) {
        const {regions}=JSON.parse(readFileSync(dir+'studio-export-'+mode+'.json'))
        const rect=id=>regions.find(r=>r.id===id).pixelRange
        const [background,title,toggle]=mode==='native'
            ? ['Background','Text','MinimizeButton.Texture1'].map(id=>'ObjectiveTrackerFrame.Header.'+id)
            : [master.anchor,'primaryTitle','primaryToggle']
        const bg=rect(background)
        const scale=bg.width/master.ui[0]
        assert(Math.abs(scale-1.8)<.01)
        for(const id of [title,toggle]) {
            const box=rect(id)
            assert((box.top-bg.top)/scale>master.clearBand[0])
            assert((box.bottom-bg.top)/scale<master.clearBand[1])
        }
    }
})

test('shipped tracker layers stay on the rails throughout growth, thaw and every native animation cell',()=>{
    const names=new Set()
    for(const spec of master.layers) {
        const [x,y,w,h]=spec.box
        assert.equal(x,left)
        assert.equal(x+w,right)
        const contacts=spec.bottom?[bottom]:spec.class==='ice'?[top,bottom]:[top]
        function check(id) {
            names.add(id+'.tga')
            const {width,height,bytes}=readTexture(id,media)
            const [cw,ch]=spec.cell||spec.size
            assert.deepEqual([width,height],spec.cell?[2*cw,16*ch]:spec.size)
            let mass=0,attached=false
            for(let j=0;j<height;j++) for(let i=0;i<width;i++) {
                const a=bytes[4*(j*width+i)+3]
                if(!a) continue
                assert(i%cw>0 && i%cw<cw-1 && j%ch>0 && j%ch<ch-1,id+' cell bleed')
                const d=y+(j%ch+.5)*h/ch
                for(const rail of contacts) {
                    const py=rail+d
                    assert(py<master.clearBand[0] || py>master.clearBand[1] && py<master.stop,id+' content overlap')
                }
                if(Math.abs(d)<.55) attached=true
                mass+=a
            }
            assert(mass>0 && (spec.cell || attached),id+' has no contact')
            return mass
        }
        const key='Rail'+spec.id
        if(spec.cell) check(key)
        else {
            const full=check(key+'Full')
            for(const phase of ['Grow','Thaw']) {
                let prior=0
                const base=phase==='Thaw' && spec.thaw?'Rail'+spec.thaw:key
                for(let i=1;i<spec.stages;i++) {
                    const n=check(base+phase+i)
                    assert(n>prior && n<full,key+' phase order')
                    prior=n
                }
            }
        }
    }
    assert.deepEqual(names,new Set(readdirSync(media)))
})

test('distinct water films touch both tracker rails without covering the title',()=>{
    const rain=JSON.parse(readFileSync('docs/art/Rain/master.json'))
    assert.notDeepEqual(readTexture('LedgeR034','Skycoat_Palettes/Media/Rain/').bytes,
        readTexture('LowerLedgeR034','Skycoat_Palettes/Media/Rain/').bytes)
    for(const name of ['Ledge','LowerLedge']) checkFilm(name,rain[name][0])
})
function checkFilm(name,film){
    const [x,y,w,h]=film.box
    assert.deepEqual([x,w],[0,right-left])
    let previous=0
    for(let i=1;i<=4;i++) {
        const {width,height,bytes}=readTexture(name+'R03'+i,'Skycoat_Palettes/Media/Rain/')
        assert.deepEqual([width,height],film.cell)
        let mass=0,attached=false
        for(let j=0;j<height;j++) for(let k=0;k<width;k++) {
            const alpha=bytes[4*(j*width+k)+3]
            if(!alpha) continue
            const d=y+(j+.5)*h/height
            assert(top+d<master.clearBand[0] && bottom+d>master.clearBand[1] && bottom+d<master.stop)
            if(Math.abs(d)<.55) attached=true
            mass+=alpha
        }
        assert(attached && mass>previous)
        previous=mass
    }
}
