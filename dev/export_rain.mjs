import {featherMotion} from './motion_edges.mjs'
// Offline Skycoat water plates. All coordinates in the master are UI units,
// including the release points. The runtime sees only paths and native books.
import {mkdirSync,readFileSync,writeFileSync} from 'node:fs'
import {saveMotion} from './motion_art.mjs'
import {bbfMedia,writeBBFPalette} from './bbf_palette.mjs'
import {strike} from './rain_lightning.mjs'
import {buttonRunoff,shedDrop,waterFilm} from './water_material.mjs'
import {raster,over,pasteCell,randomStream,writeTGA} from './pipeline/atlas.mjs'

const native=JSON.parse(readFileSync('docs/art/Rain/master.json'))
const bbf=JSON.parse(readFileSync('docs/art/BetterBlizzFrames/Rain/master.json'))
const profiles={...native,...bbf}
const alternate=process.argv[2]==='--motion' && process.argv[3]
const selected=alternate ? process.argv[4] : process.argv[2]
if(selected && !Object.hasOwn(profiles,selected)) throw Error('Unknown surface '+selected)
const clamp=n=>Math.max(0,Math.min(1,n))
const light=[250,253,255],sky=[187,218,237],dark=[21,36,51],blue=[107,155,182]
const types={W01:'wind',L03:'lightning',R03:'rainfilm',R01:'rain',W02:'storm',R04:'runoff',R02:'runoff'}

// Coverage of a short capsule in anisotropic texel space. A dark inner
// contour, sky reflection and off-axis glint make water readable on both
// dark bronze and the bright sky. Never use an additive white sprite.
function brush(tile,[left,top,w,h]){
    const sx=tile.width/w,sy=tile.height/h
    function line(x,y,x1,y1,radius,color,alpha){
        if(alpha<=0) return
        const dx=x1-x,dy=y1-y,den=dx*dx+dy*dy
        const aa=.5/Math.hypot(sx,sy)+.31/Math.min(sx,sy)
        const r=radius+aa
        const x0=Math.max(1,Math.floor((Math.min(x,x1)-r-left)*sx))
        const xmax=Math.min(tile.width-1,Math.ceil((Math.max(x,x1)+r-left)*sx))
        const y0=Math.max(1,Math.floor((Math.min(y,y1)-r-top)*sy))
        const ymax=Math.min(tile.height-1,Math.ceil((Math.max(y,y1)+r-top)*sy))
        for(let j=y0;j<ymax;j++)for(let i=x0;i<xmax;i++){
            const u=left+(i+.5)/sx-x,v=top+(j+.5)/sy-y
            const t=den?clamp((u*dx+v*dy)/den):0
            const dist=Math.sqrt((u-t*dx)**2+(v-t*dy)**2)
            const cover=clamp((r-dist)/(2*aa))
            const a=alpha*cover*Math.min(1,radius/aa*1.35)
            if(a>0) over(tile.bytes,4*(j*tile.width+i),...color,a)
        }
    }
    function bead(x,y,r,stretch=0,a=1){
        const d=r*stretch
        line(x,y-d,x,y+.31*r,1.05*r,dark,.55*a)
        line(x,y-d,x,y,.96*r,sky,.58*a)
        line(x,y-d,x,y-.08*r,.65*r,dark,.61*a)
        line(x-.35*r,y-.5*r-d,x-.63*r,y-.07*r,.31*r,light,a)
        line(x-.14*r,y+.69*r,x+.46*r,y+.54*r,.32*r,light,.98*a)
        line(x+.46*r,y+.54*r,x+.68*r,y+.13*r,.21*r,sky,.93*a)
    }
    return {line,bead}
}

function contour(paths){
    let length=0
    const spans=[]
    for(const points of paths){
        for(let i=2;i<points.length;i+=2){
            const x=points[i-2],y=points[i-1],dx=points[i]-x,dy=points[i+1]-y
            const size=Math.hypot(dx,dy)
            if(!size) continue
            spans.push({x,y,dx,dy,size,from:length})
            length+=size
        }
    }
    if(!length) throw Error('Empty water contact')
    return {length,point(t){
        const p=t*length,s=spans.find(k=>k.from+k.size>=p)||spans.at(-1)
        const f=clamp((p-s.from)/s.size)
        return [s.x+f*s.dx,s.y+f*s.dy,s.dx/s.size,s.dy/s.size]
    }}
}

