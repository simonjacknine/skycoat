import {featherMotion} from './motion_edges.mjs'
// Run from the repository root. Only the baked TGAs are used in game.
import {readFileSync} from 'node:fs'
import {createRequire} from 'node:module'
import {master as native,reference} from './action_studio.mjs'
import {over,randomStream,raster,pixels,pasteCell} from './pipeline/atlas.mjs'
import {connectSnow,fringe,rimFrost} from './ice_contact.mjs'
import {balanceSnow,winterCompiler} from './winter_layers.mjs'
import {railSnow,cornice} from './rail_snow.mjs'
import {stamp,rimAt} from './player_flurries.mjs'

const dir='docs/art/ImmersiveButtons/',out='Skycoat_Palettes/Media/Immersive/Buttons'
const master=JSON.parse(readFileSync(dir+'master.json'))
const {slot,variants,ornaments,motion,strips}=master
const {frames,seconds}=motion
const brush=JSON.parse(readFileSync('dev/particle_brushes.json')).flake
const {abs,min,max,sin,cos,hypot,floor,round}=Math
const clip=t=>max(0,min(1,t))
const smooth=t=>clip(t)**2*(3-2*clip(t))
const bank=(x,c,r,h)=>h*clip(1-((x-c)/r)**2)**1.55
const guards=Object.values(slot.protected)
const inside=(x,y,[l,t,r,b])=>x>=l&&x<=r&&y>=t&&y<=b
const fit=process.argv.includes('--fit')
if(fit) reference(master.reference)
const tiles=new Map()
const {source,exportMaterial,save,plane}=winterCompiler({
    dir,out,fit,master,points,fitPlanes,
    derivedTiles(id,image){if(id.startsWith('Button')||process.argv.includes('--proof')) tiles.set(id,image)}
})
const powder=railSnow(source)

function excluded(x,y,spec) {
    if(!spec.cap) return guards.some(rect=>inside(x,y,rect))
    const u=spec.right?154-x:x
    if(spec.cap.wyvern) return Object.values(spec.cap.protectedUI).some(rect=>inside(x,y,rect))
    return (u>=105 && y>=15) || u>=139
}
function points(image,spec,visit) {
    const [,,w,h]=spec.box
    pixels(image,(i,j,k)=>{
        const x=(i+.5)*w/image.width,y=(j+.5)*h/image.height
        visit(x,y,k,0,excluded(x,y,spec),!i||!j||i===image.width-1||j===image.height-1)
    })
}

