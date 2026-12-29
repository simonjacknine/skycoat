import {featherMotion} from './motion_edges.mjs'
// Run from the repository root. --fit reconstructs the paint and growth
// planes. Without it, edited PNGs are the source of truth for the deposits.
import {mkdirSync,readFileSync,writeFileSync} from 'node:fs'
import {over,pixels,randomStream,raster,pasteCell} from './pipeline/atlas.mjs'
import {winterCompiler,balanceSnow} from './winter_layers.mjs'
import {railSnow,cornice} from './rail_snow.mjs'
import {barRime,connectSnow,fringe} from './ice_contact.mjs'
import {stamp} from './player_flurries.mjs'
import {crownContact,snowGrain,lipSteps,iceStep} from './unit_snow.mjs'

const dir='docs/art/ImmersiveHUD/',out='Skycoat_Palettes/Media/Immersive/HUD'
const json=path=>JSON.parse(readFileSync(path))
const master=json(dir+'master.json')
const brush=json('dev/particle_brushes.json').flake
const {planes}=json(dir+'../PlayerFrame-Winter/particles.json').sheets.S01
const {abs,min,max,hypot,sin,cos,atan2,PI,round,sqrt}=Math
const clamp=x=>max(0,min(1,x))
const soft=x=>clamp(x)**2*(3-2*clamp(x))
const distance=(x,y,[cx,cy,r])=>hypot(x-cx,y-cy)-r
const outside=(x,y,l,t,r,b)=>soft(max(l-x,x-r,t-y,y-b)/2.3)

// All layers, including every cell of both animations, follow the same
// landmark cutouts. A soft shoulder prevents visible rectangular notches.
function exposure({key,limits},x,y) {
    if(key==='minimap') {
        const d=distance(x,y,limits.disc)
        return soft((d+39)/15)*soft((1-d)/3)*outside(x,y,...limits.north)
    }
    if(key==='tracker') return outside(x,y,26,13,235,27)*outside(x,y,260,10,280,30)
    const [cx,cy]=limits.portrait
    const [l,t,r,b]=limits.name
    const inset=key==='target'?10:0
    const [left,,right]=limits.health
    const ends=soft((min(x-left,right-x)-3)/26)
    return soft(distance(x,y,limits.level)/2)*soft((hypot(x-cx,y-cy)-16)/6)
        *outside(x,y,l+inset,t+inset*.2,r-inset,b-inset*.2)
        *(1-.79*ends*soft((y-b)/6))
}

function points(image,{box:[l,t,w,h],profile},visit) {
    pixels(image,(i,j,k)=>{
        const x=l+(i+.5)*w/image.width,y=t+(j+.5)*h/image.height
        const border=!i||!j||i===image.width-1||j===image.height-1
        const a=exposure(profile,x,y)
        visit(x,y,k,0,!a,border,a)
    })
}

const {source,exportMaterial,save}=winterCompiler({
    dir,out,points,master,fitPlanes,fit:process.argv.includes('--fit')
})
const paintSnow=railSnow(source)

function terrain(u,banks,arc) {
    let mass=0
    for(const [center,radius,depth] of banks) {
        const d=abs(u-center)
        const t=(arc?min(d,360-d):d)/radius
        mass+=depth*max(0,1-t*t)**2
    }
    return mass
}

// The shoulder follows its bevel while free ice grows downwards, including
// on steep slopes. Reuse these exact roots for the secondary melt loop.
function geometry(key,config) {
    const limits=json(dir+config.base).protected
    const ring=limits?.portrait??limits?.disc
    const arc=x=>ring[1]-sqrt(max(0,ring[2]**2-(x-ring[0])**2))
    const line=index=>{
        if(!ring) return ()=>config.rails[0][2]
        if(!config.rows||index<config.rows[0]) return arc
        return ()=>config.rails[index<config.rows[1]?0:1][2]
    }
    const needles=config.tips.map((tip,i)=>fringe(line(i),[],[tip],{deep:true}))
    const roots=config.drops.map(i=>[config.tips[i][0],line(i)(config.tips[i][0])])
    return {...config,key,limits,ring,needles,roots}
}