// Each lane runs downhill in UI coordinates. For a ring, sample the actual
// circumference (degrees from twelve o'clock) instead of a chord across it.
function lanes(flow){
    return flow.map(route=>{
        if(Array.isArray(route)){
            for(let i=3;i<route.length;i+=2)
                if(route[i]<=route[i-2]) throw Error('Water must descend')
            return contour([route])
        }
        const [cx,cy,r]=route.circle,[from,to]=route.degrees
        if(!(r>0 && Math.abs(from)<Math.abs(to) && Math.abs(to)<=180 && from*to>=0))
            throw Error('Invalid water arc')
        const angle=(to-from)*Math.PI/180
        return {length:r*Math.abs(angle),point(t){
            const a=from*Math.PI/180+t*angle
            return [cx+r*Math.sin(a),cy-r*Math.cos(a)]
        }}
    })
}

function rivulets({line,bead},paths,rand,t,solo,film){
    for(const lane of paths){
        const p=solo?t:(t+rand())%1
        const speed=.58+.32*rand(),at=p*(speed+(1-speed)*p)
        const life=clamp(p*6)*clamp((1-p)*6)
        const radius=.91+.66*rand()
        const length=Math.min(at,.38,(4+6*rand())/lane.length)
        let [x,y]=lane.point(at)
        for(let i=1;i<=4;i++){
            const [u,v]=lane.point(at-length*i/4)
            const weight=(1-i*.19)*life
            // Wet metal shows through the wake. A broken highlight and
            // a small trailing bead converge on the descending lens.
            const shine=film ? .41+.59*Math.sin(6*at+i)**2 : 1
            line(x,y,u,v,radius*.72,film?dark:blue,.56*weight)
            line(x-.29,y,u-.29,v,.41,light,.84*weight*shine)
            x=u;y=v
        }
        if(film){
            const trail=length*clamp((.77-p)*2.1)
            bead(...lane.point(at-trail).slice(0,2),radius*.59,.1,life*clamp(trail*10))
        }
        bead(...lane.point(at).slice(0,2),radius,.25+.54*p,life)
    }
}

// A rain streak approaches from the upper right. Its tip, impact and
// rebound have a common contact point. Never draw a crown on a wall.
function impacts({line,bead},edge,rand,t,wind,spec,density,stream){
    // Keep two phases on small buttons without making a light shower as
    // strong as a medium one when both round to the minimum hit count.
    const hits=spec.hits*density, count=Math.max(2,Math.round(hits))
    const weight=Math.min(1,hits/2)
    const fall=spec.fall
    for(let i=0;i<count;i++){
        const [x,y,,dy]=edge.point((i+rand())/count)
        const phase=rand(),strength=(.64+.35*rand())*weight
        const age=(t+1-(wind ? .07+phase*.75 : phase))%1
        const lean=wind?1.27+.38*rand():.21+.11*rand()
        const hit=.39+.09*rand(),travel=fall*(.8+.2*rand())
        // Draw the same complete streaks as before on interleaved clocks.
        // Consume every draw first so the two groups partition each shower.
        if(spec.streams && i%spec.streams!==stream) continue
        if(age<hit){
            const d=travel*(1-age/hit),len=travel*(.32+.24*density)
            const a=strength*clamp(age/.1)
            // Compensate for coverage lost to filtering the sparse sheets.
            const width=density<.35?1.86:density<.75?1.24:1
            const beam=(f,g,r,c,opacity)=>line(x+lean*(d+f*len),y-d-f*len,x+lean*(d+g*len),y-d-g*len,r*width,c,a*opacity)
            beam(1,0,.43,sky,.18)
            beam(.73,0,.32,light,.44)
            beam(.23,0,.36,light,.58)
        }else if(age<hit+.27){
            const p=(age-hit)/.27,fade=(1-p)**1.25*strength
            if(spec.wall || dy!==0){
                const v=y+Math.min(travel,7)*p*(.52+.48*p)
                const u=x-(wind ? .7 : .23)*Math.sin(Math.PI*p)
                line(x,y,u,v,.43,sky,.63*fade)
                bead(u,v,1.08,.56,fade)
                continue
            }
            const l=.7+3.4*p*density
            line(x-l,y+.44,x+l,y+.44,.64,dark,fade*.56)
            line(x-l,y,x+l,y,.38,light,fade)
            if(density<.35 || fall<8) continue
            for(const sign of [-1,1]){
                const u=x+(sign*5.4-(wind?10:1.2))*p
                const v=y-4*p*(1-p)*(wind?3.5:4.7)*(sign===1?1.2:.81)*density
                line(x+sign*p*2.7,y,u,v,.42,sky,fade*clamp(1.5-2*p))
                line(u,v,u+.35,v-.5,.49,light,fade)
                if(wind) line(u,v,u+9*p,v+.6,.75,sky,fade*.27)
            }
        }
    }
}

