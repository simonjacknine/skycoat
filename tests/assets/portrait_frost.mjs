import {test} from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,readdirSync} from 'node:fs'
import {readTexture} from '../helpers/winter.mjs'

const dir='docs/art/PortraitFrost/', media='Skycoat_Palettes/Media/PortraitFrost/'
for(const name of ['Player','Target']) {
    const spec=JSON.parse(readFileSync(dir+name+'/master.json'))
    const [left,top,w,h]=spec.box
    const [cx,cy,radius]=spec.aperture
    const [lx,ly,lr]=spec.level
    const [hx,hy,rx,ry]=spec.clearEllipse
    test(name+' frost stays on the glass through all twelve growth and thaw stages',()=>{
        const measure=JSON.parse(readFileSync(dir+name+'/'+spec.measurement))
        if(name==='Player') {
            assert.equal(spec.profile,measure.profile)
            assert.deepEqual(spec.originPx,measure.topLeftPx)
            assert.deepEqual([left+w/2,top+h/2],measure.protected.portrait.slice(0,2))
        } else {
            const rect=id=>measure.regions.find(r=>r.id===id).previewPx
            const base=rect(spec.anchor)
            const mask=rect('TargetFrame.TargetFrameContainer.Portrait.mask1')
            const scale=(base.right-base.left)/spec.profileBoxUI[0]
            assert(Math.abs((mask.left+mask.right-2*base.left)/(2*scale)-(left+w/2))<.001)
            assert(Math.abs((mask.top+mask.bottom-2*base.top)/(2*scale)-(top+h/2))<.001)
        }
        const paths=new Set()
        const masks=new Set()
        for(const [pattern] of spec.patches) for(const phase of ['Grow','Thaw']) {
            let previous,prior=0
            for(let step=1;step<=spec.stages;step++) {
                const id=pattern+(step===spec.stages?'Full':phase+step)
                const {bytes,width,height}=readTexture(id,media)
                paths.add(id+'.tga')
                assert.deepEqual([width,height],spec.size)
                let mass=0,rim=0,visible=0,area=0
                const arcs=new Set()
                for(let j=0;j<height;j++) for(let i=0;i<width;i++) {
                    const x=left+w*(i+.5)/width,y=top+h*(j+.5)/height
                    const d=Math.hypot(x-cx,y-cy)
                    const badge=Math.hypot(x-lx,y-ly)<=lr
                    const clear=Math.hypot((x-cx-hx)/rx,(y-cy-hy)/ry)<=1
                    const k=4*(i+j*width)+3,a=bytes[k]
                    if(d<radius && !badge) area++
                    if(previous) assert(a>=previous[k],id+' shimmer')
                    if(!a) continue
                    assert(d<radius && !badge && !clear && a<=128,id+' exceeded glass mask')
                    assert(i>0 && j>0 && i<width-1 && j<height-1)
                    if(d>radius-2) {
                        rim++
                        arcs.add(Math.floor(Math.atan2(y-cy,x-cx)*18/Math.PI))
                    }
                    mass+=a
                    visible++
                }
                assert(rim>0 && mass>prior && visible<.85*area,id)
                if(step===spec.stages) {
                    const coverage=mass/(255*area)
                    assert(coverage>.05 && coverage<.10,id+' mean opacity '+coverage)
                    assert(arcs.size<=30 && visible<.55*area,id+' uniform ring')
                    masks.add(bytes.filter((a,i)=>i%4===3).toString('base64'))
                }
                previous=bytes
                prior=mass
            }
        }
        assert.equal(masks.size,3)
        assert.deepEqual(paths,new Set(readdirSync(media).filter(p=>p.startsWith(name))))
    })
}
