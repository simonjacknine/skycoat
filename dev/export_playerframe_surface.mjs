// Run from the repository root. --fit reconstructs the editable master planes.
import {mkdirSync,readFileSync,writeFileSync} from 'node:fs'
import {readTGA} from './pipeline/tga.mjs'
import {execFileSync} from 'node:child_process'
import {createHash} from 'node:crypto'
import assert from 'node:assert/strict'
import {copy,over,pixels,raster,writeTGA} from './pipeline/atlas.mjs'
import {bakePlate} from './ice_plate.mjs'
import {endBevel,endGlaze,sideShell} from './unit_ice.mjs'

const art='docs/art/PlayerFrame-Surface', media='Skycoat_Palettes/Media/PlayerFrame', out=media+'/Surface'
const master=JSON.parse(readFileSync(art+'/master.json'))
const {contact,glaze,plate,snow,protected:zones}=master
const rail={end:contact.end,top:contact.contacts[0],bottom:contact.contacts.at(-1)}
const fit=process.argv.includes('--fit')
const {abs,min,max,sin,cos,hypot,round,floor}=Math
const clamp=t=>max(0,min(1,t))
const pad=n=>String(n).padStart(2,'0')
const files=new Set()
mkdirSync(out,{recursive:true})

function plane(id,size,build) {
    const file=art+'/'+id+'.png'
    if (fit) {
        const image=build()
        execFileSync('magick',['-size',size.join('x'),'-depth','8','rgba:-','-strip','PNG32:'+file],{input:image.bytes})
        return image
    }
    return raster(size,execFileSync('magick',[file,'-depth','8','rgba:-']))
}
function save(name,image) {
    assert(!files.has(name),name)
    files.add(name)
    writeTGA(out,name,image)
}
function safe(image,spec) {
    const [left,top,w,h]=spec.box
    let visible=0
    pixels(image,(i,j,k)=>{
        if(!image.bytes[k+3]) return
        const x=left+(i+.5)*w/image.width,y=top+(j+.5)*h/image.height
        for(const [a,b,r] of [zones.portrait,zones.level]) assert(hypot(x-a,y-b)>r,'covered portrait or level')
        for(const [a,b,c,d] of [zones.name,zones.health,zones.resource]) assert(x<a||y<b||x>c||y>d,'covered text or bar')
        if(spec===plate) assert(i>0&&i<image.width-1&&j>0&&j<image.height-1,'clipped plate')
        visible+=image.bytes[k+3]
    })
    assert(visible>0,'empty frame')
    return visible
}