function drainage(pen,spec,rand,t,track,take){
    const {line,bead}=pen,{drops,wall,shed}=spec
    // A smaller bead gathers for less time. Keep the same outlet, wall,
    // free-fall acceleration and footprint inside the original gutter.
    const scale=take===1?1:[0,0,.84,.93,.76,.89,.97][take]
    for(const [x,y,length,shift=0,slide=0,size=1.38] of track===undefined?drops:[drops[track]]){
        const p=track===undefined?(t+rand())%1:t
        const life=clamp(p*6)*clamp((.92-p)*6)
        const flow=wall || slide
        if(flow && shed){
            // Portrait and control outlets already sit on the lower lip.
            // Side tracks use the first part of the authored descent for
            // collecting water. Keep the final fall vertical on both.
            const lip=shed==='lip'
            const slideBy=lip?0:length*(.43+.13*rand())
            const at=s=>[x+shift*s,y+slideBy*s]
            const arrive=(lip ? .14 : .34)+.09*rand()
            const release=arrive+(lip ? .25 : .17)+.08*rand()
            const r=size*scale*(lip?1.42:1.26)
            shedDrop(pen,at,p,r,length-slideBy,arrive,release,
                Math.min(.55,6/Math.max(1,slideBy)))
            continue
        }
        const q=flow?p:clamp((p-.39+.27*(1-scale))/.56)
        const f=flow?p*(.55+.45*p):q*q
        const sway=Math.sin(f*Math.PI*2)*Math.min(.63,length*.04)
        const u=x+shift*f+sway,v=y+length*f
        const r=size*scale*(.46+.76*clamp(p*2.35))
        if(flow){
            // A transient, tapering wake follows the bead. Nothing stays at
            // the start of the path even on a short, nearly vertical rim.
            let a=u,b=v
            for(let i=1;i<=4;i++){
                const k=Math.max(0,f-i*Math.min(.18,4/length))
                const c=x+shift*k+Math.sin(k*Math.PI*2)*Math.min(.63,length*.04),d=y+length*k
                const alpha=(1-i*.19)*life
                line(a,b,c,d,.89,sky,.5*alpha)
                line(a-.48,b,c-.48,d,.36,light,.88*alpha)
                line(a+.52,b,c+.52,d,.24,blue,.56*alpha)
                a=c;b=d
            }
        }else{
            // The edge feeds a pair of concave menisci. Tension narrows the
            // neck as the drop pulls free and gravity takes over.
            const neck=clamp(2.85-4.1*q)*life
            // Neighbouring lips must separate again between releases.
            let width=4.31*r
            for(const [other] of drops) if(other!==x) width=Math.min(width,.5*Math.abs(other-x)-1.75)
            width=Math.max(width,r)
            for(const sign of [-1,1]){
                let a=x+sign*width,b=y
                for(let i=1;i<=5;i++){
                    const k=i/5,w=width*(1-k)**3+r*.48*(1-q)
                    const c=x+(u-x)*k+sign*w,d=y+(v-y+r*.58)*k
                    line(a,b,c,d,.83,sky,.4*neck)
                    line(a,b,c,d,.33,light,(sign<0?.95:.64)*neck)
                    a=c;b=d
                }
            }
            if(q>.45) bead(x,y,.76,.14,life*(1-q))
        }
        bead(u,v+r*.64,r,(flow ? .38 : .14)+q*.87,life)
    }
}

