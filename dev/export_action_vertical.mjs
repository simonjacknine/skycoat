// V01 fit against Forever's default right-hand grid. --fit reconstructs
// editable planes. Normal exports preserve edits to the PNG masters.
import assert from 'node:assert/strict'
import {readFileSync,writeFileSync} from 'node:fs'
import {raster,randomStream,over,pixels,pasteCell} from './atlas.mjs'
import {balanceSnow,winterCompiler} from './winter_layers.mjs'
import {particles} from './particles.mjs'
import {exportFlanks} from './action_slides.mjs'
import {barRime} from './ice_contact.mjs'

const dir='docs/art/ActionBar-Vertikal/',out='Skycoat_Palettes/Media/ActionBarVertical'
const master=JSON.parse(readFileSync(dir+'master.json'))
const brushes=JSON.parse(readFileSync('dev/particle_brushes.json'))
const [width,height]=master.ui
const {round,abs,min,max,sin,cos}=Math
const clamp=x=>max(0,min(1,x))
const {source,exportMaterial,files,save}=winterCompiler({
    dir,out,fit:process.argv.includes('--fit'),master,points,fitPlanes
})

function stripBox(bar,part,layer) {
    if(part==='Head') return [-bar.Left.depth,-layer.height,width+bar.Left.depth+bar.Right.depth,layer.height]
    return [part==='Left'?-bar.Left.depth:width,0,bar[part].depth,height]
}

function points(image,spec,visit) {
    const [left,top,w,h]=spec.box
    pixels(image,(i,j,k)=>{
        const x=left+(i+.5)*w/image.width,y=top+(j+.5)*h/image.height
        const blocked=y>=height || y>=0 && x>=0 && x<width
        const border=spec.part==='Head' ? !i || i===image.width-1 || !j
            : j===image.height-1 || (spec.part==='Left' ? !i : i===image.width-1)
        visit(x,y,k,0,blocked,border)
    })
}

function fitPlanes(id,spec) {
    const full=raster(spec.size),mask=raster(spec.size)
    const random=randomStream(spec.seed)
    const head=spec.part==='Head',left=spec.part==='Left',ice=spec.class==='ice'
    const depth=head?spec.box[3]:spec.depth
    points(full,spec,(x,y,k,_,blocked,border)=>{
        if(blocked || border) return
        // Tangent position and outward distance in UI units. Taper the
        // side pockets downwards without introducing a pattern per button.
        const t=head?x:y,d=head?-y:left?-x:x-width
        const u=t+spec.seed%123
        const grain=random(),wave=.62*sin(.39*u)+.27*cos(1.13*u)+.11*sin(1.95*u)
        let bank=0
        for(const [center,radius,peak] of spec.banks) {
            const r=(t-center)/radius
            bank=max(bank,peak*max(0,1-r*r)**(head ? 1.9 : r<0 ? .93 : 2.5))
        }
        const end=head?clamp(min(x-spec.box[0],spec.box[0]+spec.box[2]-x)/3.3):clamp((height-y)/9)
        let ridge
        if(ice) {
            // The broad centre of a snow cap stays bare longer in dry cold.
            const exposure=head?clamp((abs(x-width*.5)-3.5)/7):1
            ridge=barRime(full.bytes,k,u,d,head?5.8:depth*.95,end*exposure,bank,wave,grain)
        } else {
            const relief=head ? .28+.62*bank+.072*wave : .029+.84*bank+.068*wave+.038*sin(u*.12)
            const extent=depth*end*clamp(relief)
            const shape=clamp(.5+(extent-d)*(head?1.75:3))*clamp(5*end)
            if(!shape) return
            ridge=clamp(d/max(.01,extent))
            const sx=round(612+468*sin(.026*u+.054*wave))
            const sy=round(216-91*ridge+6*wave)
            const at=4*(sx+sy*source.width),texture=source.bytes[at+3]/255
            const light=.76+.35*ridge+.042*wave+.113*(grain-.5)+.047*cos(.68*x-.32*y)
            const sample=(c,base)=>min(255,round((base*(1-texture)+source.bytes[at+c]*texture)*light+(grain>.96?21:0)))
            over(full.bytes,k,sample(0,218),sample(1,234),sample(2,252),shape*(.83+.17*texture))
        }
        if(!full.bytes[k+3]) return
        const delay=clamp(.63*ridge+.19*(1-bank)+.09*wave+.095*grain)
        mask.bytes[k]=round(delay*255)
        mask.bytes[k+1]=round(255*clamp(delay+.18*sin(u*.33)+.09*(1-bank)))
        mask.bytes[k+2]=round(255*grain)
        mask.bytes[k+3]=full.bytes[k+3]
    })
    balanceSnow(mask)
    return {full,mask}
}

