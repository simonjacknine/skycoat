// Offline masters and fixed poses for the horizontal Forever bars. --fit
// regenerates editable planes. Normal exports preserve hand-painted changes.
import assert from 'node:assert/strict'
import {writeFileSync} from 'node:fs'
import {raster,randomStream,over,pixels} from './atlas.mjs'
import {balanceSnow,winterCompiler} from './winter_layers.mjs'
import {exportActionMovie,exportFlanks} from './action_slides.mjs'
import {barRime} from './ice_contact.mjs'
import {dir,master,media,motifs,read,reference} from './action_studio.mjs'

const fit=process.argv.includes('--fit')
const {round,abs,min,max,sin,cos,floor}=Math
const clamp=x=>max(0,min(1,x))
const brushes=read('dev/particle_brushes.json')
for(const name of master.references) reference(name)

// Each split is a literal half of the same native-width master at every
// phase. Never stretch a whole snow bank into the remaining free half.
function derivedTiles(id,image,save) {
    if(!/^XP[ISR]\d/.test(id)) return
    const w=image.width/2,h=image.height
    master.surfaces.XP.splits.forEach((side,i)=>{
        const half=raster([w,h])
        for(let y=0;y<h;y++) {
            const start=4*w*(2*y+i)
            image.bytes.copy(half.bytes,y*4*w,start,start+4*w)
        }
        save('XP'+side+id.slice(2),half)
    })
}
const {files,source,save,exportMaterial}=winterCompiler({
    dir,out:media,fit,master,points,fitPlanes,derivedTiles
})

function points(image,spec,visit) {
    const [left,top,w,h]=spec.box
    const guards=Object.values(spec.protectedUI||{})
    pixels(image,(i,j,k)=>{
        const x=left+(i+.5)*w/image.width,y=top+(j+.5)*h/image.height
        let blocked=false
        switch(spec.name) {
        case 'Grid': blocked=y>=1.5; break
        case 'Main': blocked=y<1.5 || y>5.5 || x<12 || x>563; break
        case 'XP': blocked=y>=-1; break
        case 'Left': blocked=x>139 || (x>105 && y>15); break
        case 'Right': blocked=x<15 || (x<49 && y>15); break
        default: blocked=guards.some(([l,t,r,b])=>x>=l-1 && x<=r+1 && y>=t-1 && y<=b+1)
        }
        // The bottom of a straight strip sits flush on the contact line.
        visit(x,y,k,0,blocked,!i || i===image.width-1 || !j || spec.contacts && j===image.height-1)
    })
}

function contact(points,x) {
    for(let i=1;i<points.length;i++) {
        const [u,a]=points[i-1],[v,b]=points[i]
        if(x>=u && x<=v) return a+(b-a)*(x-u)/(v-u)
    }
}