// One native book carries the whole gust. Feathered strands move together
// along curved paths in air, distinct from the steeper storm rain.
function gust(tile,spec,rand,t){
    const [left,top,w,h]=spec.box
    for(const [x,y,x2,y2,bow] of spec.lanes){
        const phase=(t+rand())%1
        const envelope=Math.sin(phase*Math.PI)**2
        const centre=1.14-1.28*phase
        const broad=Math.min(1.5,Math.abs(x2-x)/110+.44)
        // Sample each curve just once per texel. Overlapping line joints
        // otherwise produce bright dashes along the thin mist.
        for(let strand=0;strand<12;strand++){
            const offset=(rand()-.5)*8*broad,reach=.17+rand()*.28
            const lead=centre+.23*(rand()-.5),twist=rand()*3.5
            const radius=strand<3 ? 5.2*broad : 1+rand()*1.11
            const r=Math.max(radius,1.35*h/tile.height)
            const color=strand<3?sky:light
            for(let i=1;i<tile.width-1;i++){
                const k=(left+(i+.5)*w/tile.width-x)/(x2-x)
                if(k<=0||k>=1||Math.abs(k-lead)>=reach) continue
                const weight=envelope*(1-((k-lead)/reach)**2)**2*Math.sin(Math.PI*k)
                const v=y+(y2-y)*k+bow*Math.sin(Math.PI*k)+offset+Math.sin(7*k+twist+t*5)*broad
                const first=Math.floor((v-r-top)*tile.height/h)
                const last=Math.ceil((v+r-top)*tile.height/h)
                for(let j=Math.max(1,first);j<Math.min(last,tile.height-1);j++){
                    const d=(top+(j+.5)*h/tile.height-v)/r
                    const alpha=(strand<3 ? .13 : .28)*radius/r*weight*clamp(1-d*d)**2
                    if(alpha>0) over(tile.bytes,4*(j*tile.width+i),...color,alpha)
                }
            }
        }
    }
}

// One fixed canvas per outlet, including every phase and one transparent
// texel of padding. Clip in source pixels, then map back to the same UI
// coordinates. This keeps independent books cheaper than full-width sheets.
function cropTrack(tiles,box){
    const {width:w,height:h}=tiles[0]
    let l=w,r=0,a=h,b=0
    for(const {bytes} of tiles) for(let j=0;j<h;j++) for(let i=0;i<w;i++){
        if(bytes[4*(j*w+i)+3]===0) continue
        l=Math.min(l,i);r=Math.max(r,i);a=Math.min(a,j);b=Math.max(b,j)
    }
    if(l>r) throw Error('Runoff track is fully masked')
    const width=2**Math.ceil(Math.log2(r-l+3)),height=2**Math.ceil(Math.log2(b-a+3))
    const x=Math.min(l-1,w-width),y=Math.min(a-1,h-height)
    const [left,top,span,depth]=box
    return {
        box:[left+x*span/w,top+y*depth/h,width*span/w,height*depth/h],
        crop:frames=>frames.map(({bytes})=>{
            const tile=raster([width,height])
            // A shifted droplet can graze V01's transparent guard. Never
            // let bilinear sampling pick it up from a neighbouring cell.
            const guard=alternate?1:0
            for(let j=guard;j<height-guard;j++){
                const src=4*((j+y)*w+x+guard)
                bytes.copy(tile.bytes,4*(j*width+guard),src,src+4*(width-2*guard))
            }
            return tile
        })
    }
}