// Leave the whole keybind lane, count and macro label free. Feather up to
// these boundaries to avoid a hard cut across the hanging tips.
function ease(x,y) {
    let edge=smooth((min(x,y,45-x,45-y)-.22)*2.1)
    edge*=smooth((min(x,45-x)+min(y,45-y)-2.4)/1.7)
    for(const [l,t,r,b] of guards) edge*=smooth(max(l-x,x-r,t-y,y-b)/1.04)
    return edge
}
function slotBrush({seed,ridges,tips,drift,left:west,right:east,glaze}) {
    const crest=x=>3.04+ridges.reduce((v,p)=>v+bank(x,...p),0)
        +3.15*cornice(2.2*x+seed)+.14*sin(2.05*x)
    const needles=fringe(crest,[[4,6,.96],[7,2,.75],[41,4,.65]],tips,{deep:true})
    return (buf,k,x,y,g)=>{
        const t=crest(x),left=x<22.5,d=min(x,45-x),wave=sin(y*.42+seed*.1)
        const edge=ease(x,y)
        if(!edge) return 1
        let delay=1
        if(d<10) {
            const c=max(bank(y,6,16,1),bank(y,left?21:24,10,.89),bank(y,42,12,1))
            const ridge=abs(d-1.6-.42*wave)
            const frost=.48+.22*sin(1.48*y+1.9*d)+.35*(g-.5)
            const [r,green,b,a]=rimFrost(y+seed,d,ridge*.72,c,frost)
            // Facets thicken around shoulders. Keep breaks in the glaze.
            const opacity=clip(a*.95)*edge
            if(opacity) {
                over(buf,k,r,green,b,opacity)
                delay=min(delay,.17+.112*ridge+.23*(1-c))
            }
            // Side banks slide down and curl inwards in broad folds. Their
            // blue undersides catch the thinner, brighter facets below.
            const bend=y+.76*d+.41*sin(1.34*d)
            const fold=(left?west:east).reduce((v,p)=>v+bank(bend,...p),0)
            const waveDepth=1.36+fold*(1+.075*wave+.68*cornice(y*2+seed))
            // Round the right-facing lip away from the wide hotkey lane.
            // A rectangular cutoff here reads as a missing patch of art.
            const slope=left?1:smooth((y-14.5)/6)
            const foot=smooth((31.4-y)/5)
            const depth=y<35?1.12+(waveDepth-1.12)*slope*foot:waveDepth
            if(d<depth+1.4) {
                const ridge=clip(d/depth)
                const lip=smooth(depth+1.4-d)*(.48+.52*smooth(fold))
                const light=clip(1-ridge+.15*sin(y*.62+2.6*ridge)+.16*sin(ridge*10))
                powder(buf,k,2.7*bend+seed,light,edge*lip*(1-.18*ridge),g)
                delay=min(delay,.12+.59*ridge)
            }
        }
        needles(x,y,(u,v,a,time)=>{
            const j=4*(round(u)+round(v)*source.width)
            const opacity=a*source.bytes[j+3]/255*edge
            if(!opacity) return
            over(buf,k,source.bytes[j],source.bytes[j+1],source.bytes[j+2],opacity)
            delay=min(delay,time)
        })
        // A tapered glass face with a white sunlit seam, a blue reflected
        // edge and a translucent underside. Attach to different shoulders
        // so multiple consecutive icons do not form a repeating grille.
        for(const [cx,root,length,half] of glaze) {
            const v=(y-root)/length
            if(v<0 || v>=1) continue
            const w=half*(1-v)**.78*(1+.09*sin(y*1.7))+.13
            const u=(x-cx+.08*sin(y*.43+seed))/w
            if(abs(u)>1.45) continue
            const glitter=.071*cos(2.1*y+cx)
            const glint=clip(.31+.64*smooth(1-abs(u+.44+glitter)/.44)+.39*smooth((u-.38)*2)+.18*v)
            const alpha=edge*smooth((1.45-abs(u))*2.4)*smooth(v*6)*smooth((1-v)*12)
            if(alpha>0) {
                over(buf,k,72+183*glint,142+113*glint,198+57*glint,alpha*(.42+.54*glint))
                delay=min(delay,.34+.61*v)
            }
        }
        const lower=drift.reduce((v,p)=>v+bank(x,...p),0)+.25*sin(x*1.43)+.13*sin(3*x)
        if(lower>0 && y>44.85-lower) {
            powder(buf,k,x*3+seed,clip((45-y)/lower),edge*smooth((y-44.85+lower)*2),g)
            delay=min(delay,.38+.55*(45-y)/lower)
        }
        if(y<t+.6) {
            const v=clip((y-.4)/t)
            powder(buf,k,2.4*x+seed,1-v,edge*smooth((t+.6-y)*1.4),g)
            delay=min(delay,.03+.74*v+.06*wave)
        }
        return clip(delay)
    }
}