function fitPlanes(id,spec,motif) {
    const {profile:p,size}=spec,full=raster(size),mask=raster(size)
    const ice=spec.class==='ice',random=randomStream(p.seed)
    const contact=p.contact
    const crown=contact&&!ice&&crownContact(p.key,contact,motif?[motif.variant]:contact.variants)
    points(full,spec,(x,y,k,_,blocked,border,alpha)=>{
        if(blocked||border) return
        const grain=contact?snowGrain(x,y):random()
        let delay=1
        function bank(u,d,mass,edge) {
            if(d< -1.6||mass<.01||edge<=0) return
            const relief=cornice(u)+.045*sin(.9*u+.34*d)+.05*(grain-.5)
            const depth=mass*(1+relief)
            if(ice) {
                // Branching rime fades through the translucent underside.
                const t=barRime(full.bytes,k,u,d,depth*1.6,edge,clamp(mass/5),4*relief,grain)
                if(t) delay=min(delay,.09+.73*t)
            } else {
                const rim=soft((depth-d+1)/1.9)*soft((d+1.6)/1.9)
                const v=clamp(d/depth)
                // Continue the shadow of the rim. Only the outer bank carries
                // a full white highlight at a unit-frame contact.
                const inside=contact||p.key==='tracker'
                const ridge=clamp((inside ? .55 : .93)-.78*v+.15*sin(.43*u+3*v)+relief)
                const shadow=inside?.45+.55*soft((d+.4)/2.8):1
                paintSnow(full.bytes,k,u,ridge,rim*shadow*edge*clamp(mass/2.5)*(.96-.37*v),grain)
                if(rim>0) delay=min(delay,.05+.78*v+.05*sin(.21*u))
            }
        }
        if(p.arc) {
            const [cx,cy,r]=p.ring
            const angle=atan2(x-cx,cy-y)
            // Put the material seam beneath the compass or level badge.
            const u=r*(p.key==='minimap'&&angle<0?angle+2*PI:angle)
            const radius=contact&&!ice?contact.radius:r
            const d=radius-hypot(x-cx,y-cy)
            // Inside of the metal only. The hanging S04 fragment is outside.
            bank(u,d,terrain(angle*180/PI,p.arc,true),contact&&!ice?soft((d+.65)/1.4):1)
        }
        for(const [l,r,t,crests,sign=1] of p.rails??[]) {
            const d=(y-t)*sign
            if(d>22) continue
            let mass=terrain(x,crests,false),edge=soft(min(x-l,r-x)/3)
            if(crown && t===p.rails[0][2]) {
                const column=crown(x)
                // V02 has no support across the wind gap. The inner fold
                // must end with the actual painted bank at every phase.
                edge*=column.support
                mass*=.63+.37*soft(column.depth/6)
            }
            bank(x+t,d,mass,edge)
        }
        const base=full.bytes[k+3]
        if(ice) for(const needle of p.needles) {
            needle(x,y,(u,v,coverage,start)=>{
                // Preserve the painted socket. Keep long, thin tips readable
                // even at the lower raster density of the status bars.
                const tip=clamp((v-694)/228)
                const j=4*(round(v)*source.width+round(622+(u-622)/(1+3*tip)))
                const a=source.bytes[j+3]*clamp(coverage)/255
                if(!a) return
                over(full.bytes,k,source.bytes[j],source.bytes[j+1],source.bytes[j+2],a)
                delay=min(delay,start)
            })
        }
        const b=full.bytes
        // The entire compass face remains legible even as new buttons arrive.
        // Use the same translucency all around, without button cutouts.
        const opacity=contact ? (ice ? .48 : .82) : p.key==='minimap' ? (ice ? .53 : .69) : (ice ? .66 : .95)
        const glass=ice ? (b[k+3]-base)*(contact ? .42 : .25) : 0
        b[k+3]=round((b[k+3]*opacity+glass)*alpha)
        if(b[k+3]) mask.bytes.set([round(242*delay),round(250*clamp(delay+.055)),round(255*grain),b[k+3]],k)
    })
    connectSnow(mask)
    balanceSnow(mask)
    return {full,mask}
}

// Plan paths by midpoint. In particular, aim spindrift at the map's outer
// annulus so it crosses the snow instead of blinking on in the middle.
function flurries({profile:p,box,loop:[,,,period]}) {
    const random=randomStream(p.seed+13)
    const paths=Array.from({length:p.flakes},(_,i)=>{
        const angle=i*2.4,r=74+random()*21
        const kind=i%3
        return {plane:planes[kind],phase:random()*2*PI,spin:random()*2.6-1.3,
            radius:1.55+kind*.65+.5*random(),birth:random()*period,
            x:p.key==='minimap'?126.5+r*cos(angle):box[0]+5+random()*(box[2]-10),
            y:p.key==='minimap'?126.5+r*sin(angle):box[1]+random()*box[3],
            drift:-12-random()*13}
    })
    return (tile,time)=>{
        for(const item of paths) {
            const age=(time-item.birth+period)%period
            const t=age-period/2,a=age*3.4+item.phase
            const x=item.x+item.drift*t+1.6*sin(a),y=item.y+t*brush.fallSpeed
            stamp(tile,box,brush,item,x,y,age,item.drift+5.44*cos(a),item.plane.opacity*soft((period/2-abs(t))/.38))
        }
    }
}

