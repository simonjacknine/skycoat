import {featherMotion} from './motion_edges.mjs'
// Rebuild the editable paintings with --fit. Plain export preserves manual edits.
import {readFileSync,writeFileSync} from 'node:fs'
import {raster,randomStream,over,pixels,pasteCell} from './pipeline/atlas.mjs'
import {balanceSnow,winterCompiler} from './winter_layers.mjs'
import {railSnow,cornice} from './rail_snow.mjs'
import {fringe} from './ice_contact.mjs'
import {particles} from './particles.mjs'

const dir='docs/art/ImmersiveChat/',out='Skycoat_Palettes/Media/Immersive/Chat'
const master=JSON.parse(readFileSync(dir+'master.json'))
const {size,box,seed,banksXRadiusDepth:banks,needlesXWidthLengthDelay:tips}=master
const {min,max,sin,cos,abs,round,exp}=Math
const clamp=x=>max(0,min(1,x))
const {save,exportMaterial,source}=winterCompiler({
    dir,out,master,fit:process.argv.includes('--fit'),points,fitPlanes
})
const powder=railSnow(source)
function points(image,spec,visit) {
    pixels(image,(i,j,k)=>visit((i+.5)*box[2]/size[0],(j+.5)*box[3]/size[1],k,0,
        false,!i || !j || i===size[0]-1 || j===size[1]-1))
}

// Keep the sockets, snow edge and thaw paths in the same coordinates.
function depth(x) {
    let high=0
    for(const [center,radius,peak] of banks)
        high=max(high,peak*max(0,1-((x-center)/radius)**2)**1.35)
    return .55+high*(.89+cornice(x))+.21*sin(.68*x)
}
const rim=x=>depth(x)*.73
const needles=fringe(rim,banks.map(([x,r,d])=>[x,r,d/7]),tips,{deep:true})

// Taper the vein and its side branches. Rasterise only in each branch's box.
function fans(image,random) {
    const sx=size[0]/box[2],sy=size[1]/box[3]
    function branch(x,y,length,angle,weight) {
        const dx=sin(angle),dy=cos(angle),u=x+length*dx,v=y+length*dy
        const low=max(1,Math.floor(sy*(min(y,v)-1))),left=max(1,Math.floor(sx*(min(x,u)-1)))
        for(let j=low;j<min(size[1]-1,(max(y,v)+1)*sy);j++)
            for(let i=left;i<min(size[0]-1,(max(x,u)+1)*sx);i++) {
                const a=(i+.5)/sx-x,b=(j+.5)/sy-y,t=clamp((a*dx+b*dy)/length)
                const d=Math.hypot(a-t*length*dx,b-t*length*dy)
                const shade=clamp(.65+.35*cos(t*4+angle))
                over(image.bytes,4*(j*size[0]+i),135+95*shade,190+57*shade,245,
                    weight*clamp(1.3-1.6*d)*(1-t)**.65)
            }
    }
    for(const [x,length,angle] of master.fansXLengthInclination) {
        branch(x,1,length,angle,.44)
        for(let l=1;l<length*.89;l+=1.2+random()) {
            const sign=random()>.5?1:-1
            const reach=(.22+.21*random())*(length-l)
            branch(x+l*sin(angle),1+l*cos(angle),reach,angle+sign*.94,.34)
            branch(x+l*sin(angle),1+l*cos(angle),reach*.73,angle-sign*.82,.23)
        }
    }
}

function fitPlanes(id,spec) {
    const full=raster(size),mask=raster(size),random=randomStream(seed)
    if(spec.class==='ice') fans(full,random)
    points(full,spec,(x,y,k,_,blocked,border)=>{
        if(border) return
        const grain=random(),d=depth(x),side=min(x,box[2]-x)
        const edge=clamp(side/4)*clamp((y-.35)*2)
        const body=clamp(d/6+.05*cos(x))
        let delay=1
        if(spec.class==='icefringe') {
            needles(x,y,(u,v,alpha,start)=>{
                // Wrap the horizontal contact sample, never the taper.
                const i=4*(round(u)%source.width+round(v)*source.width)
                const opacity=edge*alpha*source.bytes[i+3]/255
                over(full.bytes,k,source.bytes[i],source.bytes[i+1],source.bytes[i+2],
                    opacity*(.48+.38*exp(-side/39)))
                if(opacity>.01) delay=min(delay,start)
            })
        } else if(spec.class==='snow') {
            const h=d+.42*(grain-.5),light=clamp(1-y/max(.1,h))
            powder(full.bytes,k,x+22,light,edge*clamp(.5+(h-y)*2)*(.61+.36*light),grain)
            delay=clamp(.73*(1-light)+.16*(1-body)+.09*grain)
        } else {
            const fringe=sin(.4*x+.19*y)+.55*cos(1.38*x-.35*y)
            const stain=clamp(1-y/(4+3.1*d+fringe))**1.6
            const shine=clamp(.62+.16*fringe+.21*(grain-.5))
            over(full.bytes,k,87+105*shine,148+77*shine,218+37*shine,
                edge*stain*(.15+.37*shine)*(.44+.56*body))
            delay=clamp(.026*y+.15*(1-body)+.11*grain)
        }
        if(!full.bytes[k+3]) return
        mask.bytes.set([round(225*delay),round(225*delay+22*grain),round(255*grain),full.bytes[k+3]],k)
    })
    // Keep length-based timing on translucent hanging tips. Balancing by
    // opacity would consume most stages on the broad opaque mantle alone.
    if(spec.class!=='icefringe') balanceSnow(mask)
    return {full,mask}
}