function render(name,spec,id,index,media){
    const out=media+'Rain'
    const takes={rain:3,storm:3,runoff:6,wind:3}
    if(alternate && (types[id]!==alternate || selected && name!==selected)) return
    const [w,h]=spec.cell
    const frames=spec.frames||16
    const cols=spec.columns||Math.min(frames,Math.max(1,Math.min(2048/w,2**Math.round(Math.log2(Math.sqrt(frames*h/w))))))
    const rows=frames/cols
    const seed=Array.from(name+id).reduce((a,c)=>(a*31+c.charCodeAt(0))%2147483647,19)
    const edge=spec.rails && contour(spec.rails)
    const solo=spec.independent
    const track=solo?index:undefined
    const paths=spec.flow && lanes(solo?[spec.flow[track]]:spec.flow)
    const suffix=index?'Lane'+(index+1):''
    const root=name+(spec.tag||'')+id+suffix
    const rhythm=randomStream(seed+7919*((track??0)+1))
    // Keep some channels flowing across the loop seam, so all lanes never
    // drain together on first show. Other outlets can rest for a whole pass.
    const pulse=spec.rim ? id==='R04' : solo && id!=='R03' && track%3!==0
    const active=.67+.20*rhythm()
    const lead=(1-active-1/frames)*rhythm()
    const offset=rhythm()
    const stationary=id==='R03' && !paths
    if(stationary && !spec.rim && (spec.wall || spec.rails.some(points=>points.some((v,i)=>i%2 && v!==points[1]))))
        throw Error(name+' needs a horizontal ledge for standing water')
    let outlets=[]
    if(stationary && !spec.rim){
        const [feed,dx,dy]=spec.feed||[name,0,0]
        const source=profiles[feed].find(r=>r.effects.includes('R04'))
        if(source) outlets=source.drops.map(([x,y])=>[x-dx,y-dy])
    }
    const make=(stage,t,[w,h]=spec.cell,take=1)=>{
        const tile=raster([w,h]),pen=brush(tile,spec.box),rand=randomStream((solo?seed+7919*track:seed)+104729*(take-1))
        if(solo){
            // Same gravity and path as the original plate. Only the time
            // spent gathering water between releases varies per outlet.
            const phase=take===1?0:Math.sin(2.4*take+track)
            const age=pulse ? (t-lead*(1+.35*phase))/(active-.045*Math.abs(phase)) : (t+offset+.12*phase+(take===1?0:1))%1
            if(age<=0 || age>=1) return tile
            t=age
        }
        if(id==='L03') strike(name,pen,t,rand,spec)
        else if(id==='W01') gust(tile,spec,rand,t)
        else if(paths) rivulets(pen,paths,rand,t,solo,id==='R03')
        else if(stationary) waterFilm(tile,spec,stage,seed%997,outlets)
        else if(spec.rim) buttonRunoff(pen,spec.rim,t*frames/(frames-1),take)
        else if(id==='R01'||id==='W02') impacts(pen,edge,rand,t,id==='W02',spec,stage,index)
        else drainage(pen,spec,rand,t,track,take)
        if(spec.protect){
            const [left,top,width,height]=spec.box
            for(let j=0;j<h;j++) for(let i=0;i<w;i++){
                const x=left+(i+.5)*width/w,y=top+(j+.5)*height/h
                for(const [a,b,c,d] of spec.protect){
                    const inside=d===undefined ? Math.hypot(x-a,y-b)<c : x>=a && y>=b && x<=c && y<=d
                    if(inside) tile.bytes[4*(j*w+i)+3]=0
                }
            }
        }
        return tile
    }
    let book='',box=spec.box
    if(stationary){
        if(!selected||name===selected) for(let n=1;n<=4;n++) writeTGA(out,root+n,make(n/4,0,spec.filmCell))
    }else{
        const levels=id==='R01' && spec.density
        const variants=levels?[['Light',.18,levels[0]],['Medium',.54,levels[1]],['',1,spec.cell]]:[['',1,spec.cell]]
        if(solo||!selected||name===selected) for(const [suffix,stage,cell] of variants){
            // A paused first bind draws cell zero. Rotate the sequence as a
            // unit to start above the median coverage, retaining quiet gaps.
            const framesFor=take=>Array.from({length:frames},(_,i)=>make(stage,i/frames,cell,take))
            const primary=framesFor(1)
            const cropped=solo && cropTrack(primary,spec.box)
            if(cropped) box=cropped.box
            for(let take=alternate?2:1;take<=(alternate?takes[alternate]:1);take++){
                const source=take===1?primary:framesFor(take)
                const tiles=cropped?cropped.crop(source):source
                // Use the final extent, including variants packed against
                // V01's gutter. Keep the narrow meniscus at the release point.
                if(paths||types[id]==='runoff'){
                    for(const tile of tiles) featherMotion(tile,1,1,paths||cropped||spec.rim?'bead':'fall')
                }
                const sheet=raster([tiles[0].width*cols,tiles[0].height*rows])
                const coverage=tiles.map(({bytes})=>{
                    let mass=0
                    for(let i=3;i<bytes.length;i+=4) mass+=bytes[i]
                    return mass
                })
                const active=coverage.filter(n=>n>0).sort((a,b)=>a-b)
                if(!active.length) throw Error(root+' has no visible frames')
                const start=id==='L03'||solo||pulse ? 0 : coverage.indexOf(active[Math.floor(.6*active.length)])
                for(let i=0;i<frames;i++) pasteCell(sheet,tiles[(start+i)%frames],cols,i)
                if(id==='W01') featherMotion(sheet,cols,rows,'air')
                if(id==='R01'||id==='W02'||id==='L03') featherMotion(sheet,cols,rows)
                if(alternate) saveMotion('Rain',root+suffix,take,sheet,media)
                else if(!selected||name===selected) writeTGA(out,root+suffix,sheet)
            }
        }
        const timing=pulse?'pulse=true,':''
        book=',loop={'+timing+(levels?'byAmount=true,':'')+'columns='+cols+',rows='+rows+',frames='+frames+',seconds='+(spec.seconds||frames/12.8)+'}'
    }
    const [x,y,width,height]=box
    const tier=spec.tier||(id==='R04'?2:id==='R02'?3:1)
    // Keep straight outlets reusable on shorter ledges. The crop origin
    // varies per lane, so fitting the texture centre would move the bead.
    if(spec.ledge){
        const [left,right]=spec.ledge,[u,v]=spec.drops[track]
        if(u>=left && u<=right) book+=',outlet={x='+u+',y='+v+',at='+(u-left)/(right-left)+'}'
    }
    return '        {id="'+root+'",class="'+types[id]+'",x='+x+',y='+(-y)+',width='+width+',height='+height+',minEffect='+tier+book+'},'
}

const header='-- Generated by dev/export_rain.mjs. UI units, relative to the native top left.'
const lua=[header,'local _,palette=...','palette.rainData={']
const sibling=[header,'    palette.rainData={}']
const sharedMedia='Skycoat_Palettes/Media/'
for(const media of [sharedMedia,bbfMedia]) mkdirSync(media+'Rain',{recursive:true})
for(const [name,layers] of Object.entries(profiles)){
    const exclusive=Object.hasOwn(bbf,name)
    const output=exclusive?sibling:lua
    const media=exclusive?bbfMedia:sharedMedia
    output.push((exclusive?'    palette.rainData.':'    ')+name+'={')
    for(const spec of layers) for(const id of spec.effects){
        if(!Object.hasOwn(types,id)) throw Error(id)
        const count=spec.independent?(spec.drops||spec.flow).length:spec.streams||1
        for(let i=0;i<count;i++) output.push(render(name,spec,id,i,media))
    }
    output.push(exclusive?'    }':'    },')
}
if(!alternate){
    writeFileSync('Skycoat_Palettes/Blizzard/RainData.lua',lua.join('\n')+'\n}\n')
    writeBBFPalette('BBFRainData',sibling)
}