function motion(id,spec,layer) {
    const head=spec.part==='Head'
    const {book,cell,emitter}=head?layer.head:layer.side
    const [cols,rows,frames]=book
    const sheet=raster([cols*cell[0],rows*cell[1]])
    const e={...emitter,duration:layer.seconds}
    let emitters=[e]
    if(!head) {
        const center=spec.box[0]+spec.depth/2
        // Lift loose powder only from the prepared pockets. Ordinary
        // snowfall travels the full column independently of accumulation.
        if(layer.id==='W02') {
            emitters=spec.banks.map(([y],i)=>({...e,path:[center,y],
                count:Math.floor((e.count+i)/spec.banks.length)}))
        } else e.path=[center,e.path[1]]
    }
    const draw=particles({box:spec.box,seed:spec.seed,emitters},brushes,layer.seconds)
    for(let i=0;i<frames;i++) {
        const tile=raster(cell)
        draw(tile,layer.seconds*i/frames)
        pasteCell(sheet,tile,cols,i)
    }
    save(id,sheet)
}

const [four,five]=master.bars
assert(four.Left.depth+five.Right.depth<master.grid.pairGap && four.Right.depth<master.grid.screenMargin)
const bars=[],layers=[]
for(const bar of master.bars) {
    for(const [i,part] of ['Head','Left','Right'].entries()) {
        const prefix=bar.id+part
        for(const layer of master.layers) {
            const spec={...bar[part],part,box:stripBox(bar,part,layer),seed:bar.seed+i*1009,
                class:layer.class,stages:layer.stages,thaw:layer.thaw && prefix+layer.thaw}
            if(layer.stages) exportMaterial(prefix+layer.id,spec)
            else motion(prefix+layer.id,spec,layer)
        }
    }
    const flanks=exportFlanks(bar.id,bar,brushes,save)
    bars.push('        {id="'+bar.id+'",key="'+bar.key+'",left='+bar.Left.depth+',right='+bar.Right.depth+',flanks='+flanks+'},')
}
function book({book:[cols,rows,frames]},seconds) {
    return '{columns='+cols+',rows='+rows+',frames='+frames+',seconds='+seconds+'}'
}
for(const layer of master.layers) {
    const args=['id="'+layer.id+'"','class="'+layer.class+'"','height='+layer.height]
    if(layer.minEffect) args.push('minEffect='+layer.minEffect)
    if(layer.thaw) args.push('thaw="'+layer.thaw+'"')
    if(layer.stages) args.push('stages='+layer.stages)
    else args.push('headBook='+book(layer.head,layer.seconds),'sideBook='+book(layer.side,layer.seconds))
    layers.push('        {'+args.join(',')+'},')
}
writeFileSync('Skycoat_Palettes/ActionBarVerticalData.lua',[
    '-- Generated by dev/export_action_vertical.mjs. V01 grid draft, Studio verification pending.',
    'local _, palette = ...','palette.actionVertical = {','    layout="'+master.layout+'",',
    '    bars={',...bars,'    },','    layers={',...layers,'    },','}',''
].join('\n'))
console.log('Vertical action bars:',files.size,'textures')