function runoff(seconds) {
    return master.drops.map((index,i)=>{
        const [x,,length]=tips[index]
        const y=rim(x)
        return {brush:'water',path:[x,y,x,y,x,y+.31*length,x,y+.58*length],slide:.24,
            at:seconds*i/master.drops.length,count:1,
            life:.94,velocity:[0,8],gravity:80,radius:[.93,1.3],opacity:.51}
    })
}

function motionSheet({id,cell,book:[columns,rows,frames],seconds,box,emitter}) {
    const brushes=JSON.parse(readFileSync('dev/particle_brushes.json'))
    const emitters=emitter?[emitter]:runoff(seconds)
    const draw=particles({box,seed,emitters},brushes,seconds)
    const atlas=raster([columns*cell[0],rows*cell[1]])
    for(let i=0;i<frames;i++) {
        const tile=raster(cell)
        draw(tile,i*seconds/frames)
        pasteCell(atlas,tile,columns,i)
    }
    save(id,featherMotion(atlas,columns,rows,emitter?'particle':'fall'))
}

const rows=master.layers.map(spec=>{
    const [x,y,width,height]=spec.box||box
    let motion
    if(spec.book) {
        motionSheet(spec)
        const [columns,rows,frames]=spec.book
        motion='loop={columns='+columns+',rows='+rows+',frames='+frames+',seconds='+spec.seconds+'}'
    } else {
        exportMaterial(spec.id,{...spec,size,box})
        motion='stages='+spec.stages
    }
    return '    {id="'+spec.id+'",class="'+spec.class+'",minEffect=3,x='+x+',y='+(-y)+
        ',width='+width+',height='+height+','+motion+'},'
})
writeFileSync('Skycoat_Palettes/Blizzard/ImmersiveChat.lua',[
    '-- Generated by dev/export_immersive_chat.mjs. Relative to the chat sill.',
    'local _, palette = ...','palette.immersiveChat = {',...rows,'}',''
].join('\n'))

// Optional contact sheet and animation. Only the offline proof needs sharp.
if(process.argv.includes('--proof')) {
    const {createRequire}=await import('node:module')
    const sharp=createRequire(import.meta.url)('sharp')
    const {compose}=await import('./previews/profile_preview.mjs')
    const ref=JSON.parse(readFileSync(dir+master.reference))
    const studio=JSON.parse(readFileSync(dir+master.studio))
    const {left,top}=studio.nativeFrameBounds.previewPx
    const w=928,h=136,px=studio.baseUnitToPixels*studio.effectiveScale
    const geom={ox:left-1450+6*px,oy:top-884-3*px,w,h,px}
    const raw=await sharp(dir+'../ChatFrame1-RightRail/'+ref.capture.originals[0].filename)
        .extract({left:1450,top:884,width:w,height:h}).removeAlpha().raw().toBuffer()
    const pass=(id,dy,depth,cell=0,[cols,rows]=[1,1])=>[id,0,dy,419,depth,1,cell,cols,rows,1,1,1].join(',')
    const drops=master.layers.find(l=>l.class==='meltwater')
    const flakes=master.layers.find(l=>l.class==='snowfall')
    function frame(phase,motion,at) {
        const layers=[pass('Tracker/RailS02Full',-12,14.4)]
        if(phase) for(const {id,stages} of master.layers)
            if(stages) layers.push(pass('Immersive/Chat/'+id+phase,0,box[3]))
        if(motion) layers.push(pass('Immersive/Chat/'+motion.id,0,motion.box[3],at,motion.book))
        return layers.join(';')
    }
    const poses=[frame(),frame('Full',flakes,17),frame('Grow1'),frame('Full',flakes,5),frame('Thaw3',drops,11),frame('Full')]
    const images=poses.map((_,i)=>compose(i,i<2?raw:Buffer.alloc(3*w*h,i===5?210:29),poses,geom))
    await sharp(Buffer.concat(images),{raw:{width:w,height:h*images.length,channels:3}})
        .png().toFile(dir+'Proof.png')
    for(const [name,phase,motion] of [['Thaw','Thaw3',drops],['Snowfall','Full',flakes]]) {
        const count=motion.book[2]
        const reel=Array.from({length:count},(_,i)=>frame(phase,motion,i))
        const frames=reel.map((_,i)=>compose(i,Buffer.alloc(3*w*h,29),reel,geom))
        await sharp(Buffer.concat(frames),{raw:{width:w,height:h*count,channels:3,pageHeight:h}})
            .webp({lossless:true,loop:0,delay:Array(count).fill(round(1000*motion.seconds/count))})
            .toFile(dir+name+'.webp')
    }
}
