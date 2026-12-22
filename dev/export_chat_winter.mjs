import {featherMotion} from './motion_edges.mjs'
import {saveMotion,release} from './motion_art.mjs'
const alternate=process.argv[2]==='--motion' && process.argv[3]
// Only --fit replaces the editable rail paintings. Shipping TGAs and all
// FlipBooks use the same local box, including their transparent margins.
import {readFileSync,writeFileSync} from 'node:fs'
import {raster,randomStream,over,pixels,pasteCell} from './atlas.mjs'
import {balanceSnow,winterCompiler} from './winter_layers.mjs'
import {particles} from './particles.mjs'
import {fringe} from './ice_contact.mjs'
import {railSnow} from './rail_snow.mjs'

const dir='docs/art/ChatFrame1-RightRail/Winter/',out='Skycoat_Palettes/Media/Chat'
const master=JSON.parse(readFileSync(dir+'master.json'))
const brushes=JSON.parse(readFileSync('dev/particle_brushes.json'))
const {size,box,contact,banksYUpDownInOut:banks}=master
const [left,top,width,height]=box
const {round,abs,min,max,sin,cos}=Math
const clamp=x=>max(0,min(1,x))
const {source,exportMaterial,save}=winterCompiler({
    dir,out,fit:process.argv.includes('--fit'),master,points,fitPlanes
})
const powder=railSnow(source)

function points(image,spec,visit) {
    pixels(image,(i,j,k)=>{
        const x=left+(i+.5)*width/image.width,y=top+(j+.5)*height/image.height
        const border=!i || i===image.width-1 || !j || j===image.height-1
        visit(x,y,k,0,x<=6 || x>=master.ui[0] || y>=master.ui[1],border)
    })
}

function fitPlanes(id,spec) {
    const full=raster(size),mask=raster(size),random=randomStream(spec.seed)
    const ice=spec.class==='ice'
    const shelves=spec.shelves?.map(([level,tips])=>fringe(
        x=>level+.14*(x-contact)**2,[[contact,4.6,1]],tips))
    points(full,spec,(x,y,k,_,blocked,border)=>{
        if(blocked || border) return
        // The narrow trim is mostly transparent in game. Give it one
        // descending shoulder, rather than a stack of equally bright caps.
        const run=clamp((y-top)/height)
        const weight=(.06+.94*(1-run)**1.8)*clamp((y-top)/11)
        if(shelves) {
            const grain=random()
            let delay=1
            for(const shelf of shelves) shelf(x,y,(u,v,alpha,start)=>{
                const j=4*(round(u)+round(v)*source.width)
                const shoulder=clamp(1.7-.41*abs(x-contact))
                const a=weight*clamp(alpha)*source.bytes[j+3]/255*shoulder
                if(a<.03) return
                over(full.bytes,k,source.bytes[j],source.bytes[j+1],source.bytes[j+2],a)
                delay=min(delay,start)
            })
            if(full.bytes[k+3]) mask.bytes.set([235*delay,235*clamp(delay+.09*grain),255*grain,full.bytes[k+3]],k)
            return
        }
        // A short cap at each shoulder, then a thinning downhill tail.
        // Keep the material attached to the background edge, even at low mass.
        const dx=x-contact+.31+.25*sin(y*.38)
        const grain=random(),wave=.61*sin(y*.89+dx*.7)+.39*sin(y*1.83)+.28*cos(y*3.1-dx)
        let depth=0,face=0
        for(const [center,up,down,inward,outward] of banks) {
            const a=y-center+.56*dx*sin(.37*center)
            const t=a/(a<0 ? up : down)
            const peak=dx<0?inward:outward
            const d=peak*max(0,1-t*t)**(t<0 ? .55 : 1.67)
            if(d>depth) { depth=d; face=t }
        }
        const end=clamp(min(y-top,top+height-y)/3)
        const extent=max(.01,(depth+.21+.39*wave+.48*(grain-.5))*end)
        const ridge=clamp(abs(dx)/extent)
        if(spec.class==='rainfilm') {
            const shine=clamp(1.3-abs(dx+.8+wave*.35)*2)
            const wet=end*clamp(extent+.72-abs(dx))*(.44+.25*wave+.15*grain)
            over(full.bytes,k,42+184*shine,99+144*shine,145+110*shine,wet)
        } else if(ice) {
            const reach=1.15+.38*depth+.41*wave+.19*cos(.72*y+dx*3)
            const strength=weight*end*clamp(reach-abs(dx)+.2*grain)
            const sheen=clamp(.24+.54*cos(2.2*dx+.15*sin(y))+.17*grain)
            over(full.bytes,k,139+98*sheen,178+67*sheen,242+13*sheen,strength*(.34+.42*sheen))
        } else {
            // A continuous windward spine links the small ledges. The
            // scrollbar often fades completely, so isolated bright pockets
            // would look like points hanging in mid-air.
            const crest=1.38*Math.exp(-(((y-25)/15)**2))
            const shoulder=(.94+crest+.19*weight*depth+.12*wave)*end
            const alpha=end*weight*clamp(.5+2.35*(shoulder-abs(dx)))
            const light=clamp(.71-.14*face-.37*abs(dx)/max(.1,shoulder)-.068*dx)
            powder(full.bytes,k,y+32,light,alpha,grain)
        }
        if(!full.bytes[k+3]) return
        const distance=ice?abs(dx)/3:ridge
        const delay=clamp(.61*distance+.22*(1-depth/3.6)+.07*wave+.12*grain)
        mask.bytes[k]=round(delay*255)
        // Keep the edge wet longer than the exposed tips. A nonnegative
        // delay also keeps the first contact pixels after mass balancing.
        mask.bytes[k+1]=round(255*clamp(delay+.09*(1+sin(y*.61))+.07*distance))
        mask.bytes[k+2]=round(255*grain)
        mask.bytes[k+3]=full.bytes[k+3]
    })
    balanceSnow(mask)
    return {full,mask}
}