// Water supplies the wet tint of thawing I02. The Rain exporter owns R03.
function field(x,y,kind) {
    // Keep a texture-filter footprint clear at the two intersecting bezels.
    for(const [a,b,r] of [zones.portrait,zones.level]) if(hypot(x-a,y-b)<r+.5) return
    for(const [a,b,c,d] of [zones.name,zones.health,zones.resource]) {
        if(x>=a-.45&&y>=b-.4&&x<=c+.45&&y<=d+.4) return
    }
    let best=Infinity,depth,u
    function edge(distance,along,width) {
        const t=along
        const bulge=1+.22*sin(t*.4)+.09*cos(t*1.71)+.15*sin(t*.14)
        const d=distance/(width*bulge)
        if(abs(d)<best) { best=abs(d); depth=d; u=t }
    }
    for (const circle of [contact.rim,contact.level]) {
        const [cx,cy,r]=circle
        const angle=Math.atan2(y-cy,x-cx)
        // Wrap the texture beneath the level/portrait junction, away from
        // the exposed outer arc. The original water mask is independent.
        const portrait=circle===contact.rim
        const wrap=portrait?angle>2.3:angle<-.8
        const turn=kind!=='water' && wrap?(portrait?-2:2)*Math.PI:0
        edge(hypot(x-cx,y-cy)-r,r*(angle+turn),1.56)
    }
    if(x>=62&&x<=195) for(const [i,y0] of contact.contacts.entries()) {
        const start=i===0||i===3 ? 55 : 66
        if(x>start) edge(y-y0,x+i*27,[1.72,1.14,.86,1.65][i]*clamp((x-start)/4))
    }
    if(x>=54&&x<62) for(const y0 of [12,58.4]) edge(y-y0,x,1.48*clamp((x-53)/6))
    if(y>=11&&y<=59) {
        edge(x-195,y+79,1.57)
        edge(x-69,y+105,1.28)
    }
    const bend=kind==='water'?null:endBevel(rail,x,y)
    if(best>1.16 && !(bend?.blend && abs(bend.distance)<2.6)) return
    if(bend?.blend && (best>1.16 || kind==='mask')) {
        depth=bend.distance/1.82
        u=y+79
    }
    const light=clamp(.24+.54*sin(u*.22)+.27*sin(u*.87)+.34*sin(u*.119+depth*2.7))
    const pool=clamp(.51+.26*sin(u*.135)+.19*sin(u*.38)+.12*sin(u*.92))
    return {depth,u,light,pool,bend}
}
function surface(kind) {
    const image=raster(contact.size)
    const [left,top,w,h]=contact.box
    pixels(image,(i,j,k)=>{
        const x=left+(i+.5)*w/image.width,y=top+(j+.5)*h/image.height
        const f=field(x,y,kind)
        if(!f) return
        const {depth:d,u,light,pool}=f
        const rim=clamp(4*(1.08-abs(d)))
        const thin=clamp(.52+.55*pool)
        const glint=clamp(1-3.9*abs(d+.62+.12*cos(u*.78)))
        const bevel=clamp(1-5*abs(d-.65))
        const shaft=clamp((sin(.84*u+1.24*d+1.9*sin(.29*u))-.77)*4.35)
        if(kind==='mask') {
            const threshold=clamp(.08+.45*abs(d)+.58*(1-pool)+.046*sin(u*2.9+d))
            over(image.bytes,k,round(255*threshold),round(255*pool),round(255*glint),1)
        } else if(kind==='water') {
            over(image.bytes,k,12,51,83,.68*rim*thin)
            over(image.bytes,k,57,152,208,.53*rim*clamp(1-abs(d))*thin)
            over(image.bytes,k,165,227,255,.62*bevel*thin)
            over(image.bytes,k,225,249,255,clamp(glint*(.27+.85*light)+shaft*.38)*rim)
        } else {
            const facet=clamp(.52+.23*cos(u*.66+d*3)+.2*sin(1.37*u-d)+.11*sin(u*2.7+4*d))
            over(image.bytes,k,34+74*facet,91+82*facet,146+76*facet,.83*rim*thin)
            over(image.bytes,k,181,230,252,clamp(.35-.32*d+.32*shaft)*rim)
            over(image.bytes,k,217,248,255,clamp(glint*.9+bevel*.75+light*shaft)*rim)
            if(f.bend.blend) endGlaze(image.bytes,k,f.bend,y)
        }
    })
    return image
}
const mask=plane('Contact',contact.size,()=>surface('mask'))
const water=plane('Water',contact.size,()=>surface('water'))
const ice=plane('Ice',contact.size,()=>surface('ice'))
function exportGlaze({id,stages},source) {
    let last=0
    for(let n=1;n<=stages;n++) {
        const image=copy(source)
        const drying=copy(source)
        pixels(source,(_,__,k)=>{
            const weight=mask.bytes[k]/255
            const coverage=n===stages ? 1 : clamp((n/stages-weight)*4+.46)
            const a=image.bytes[k+3]=round(source.bytes[k+3]*coverage)
            drying.bytes[k+3]=round(a*(.43+.56*n/stages))
            for(let c=0;c<3;c++) {
                const sheen=mask.bytes[k+2]/255
                const wet=water.bytes[k+c]
                const v=source.bytes[k+c]
                drying.bytes[k+c]=round(min(255,v+(wet-v)*(.8-.14*n)+sheen*22))
            }
        })
        const weight=safe(image,contact)
        assert(weight>last); last=weight
        save(id+(n===stages?'Full':'Grow'+n),image)
        if(n<stages) { safe(drying,contact); save(id+'Thaw'+n,drying) }
    }
}

exportGlaze(glaze,ice)