// Guide coordinates come from each native ornament. The ledges taper
// separately at both ends so the gaps between wing lobes remain open.
function capBrush({cap,right,seed}) {
    const ridges=cap.contacts.map((guide,i)=>{
        const start=guide[0][0],end=guide.at(-1)[0],width=end-start
        const reach=(cap.wyvern?[7.5,15,11,13,12]:[8.5,19])[i]
        const rim=x=>rimAt(guide,x)
        const thickness=x=>{
            const u=(x-start)/width,q=right?1-u:u
            const peak=1+.25*sin(14*q+(right?.91:.21))+cornice(x*2+seed)
            const feather=smooth(7*u)*smooth(6*(1-u))
            const face=i===1?smooth((.79-q)*4.35):1
            return reach*peak*feather*face
        }
        const roots=cap.wyvern?[.29,.51]:[.17,.23,.47,.59]
        const tips=i===1?roots.map((q,j)=>[start+(right?1-q:q)*width,
            j%2?1.19:1.88,j%2?10:17,.24+.07*j]):[]
        const contact=x=>rim(x)+thickness(x)*.68
        return {start,end,rim,thickness,needles:fringe(contact,[],tips,{deep:true})}
    })
    return (buf,k,x,y,g)=>{
        let delay=1
        for(const {start,end,rim,thickness,needles} of ridges) {
            if(x<start || x>end) continue
            const h=thickness(x),d=y-rim(x)
            if(h<.08 || d< -1.5) continue
            const alpha=smooth(d+1.5)*smooth((h+.5-d)*1.5)*smooth(h*.6)
            const ridge=clip(d/h)
            if(alpha) {
                powder(buf,k,1.8*x+seed,1-ridge,alpha*(.94-.49*ridge),g)
                delay=min(delay,.015+.78*ridge)
            }
            const [r,green,b,a]=rimFrost(x,y,abs(d-h),.69,g)
            if(a) {
                over(buf,k,r,green,b,a*.8*smooth(h/2))
                delay=min(delay,.38+.14*abs(d-h))
            }
            needles(x,y,(u,v,a,time)=>{
                const j=4*(round(u)+round(v)*source.width)
                over(buf,k,source.bytes[j],source.bytes[j+1],source.bytes[j+2],a*source.bytes[j+3]/255)
                delay=min(delay,time+.06)
            })
        }
        return clip(delay)
    }
}
function fitPlanes(id,spec) {
    const full=raster(spec.size),mask=raster(spec.size)
    const random=randomStream(spec.seed)
    const paint=spec.cap?capBrush(spec):slotBrush(spec)
    points(full,spec,(x,y,k,_,blocked,border)=>{
        if(blocked||border) return
        const g=random(),delay=paint(full.bytes,k,x,y,g)
        if(full.bytes[k+3]) mask.bytes.set([235*delay,235*clip(delay+.07*g),255*g,full.bytes[k+3]],k)
    })
    balanceSnow(mask)
    connectSnow(mask)
    return {full,mask}
}

// Sparse eddies hug the bevel, never the number lane. Drips swell at the
// left shoulder and accelerate into a shallow, translucent trail.
function loopCell(id,frame) {
    const tile=raster(motion.cell)
    if(id==='S01') {
        const plane={arms:.36,softness:.56,aspect:.94,wake:3.1}
        for(let i=0;i<11;i++) {
            const age=((frame+13*i)%frames)*seconds/frames
            const phase=2.3*i+age*4.2
            const x=(i%2?38.5:6.5)+2.5*sin(phase)+1.2*sin(1.7*i)
            const y=age*brush.fallSpeed
            const p={plane,phase:i*4.1,spin:1.6,radius:1.55+.33*(i%4)}
            stamp(tile,slot.box,brush,p,x,y,age,10.5*cos(phase),
                .56*smooth(y/7)*smooth((45-y)/9))
        }
    } else {
        for(const [x,root,birth] of [[4,11,0],[7,10,17],[42,17,9]]) {
            const age=((frame+frames-birth)%frames)*seconds/frames
            if(age>1.2) continue
            const fall=max(0,age-.36)
            const tip=root+54*fall*fall
            const strength=smooth(age/.36)*smooth((31-tip)/5)
            if(!strength) continue
            pixels(tile,(i,j,k)=>{
                const u=((i+.5)*45/tile.width-x),v=(j+.5)*45/tile.height-tip
                const bulb=clip(1.46-hypot(u/.98,v/(1.55+fall*2)))
                const trail=smooth((v+10)/9)*smooth(-v)*clip(1-abs(u)*1.48)
                const shine=clip(.95-abs(u+.44)-.16*abs(v-.7))
                over(tile.bytes,k,95+157*shine,163+89*shine,215+40*shine,
                    strength*(.75*bulb+.24*trail))
            })
        }
    }
    pixels(tile,(i,j,k)=>{
        const x=(i+.5)*45/tile.width,y=(j+.5)*45/tile.height
        const border=!i||!j||i===tile.width-1||j===tile.height-1
        tile.bytes[k+3]*=border?0:ease(x,y)
    })
    return tile
}