function runoff({profile:p,box,loop:[,,,period]}) {
    const random=randomStream(p.seed+44)
    const paths=p.roots.map(([x,y])=>({x,y,birth:period*random(),travel:18+random()*19,r:.83+.46*random()}))
    return (tile,time)=>{
        for(const path of paths) {
            const t=((time-path.birth+period)%period)/period
            const length=path.travel*(.05+t*(.21+.74*t))
            const fade=soft(t/.14)*soft((1-t)/.18)
            const x=path.x+.6*sin(length*.21),y=path.y+length
            const sx=tile.width/box[2],sy=tile.height/box[3]
            const cx=(x-box[0])*sx,cy=(y-box[1])*sy
            for(let j=max(1,Math.floor(cy-18*sy));j<min(tile.height-1,cy+4*sy);j++)
                for(let i=max(1,Math.floor(cx-3*sx));i<min(tile.width-1,cx+3*sx);i++) {
                    const u=(i+.5-cx)/(sx*path.r),v=(j+.5-cy)/(sy*path.r)
                    const bead=soft(1.54-hypot(u,v*.61))
                    const trail=soft(1.15-abs(u))*soft(1-v)*soft(1+v/min(15,length))
                    const shine=soft(1-hypot(u+.27,v+.44))
                    over(tile.bytes,4*(j*tile.width+i),118+137*shine,183+72*shine,231+24*shine,
                        fade*(bead*(.42+.4*shine)+.17*trail))
                }
        }
    }
}

function exportLoop(spec) {
    const {id,size,loop:[cols,rows,n,seconds],box:[l,t,w,h]}=spec
    const atlas=raster([cols*size[0],rows*size[1]])
    const draw=spec.class==='snowfall'?flurries(spec):runoff(spec)
    for(let i=0;i<n;i++) {
        const tile=raster(size)
        draw(tile,i*seconds/n)
        points(tile,spec,(x,y,k,_,blocked,border,a)=>{
            const edge=soft(min(x-l,l+w-x,y-t,t+h-y)/4)
            tile.bytes[k+3]=blocked||border?0:round(tile.bytes[k+3]*edge*a)
        })
        pasteCell(atlas,tile,cols,i)
    }
    save(id,featherMotion(atlas,cols,rows,spec.class==='meltwater'?'fall':'particle'))
}

const bindings=['-- Generated by dev/export_immersive_hud.mjs from docs/art/ImmersiveHUD/master.json.',
    'local _, palette = ...','palette.immersiveHUD = {']
for(const [key,config] of Object.entries(master.profiles)) {
    const profile=geometry(key,config)
    const prefix=key[0].toUpperCase()+key.slice(1)
    bindings.push('    '+key+' = {')
    for(const layer of [
        {id:prefix+'Fringe',class:'ice',size:config.size,stages:6},
        {id:prefix+'Lip',class:'snow',size:config.size,stages:6},
        {id:prefix+'Flakes',class:'snowfall',size:config.tile,loop:[4,8,32,2.4]},
        {id:prefix+'Streams',class:'meltwater',box:config.runoffBox??config.box,size:config.runoffTile??config.tile,loop:[4,4,16,1.32]}
    ]) {
        const spec={profile,box:config.box,...layer}
        if(config.contact && !spec.loop) spec.paintStep=layer.class==='snow'?lipSteps(profile,spec.stages):iceStep
        if(spec.loop) exportLoop(spec)
        else exportMaterial(spec.id,spec)
        const [x,y,w,h]=spec.box
        const args=['id="'+spec.id+'"','class="'+spec.class+'"','minEffect=3','x='+x,'y='+(-y),'width='+w,'height='+h]
        if(spec.class==='ice') args.push('glass=true')
        if(spec.class==='snow' && config.contact?.byCover) {
            const banks=[]
            for(const [index,variant] of Object.entries(config.contact.byCover)) {
                mkdirSync(dir+variant,{recursive:true})
                exportMaterial(spec.id,{...spec,paintStep:lipSteps(profile,spec.stages,[variant])},{variant})
                banks.push('['+index+']="'+variant+'"')
            }
            args.push('byCover={'+banks.join(',')+'}')
        }
        if(spec.loop) {
            const [columns,rows,frames,seconds]=spec.loop
            args.push('loop={columns='+columns+',rows='+rows+',frames='+frames+',seconds='+seconds+'}')
        } else args.push('stages='+spec.stages)
        bindings.push('        {'+args.join(', ')+'},')
    }
    bindings.push('    },')
}
writeFileSync('Skycoat_Palettes/Blizzard/ImmersiveHUD.lua',bindings.concat('}','').join('\n'))
