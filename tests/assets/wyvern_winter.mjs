import test from 'node:test'
import assert from 'node:assert/strict'
import {readdirSync} from 'node:fs'
import {master,read,wyvern} from '../../dev/action_studio.mjs'
import {readTexture} from '../helpers/winter.mjs'

const flurries=read('docs/art/WinterHarmony/master.json').surfaces
const breeze=read('docs/art/IceWind/master.json').tracks
const storm=read('docs/art/StormGusts/master.json').tracks
const media='Skycoat_Palettes/Media/'

for(const side of ['Left','Right']) {
    const id='Wyvern'+side,cap=wyvern.endCaps[side.toLowerCase()]
    const surface=master.surfaces[id],slide=master.movies[id+'S04Slide']
    test(id+' · every painted frame misses the face and controls, all four banks sit on the five ledges',()=>{
        const guards=Object.values(cap.protectedUI)
        const paths=[...Object.values(cap.contactGuidesUI),surface.nape]
        const files=[]
        for(const folder of ['ActionBar','Harmony','IceWind','Gusts']) {
            const dir=media+folder+'/'
            for(const file of readdirSync(dir).filter(f=>f.startsWith(id)&&f.endsWith('.tga'))) {
                files.push(file)
                const motion=file.includes('Slide')?slide:({
                    Harmony:flurries[id],IceWind:breeze[id],Gusts:{...breeze[id],...storm[id]}
                })[folder]
                const [l,t,w,h]=(motion||surface).box
                const [cw,ch]=motion?motion.cell:surface.size
                const {bytes,width,height}=readTexture(file.slice(0,-4),dir)
                const touched=new Set()
                for(let j=0;j<height;j++) for(let i=0;i<width;i++) {
                    if(!bytes[4*(j*width+i)+3]) continue
                    const x=l+((i%cw)+.5)*w/cw,y=t+((j%ch)+.5)*h/ch
                    for(const [a,b,c,d] of guards) {
                        assert(x<a-1||x>c+1||y<b-1||y>d+1,file+' on a protected area')
                    }
                    if(motion) continue
                    const line=paths.find(p=>x>=p[0][0]&&x<=p.at(-1)[0])
                    assert(line,file+' bridges a wing opening')
                    const n=line.findIndex(([u])=>u>=x)
                    const [a,b]=line[n-1]||line[0],[c,d]=line[n]
                    const edge=n===0?b:b+(x-a)*(d-b)/(c-a)
                    assert(y<=edge+4,file+' hangs too far inside the wing')
                    if(Math.abs(y-edge)<1) touched.add(line)
                }
                if(file.includes('S02Full')) assert.equal(touched.size,paths.length,file)
            }
        }
        // 7 frost, 4 x 17 snow/melt, 3 slides, snowfall, one breeze, 3 gusts.
        assert.equal(files.length,83)
    })

    test(id+' · wing and neck releases persist in the denser FlipBooks',()=>{
        const {book:[cols,rows,n],cell:[cw,ch],box:[x,y,w,h]}=slide
        assert.equal(slide.seconds,master.movies[side+'S04Slide'].seconds)
        let previous
        for(const suffix of ['Light','Medium','']) {
            const {bytes,width,height}=readTexture(id+'S04Slide'+suffix,media+'ActionBar/')
            assert.deepEqual([width,height],[cw*cols,ch*rows])
            const origins=new Set(),frames=new Set()
            let furthest=0,added=0
            for(let j=0;j<height;j++) for(let i=0;i<width;i++) {
                const k=4*(j*width+i)+3,a=bytes[k]
                const old=previous?.[k]||0
                assert(a>=old,'old clump lost at higher density')
                if(!a) continue
                added+=a-old
                const u=i%cw,v=j%ch
                assert(u>0&&v>0&&u<cw-1&&v<ch-1)
                frames.add(Math.floor(i/cw)+cols*Math.floor(j/ch))
                const px=x+(u+.5)*w/cw,py=y+(v+.5)*h/ch
                for(const e of slide.emitters) {
                    if(Math.hypot(px-e.path[0],py-e.path[1])<4) origins.add(e)
                }
                furthest=Math.max(furthest,py)
            }
            assert(added>0 && furthest>65)
            assert.equal(origins.size,2)
            assert.equal(frames.size,n)
            previous=bytes
        }
    })
}