// One glass lip. The same crack mask cuts the last intact artwork, never
// a separately aligned replacement. Each texel belongs to exactly one side.
function atY(points,y) {
    for(let i=1;i<points.length;i++){
        const [x0,y0]=points[i-1],[x1,y1]=points[i]
        if(y>=y0&&y<y1) return x0+(x1-x0)*(y-y0)/(y1-y0)
    }
    return 0
}
function makeLip() {
    const result=raster(plate.size)
    const pitch=plate.box[2]/plate.size[0]
    const [start,end]=plate.span
    pixels(result,(i,j,k)=>{
        const x=plate.box[0]+(i+.5)*pitch,y=plate.box[1]+(j+.5)*pitch
        sideShell(result.bytes,k,x-rail.end,(y-start)/(end-start))
    })
    return result
}
const intact=plane('Intact',plate.size,makeLip)
const cut=plane('Cut',plate.size,()=>{
    const result=raster(plate.size)
    pixels(result,(x,y,k)=>{
        if(!intact.bytes[k+3]) return
        const delta=x+.5-atY(plate.seamPx,y+.5)
        const branch=min(abs(delta-(y-25)*.66)+max(0,abs(y-29)-4),abs(delta-(52-y)*.83)+max(0,abs(y-48)-4))
        over(result.bytes,k,delta>0?255:0,round(255*clamp(1.38-min(abs(delta),branch))),round(255*clamp(1.3-abs(delta-1.42))),1)
    })
    return result
})
const pathUI=bakePlate({plate,intact,cut,plane,save,safe,
    seamAt:y=>atY(plate.seamPx,y),centerAt:()=>12})

// R05 can only remove snow. Use the existing per-stage S04 mask so that a
// released part cannot reappear when the remaining coating becomes wet.
function readSnow(stem) {
    const file=readTGA(media+'/PlayerFrame'+stem+'.tga')
    const image=raster(snow.size,file.subarray(18))
    pixels(image,(_,__,k)=>{
        const r=image.bytes[k+2]
        image.bytes[k+2]=image.bytes[k]
        image.bytes[k]=r
    })
    return image
}
function wetMask(variant,index) {
    const source=readSnow('S02'+variant+'Full')
    const result=raster(snow.size)
    const offset=index*2.7
    pixels(source,(x,y,k)=>{
        const u=x+offset
        const value=clamp(.48+.25*sin(.23*u+.42*y)+.18*cos(.35*u-.18*y)+.15*sin(1.48*u+.84*y))
        const rim=1-(source.bytes[k+source.width*4+3]||0)/255
        over(result.bytes,k,round(255*value),round(255*rim),round(255*clamp(.39+sin(1.65*x+.19*y))),source.bytes[k+3]/255)
    })
    return result
}
// Keep the deposit's own outline. A wet glint comes first. Only the last
// four phases dissolve individual grains through the painted island mask.
function thaw(source,mask,n,freshCut) {
    const result=copy(source)
    const damp=(1-n/snow.phases)**2*(freshCut ? .5 : 1)
    const recession=clamp((snow.islandsBelow-n)/(snow.islandsBelow-1))**2
    pixels(source,(x,y,k)=>{
        if(!source.bytes[k+3]) return
        const groove=mask.bytes[k]/255,base=mask.bytes[k+1]/255
        const edge=max(base,1-(source.bytes[k+source.width*4+3]||0)/255)
        const shine=mask.bytes[k+2]/255*edge*damp
        const opacity=clamp(1-recession*(.26+1.12*groove))
        const wet=(.24+.46*edge+.30*groove)*damp
        for(let c=0;c<3;c++) {
            const v=source.bytes[k+c]
            const tint=[62,144,211][c]
            const darkened=v+(tint-v)*wet*.78
            result.bytes[k+c]=round(darkened+(255-darkened)*shine*.88)
        }
        result.bytes[k+3]=round(source.bytes[k+3]*opacity*(1-.15*wet))
        if(result.bytes[k+3]<=1) result.bytes.fill(0,k,k+4)
    })
    return result
}