const sheet=(size,[columns,rows],cell)=>{
    const atlas=raster([size[0]*columns,size[1]*rows])
    for(let i=0;i<frames;i++) pasteCell(atlas,cell(i),columns,i)
    return atlas
}
function unpack(atlas,frame) {
    const [w,h]=motion.cell,cols=motion.book[0]
    const tile=raster(motion.cell)
    const start=(floor(frame/cols)*h*atlas.width+frame%cols*w)*4
    for(let j=0;j<h;j++) {
        const k=start+j*atlas.width*4
        atlas.bytes.copy(tile.bytes,j*w*4,k,k+w*4)
    }
    return tile
}

// Resample in premultiplied space, returning straight alpha. Whole strips
// cost one draw layer even when all twelve windows hold different frames.
function sample(src,x,y,dst,k) {
    const u=x*src.width/45-.5,v=y*src.height/45-.5
    const l=floor(u),t=floor(v)
    let r=0,g=0,b=0,a=0
    for(let j=t;j<=t+1;j++) for(let i=l;i<=l+1;i++) {
        if(i<0||j<0||i>=src.width||j>=src.height) continue
        const n=4*(i+src.width*j)
        const alpha=src.bytes[n+3]*(1-abs(i-u))*(1-abs(j-v))
        a+=alpha
        r+=src.bytes[n]*alpha
        g+=src.bytes[n+1]*alpha
        b+=src.bytes[n+2]*alpha
    }
    if(a>0) dst.set([round(r/a),round(g/a),round(b/a),round(a)],k)
}
function combine(spec,vertical,cells,animated=false) {
    const tile=raster(animated?spec.cell:spec.size)
    const [,,width,height]=spec.box
    const step=spec.pitch??47
    pixels(tile,(i,j,k)=>{
        if(!i||!j||i===tile.width-1||j===tile.height-1) return
        const u=(i+.5)*width/tile.width,v=(j+.5)*height/tile.height
        // The small menu art overlaps its neighbour by 5 UI. Use the
        // visible pitch. The keyring has its own narrower opening.
        const axis=(vertical?v:u)-(spec.start??0)
        const key=spec.keyring&&axis<0
        const n=key?0:floor(axis/step)+(spec.keyring?1:0)
        if(n<0||n>=(spec.slots??12)) return
        const x=vertical?u:key?u*45/spec.keyring:(axis%step)*45/(spec.width??45)
        const pad=spec.insetY??0
        const y=vertical?v%step:(v-pad)*45/(height-2*pad)
        if(!cells[n]||x>=45||y<0||y>=45||excluded(x,y,slot)) return
        sample(cells[n],x,y,tile.bytes,k)
    })
    return tile
}