function fitPlanes(id,spec,motif=master) {
    const full=raster(spec.size),mask=raster(spec.size)
    const random=randomStream(motif.seed+spec.ui[0])
    const frost=spec.class==='ice'
    const cap=spec.contacts
    const thin=spec.box[3]<5
    const banks=cap?motif[spec.wyvern||spec.name.toLowerCase()]:motif.banks
    const offset=motif.seed%171
    points(full,spec,(x,y,k,_,blocked,border)=>{
        if(blocked || border) return
        const line=cap?.find(path=>x>=path[0][0] && x<=path.at(-1)[0])
        if(cap && !line) return
        const [a,b]=cap?[line[0][0],line.at(-1)[0]]:spec.span
        const t=(x-a)/(b-a)
        if(t<=0 || t>=1) return
        const tail=cap && line===cap[0]
        const spur=spec.wyvern && line!==cap[1] && line!==spec.nape
        const bottom=cap?contact(line,x):spec.box[1]+spec.box[3]
        const grain=random(),u=x+offset
        const wave=.51*sin(.23*u)+.28*cos(.57*u)+.14*sin(1.42*u)
        const edge=clamp(min(x-a,b-x)/(spur?2:tail?3:cap?7:10))
        // A whole two-crest motif across a six-unit horn produces spikes.
        // Give each small ledge a single rounded cap, varied by the same seed.
        let relief=0
        if(spur) relief=(.64+.18*sin(a+offset))*Math.sqrt(4*t*(1-t))
        else for(const [center,radius,peak] of banks) {
            const z=abs(t-center)/radius
            relief=max(relief,peak*max(0,1-z*z)**1.85)
        }
        const foot=cap?2.45+1.15*wave:0
        const d=bottom-y
        if(d< -foot) return
        let ridge
        if(frost) {
            const limit=thin?spec.box[3]*.9:tail||spur?3:cap?5.5:6.4
            ridge=barRime(full.bytes,k,u,d,limit,edge,relief,wave,grain)
        } else {
            let height=thin?spec.box[3]*.87:tail?5.8:cap?13:16
            if(spec.wyvern) height=spur?5.8:line===spec.nape?7:11
            const depth=height*edge**.55*clamp(.24+.78*relief+.09*wave+.028*sin(u*.8+y))
            if(d>depth+1) return
            ridge=clamp((d+foot)/(depth+foot))
            const inset=cap?clamp(.95*(d+foot)):1
            const shape=clamp(1.5*(depth-d)+.22)*inset*clamp(edge*4)
            // Sample the same painted snow material as the unit frames. Each
            // crest follows the measured local rail, wing, head or tail.
            const sx=580+floor(459*sin(u*(cap?.022:.014)+.07*wave))
            const sy=round(211-95*ridge+6*wave)
            const j=4*(sx+sy*source.width)
            const texture=source.bytes[j+3]/255
            const sparkle=grain>.953?27:0
            const light=.77+.34*ridge+.045*wave+.095*(grain-.5)+.055*cos(.31*x-.37*y)
            const shade=(c,base)=>min(255,round((base*(1-texture)+source.bytes[j+c]*texture)*light+sparkle))
            over(full.bytes,k,shade(0,218),shade(1,234),shade(2,252),shape*(.82+.18*texture))
        }
        const strength=full.bytes[k+3]
        if(!strength) return
        const delay=clamp(.6*ridge+.17*(1-relief)+.16*(1-edge)+.09*wave+.085*grain)
        mask.bytes[k]=round(delay*255)
        mask.bytes[k+1]=round(255*clamp(delay+.14*sin(x*.14+y*.6)+.11*(1-relief)))
        mask.bytes[k+2]=round(255*grain)
        mask.bytes[k+3]=strength
    })
    balanceSnow(mask)
    return {full,mask}
}

const rows=[]
const boxString=box=>'{'+box.join(',')+'}'
function register(name,spec,layout,width,box,movies) {
    const fields=['id="'+name+'"','layout="'+layout+'"','width='+width,'height='+spec.ui[1],'box='+boxString(box)]
    if(spec.target) fields.push('target="'+spec.target+'"')
    const flanks=exportFlanks(name,spec,brushes,save)
    if(flanks) fields.push('flanks='+flanks)
    if(movies.length) fields.push('movies={'+movies.join(',')+'}')
    rows.push('    {'+fields.join(',')+'},')
}
for(const [name,spec] of Object.entries(master.surfaces)) {
    const frost={...spec,name,class:'ice',stages:master.stages.I01}
    exportMaterial(name+'I01',frost)
    if(name==='Grid') exportMaterial(name+'I01',frost,motifs[1])
    for(const motif of motifs) {
        exportMaterial(name+'S02',{...spec,name,class:'snow',stages:master.stages.S02,thaw:name+'R05'},motif)
    }
    const movies=[]
    for(const [id,movie] of Object.entries(master.movies)) {
        if(!id.startsWith(name)) continue
        const loop=exportActionMovie(id,movie,brushes,save)
        movies.push('{id="'+id+'",class="'+movie.class+'",box='+boxString(movie.box)+
            ',minEffect='+(movie.minEffect||1)+',loop='+loop+'}')
    }
    register(name,spec,spec.layout,spec.ui[0],spec.box,movies)
    for(const side of spec.splits||[]) {
        const [x,y,width,height]=spec.box
        register(name+side,spec,spec.layout+'-'+side,spec.ui[0]/2,[x,y,width/2,height],[])
    }
}
writeFileSync('Skycoat_Palettes/ActionBarWinterData.lua',[
    '-- Generated by dev/export_action_winter.mjs from the Forever 71346 references.',
    'local _, palette = ...',
    'palette.actionWinter = {',
    '    frostStages='+master.stages.I01+', snowStages='+master.stages.S02+', motifs='+motifs.length+',',
    ...rows,'}',''
].join('\n'))
console.log('ActionBar winter:',files.size,'textures')