// Each P1 break removes the left tip. Weight the advance from the cut
// towards the outside by missing alpha, so even the narrow V03 tip gets
// three distinct steps. Retained pixels always stay in place.
function repair(variant,full,rest,mask) {
    const rank=new Float64Array(full.width)
    pixels(full,(x,y,k)=>{rank[x]+=full.bytes[k+3]-rest.bytes[k+3]})
    const total=rank.reduce((a,b)=>a+b,0)
    assert(total>0,'empty S04 cut for '+variant)
    let remaining=total
    for(let i=0;i<rank.length;i++) {
        remaining-=rank[i]
        rank[i]=(remaining+.5*rank[i])/total
    }
    const base=safe(rest,snow)
    let previous=base
    return [1,2,3].map(step=>{
        const image=copy(full)
        pixels(image,(x,y,k)=>{
            const a=rest.bytes[k+3],delta=full.bytes[k+3]-a
            if(!delta) return
            const grain=mask.bytes[k]/255-.5
            const fill=clamp(.5+3*(step/4-rank[x]+.24*grain))
            // Exclude the fractional matte carried by the V03 source at
            // the portrait boundary. Keep every surviving pixel unchanged.
            image.bytes[k+3]=delta<=1 ? a : round(a+delta*fill)
        })
        const mass=safe(image,snow)
        assert(mass>previous&&mass<total+base,'missing S04 repair step')
        previous=mass
        const name='S04'+variant+'P1Repair'+step
        save(name,image)
        return name
    })
}
const seen=new Map()
const snowData=snow.variants.map((variant,index)=>{
    const mask=plane('R05'+variant,snow.size,()=>wetMask(variant,index))
    const bank='S02'+variant
    const growth=Array.from({length:snow.phases},(_,i)=>readSnow(bank+(i===snow.phases-1?'Full':'Grow'+pad(i+1))))
    const full=growth.at(-1),rest=readSnow('S04'+variant+'P1Stage12Rest')
    function sequence(stem,last,cut) {
        const result=[]
        let previous=0
        if(cut) {
            // A common repair set is safe only while every released stage
            // has the exact same cut projected onto its own growth mask.
            const landing=growth[last-1].bytes
            pixels(cut,(_,__,k)=>{
                if(cut.bytes[k+3]!==min(rest.bytes[k+3],landing[k+3])) assert.fail(stem+' cut differs')
            })
        }
        for(let n=1;n<last;n++) {
            const name=stem+'Thaw'+pad(n)
            const source=cut ? copy(growth[n-1]) : growth[n-1]
            if(cut) pixels(source,(_,__,k)=>{source.bytes[k+3]=min(source.bytes[k+3],cut.bytes[k+3])})
            const image=thaw(source,mask,n,cut&&n===last-1)
            const weight=safe(image,snow)
            assert(weight>previous,name+' did not recede monotonically')
            previous=weight
            const hash=createHash('sha256').update(image.bytes).digest('hex')
            if(!seen.has(hash)) {
                const id=stem+'R05Thaw'+pad(n)
                save(id,image)
                seen.set(hash,id)
            }
            result.push(seen.get(hash))
        }
        return result
    }
    const after=[9,10,11,12].map(n=>{
        const stem='S04'+variant+'P1Stage'+pad(n)
        return sequence(stem,n,readSnow(stem+'Rest'))
    })
    return {thaw:sequence(bank,snow.phases),after,rebuild:repair(variant,full,rest,mask)}
})
function luaList(items) {
    return '{'+items.map(v=>Array.isArray(v)?luaList(v):JSON.stringify(v)).join(',')+'}'
}
const data=[
    '-- Generated by dev/export_playerframe_surface.mjs. UI boxes use positive Y down.',
    'local _, palette = ...',
    'palette.surface = {',
    '    glaze={id="'+glaze.id+'",box='+luaList(contact.box)+'},',
    '    plate={id="'+plate.id+'",box='+luaList(plate.box)+',book='+luaList(plate.book)+',seconds='+plate.seconds+',fadeSeconds='+plate.fadeSeconds+'},',
    '    snow={',
    ...snowData.map(({thaw,after,rebuild})=>'        {thaw='+luaList(thaw)+',rebuild='+luaList(rebuild)+',after={\n'+after.map(row=>'            '+luaList(row)+',').join('\n')+'\n        }},'),
    '    },','}',''
]
writeFileSync('Skycoat_Palettes/Blizzard/PlayerFrameSurfaceData.lua',data.join('\n'))
writeFileSync(art+'/path-ui.json',JSON.stringify(pathUI)+'\n')
console.log(files.size+' surface textures, '+seen.size+' distinct R05 images. Protected regions clear. Exact I05 join on light and dark.')