function bake(spec,variant) {
    const {book:[cols,rows,n],cell,seconds,seed,levels,emitter}=spec
    for(const [tier,suffix] of (levels||['']).entries()) {
        let emitters=spec.emitters
        if(spec.pockets) emitters=spec.pockets.map(i=>({...emitter,path:[contact,banks[i][0]]}))
        if(levels) emitters=spec.releases.slice(0,tier+1).map(e=>({...emitter,...e}))
        const source={box,seed,emitters}
        const draw=particles(variant?release(source,variant,seconds):source,brushes,seconds)
        const atlas=raster([cols*cell[0],rows*cell[1]])
        for(let i=0;i<n;i++) {
            const tile=raster(cell)
            draw(tile,seconds*i/n)
            pasteCell(atlas,tile,cols,i)
        }
        featherMotion(atlas,cols,rows,spec.class==='meltwater'?'fall':'particle')
        if(variant) saveMotion('Chat',spec.id+suffix,variant,atlas)
        else save(spec.id+suffix,atlas)
    }
}

if(alternate) {
    for(const spec of master.layers) if(spec.class===alternate) for(let v=2;v<=6;v++) bake(spec,v)
    process.exit(0)
}
const rows=[]
for(const spec of master.layers) {
    const fields=['id="'+spec.id+'"','class="'+spec.class+'"','x='+left,'y='+(-top),'width='+width,'height='+height]
    if(spec.minEffect) fields.push('minEffect='+spec.minEffect)
    if(spec.stages) {
        exportMaterial(spec.id,{...spec,size,box})
        fields.push('stages='+spec.stages)
        if(spec.thaw) fields.push('thaw="'+spec.thaw+'"')
    } else {
        bake(spec)
        const [cols,rows,frames]=spec.book
        fields.push('loop={columns='+cols+',rows='+rows+',frames='+frames+',seconds='+spec.seconds+
            (spec.levels?',byAmount=true':'')+'}')
    }
    rows.push('        {'+fields.join(',')+'},')
}
writeFileSync('Skycoat_Palettes/ChatWinterData.lua',[
    '-- Generated by dev/export_chat_winter.mjs. V01, native right rail.',
    'local _, palette = ...','palette.chatWinter = {',
    '    width='+master.ui[0]+',height='+master.ui[1]+',focusSuffix="'+master.focusSuffix+'",',
    '    layouts={"'+master.profiles.join('","')+'"},','    layers={',...rows,'    },','}',''
].join('\n'))