const common={class:master.states.class,stages:master.states.stages}
for(const [id,variant] of Object.entries(variants)) exportMaterial(id,{...common,...slot,...variant})
for(const [i,id] of ornaments.ids.entries()) exportMaterial(id,{
    ...common,...ornaments,cap:native.surfaces[id],right:id.endsWith('Right'),seed:779+53*i
})
for(const id of ['S01','R04']) {
    const name='Button'+id
    const atlas=plane(name,motion.cell.map((v,i)=>v*motion.book[i]),
        ()=>sheet(motion.cell,motion.book,i=>loopCell(id,i)))
    // Full strips have one outer boundary. Preserve their internal joins.
    for(let i=0;i<frames;i++) tiles.set(id+i,unpack(atlas,i))
    save(name,featherMotion(atlas,...motion.book.slice(0,2),id==='R04'?'fall':'particle'))
}
for(const dir of ['Row','Column','Menu','Bags']) {
    const spec=strips[dir],vertical=dir==='Column'
    for(const stage of new Set([...master.states.growth,...master.states.thaw])) {
        const cells=[...strips.sequence].map(key=>tiles.get('Button'+key+stage))
        save(dir+stage,combine(spec,vertical,cells))
    }
    for(const id of ['S01','R04']) {
        const atlas=sheet(spec.cell,spec.book,frame=>{
            const cells=strips.offsets.map((phase,i)=>{
                if(id==='R04'&&!strips.drips.includes(i)) return
                return tiles.get(id+((frame+phase)%frames))
            })
            return combine(spec,vertical,cells,true)
        })
        save(dir+id,featherMotion(atlas,...spec.book.slice(0,2),id==='R04'?'fall':'particle'))
    }
}

// Optional local review on the unmodified Studio reference, isolated from
// the runtime package. Sharp is only required by this preview step.
if(process.argv.includes('--proof')) {
    const sharp=createRequire(import.meta.url)('sharp')
    const {px,anchors,shot,regions}=reference(master.reference)
    const poses=[
        ['Row',regions.mainSlot1.previewPx,strips.Row],
        ['Menu',regions.microCharacter.previewPx,strips.Menu],
        ['Bags',regions.keyringIcon.previewPx,strips.Bags],
        ['Left',anchors.actioncapleft,ornaments],
        ['Right',anchors.actioncapright,ornaments]
    ]
    const crop={left:616,top:1010,width:2610,height:180}
    const base=await sharp(shot).extract(crop).png().toBuffer()
    async function overlay(id,anchor,spec,frame) {
        const {bytes,width,height}=tiles.get(id)
        const img=sharp(bytes,{raw:{width,height,channels:4}})
        if(frame!==undefined) {
            const [w,h]=spec.cell,cols=spec.book[0]
            img.extract({left:w*(frame%cols),top:h*floor(frame/cols),width:w,height:h})
        }
        const input=await img.resize(round(px*spec.box[2]),round(px*spec.box[3]),{fit:'fill'}).png().toBuffer()
        return {input,left:round(anchor.left)-crop.left,top:round(anchor.top)-crop.top}
    }
    const pose=stage=>Promise.all(poses.map(([id,a,s])=>overlay(id+stage,a,s)))
    const bake=async stage=>sharp(base).composite(await pose(stage)).png().toBuffer()
    const full=await bake('Full')
    await sharp(full).toFile(dir+'Full.png')
    const part={left:218,top:78,width:342,height:96}
    const contact=[]
    for(const [i,s] of [...master.states.growth,...master.states.thaw].entries()) {
        const input=await sharp(await bake(s)).extract(part).png().toBuffer()
        contact.push({input,left:(i%3)*part.width,top:floor(i/3)*part.height})
    }
    await sharp({create:{width:part.width*3,height:part.height*4,channels:3,background:'#191827'}})
        .composite(contact).png().toFile(dir+'Growth-Thaw.png')
    const film=[]
    for(let i=0;i<frames;i++) {
        const layers=await Promise.all(['RowS01','RowR04'].map(key=>overlay(key,poses[0][1],strips.Row,i)))
        const image=await sharp(full).composite(layers).png().toBuffer()
        film.push(await sharp(image).extract(part).removeAlpha().raw().toBuffer())
    }
    await sharp(Buffer.concat(film),{raw:{width:part.width,height:part.height*frames,pageHeight:part.height,channels:3}})
        .webp({lossless:true,loop:0,delay:seconds*1000/frames}).toFile(dir+'Motion.webp')
}
