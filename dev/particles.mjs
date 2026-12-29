// Offline particle emitter. Units are UI distances and seconds, with positive
// Y down. A cubic contact path can precede the free flight of any sprite.
import {over,randomStream} from './pipeline/atlas.mjs'
import {surfaceFlurries} from './surface_flurries.mjs'

const clamp = x => Math.max(0, Math.min(1,x))
function point(path,t) {
    if (path.length===2) return path
    const a=1-t
    return [0,1].map(i=>a*a*a*path[i]+3*a*a*t*path[i+2]+3*a*t*t*path[i+4]+t*t*t*path[i+6])
}

// Rounded grains, compressed clumps and glinting angular facets use the
// same motion model. Shading is in scene space so a rotating chip catches light.
function stamp(tile,box,brush,x,y,radius,angle,alpha,expose) {
    const [left,top,w,h]=box
    const sx=tile.width/w,sy=tile.height/h
    const cx=(x-left)*sx,cy=(y-top)*sy
    const extent=radius*Math.max(expose ? 1.4 : 1,brush.aspect)+1/Math.min(sx,sy)
    const cs=Math.cos(angle),sn=Math.sin(angle)
    const {light,dark}=brush
    for (let j=Math.max(1,Math.floor(cy-extent*sy));j<Math.min(tile.height-1,cy+extent*sy);j++) {
        for (let i=Math.max(1,Math.floor(cx-extent*sx));i<Math.min(tile.width-1,cx+extent*sx);i++) {
            const dx=(i+.5-cx)/(sx*radius),dy=(j+.5-cy)/(sy*radius)
            const u=dx*cs+dy*sn,v=(dy*cs-dx*sn)/brush.aspect
            // A torn, flattened tuft with a pair of softer shoulders. The
            // local silhouette turns with the particle, the key light does not.
            const d=brush.faceted ? Math.abs(u+.23*v)+Math.abs(v)
                : brush.crumble ? Math.min(Math.hypot(u+.14,v+.18)*1.25,
                    Math.hypot(u-.61,v-.12)*1.78,Math.hypot(u+.46,v-.48)*1.96)
                : Math.hypot(u,v)
            const a=alpha*(expose && !brush.faceted && !brush.crumble
                ? Math.exp(-1.6*d*d)*clamp(2-d)
                : clamp(.5+(1-d)*Math.min(sx,sy)*radius))
            if (a<=0) continue
            const shade=brush.faceted
                ? clamp(.34+.22*cs+(u>0 ? .38 : 0)+(v<-.25 ? .36 : 0)+(d>.71 ? .55 : 0))
                : clamp(.84-.41*dy-.32*d+.14*cs)
            over(tile.bytes,(j*tile.width+i)*4,
                dark[0]+(light[0]-dark[0])*shade,dark[1]+(light[1]-dark[1])*shade,
                dark[2]+(light[2]-dark[2])*shade,a)
        }
    }
}

const shutter={ice:[.71,.21,.13,.08,.04],snow:[.51,.38,.28,.16,.09],still:[1]}

// Integrate a short shutter backwards along the actual path. Samples straddling
// the release still follow the cubic, and a falling chip retains a crisp tip.
function paint(tile,box,p,age,alpha) {
    const exposure=p.expose && p.brush.exposure
    const weights=!exposure ? shutter.still : p.brush.faceted ? shutter.ice : shutter.snow
    const step=exposure ? exposure/(weights.length-1) : 0
    for(let i=weights.length-1;i>=0;i--) {
        const time=age-i*step
        if(time<0) continue
        const travel=p.slide ? clamp(time/p.slide) : 1
        const [x,y]=point(p.path,travel*(.52+.48*travel))
        const t=Math.max(0,time-p.slide)
        const eroded=p.brush.crumble ? clamp(t/.65) : 0
        stamp(tile,box,p.brush,x+p.dx+t*p.vx,y+p.dy+t*(p.vy+.5*p.gravity*t),
            p.radius*(1-.51*eroded),p.angle+p.spin*(.23*time+t),
            alpha*weights[i]*(1-.43*eroded),exposure)
    }
}

// Compile once per atlas. Repeating sheets sample elapsed time modulo the
// period, so a particle crossing the last cell continues in the first cell.
export function particles({seed,box,emitters},brushes,period) {
    if(emitters.length===1 && emitters[0].brush==='flurry')
        return surfaceFlurries(seed,box,emitters[0],brushes.flake,period)
    const random=randomStream(seed)
    const signed=()=>2*random()-1
    // Breakup uses a separate stream so adding powder never moves a clump.
    const debris=randomStream(seed+7229)
    const list=[]
    // W02 drifting powder uses its own palette, without slide exposure.
    const burst=!period || emitters.some(e=>e.brush==='clump')
    for (const e of emitters) {
        const {path,slide=0,count,brush,at=0,duration=0,scatter=[0,0],velocity=[0,0],
            spread=[0,0],gravity=0,life,radius,spin=0,opacity=1}=e
        // S01 shares one vertical speed in UI units/second. Gusts affect X
        // only. Other brushes, including released clumps, remain ballistic.
        const fallSpeed=brushes[brush]?.fallSpeed
        if(fallSpeed && (gravity || slide || velocity[1] || spread[1]))
            throw Error('A fixed-speed brush cannot override vertical motion')
        if (!brushes[brush] || ![2,8].includes(path.length) || !Number.isInteger(count) || count<=0 ||
            !(life>slide && slide>=0 && (!period || life<=period)) || !(radius[0]>0 && radius[1]>=radius[0]))
            throw Error('Invalid emitter: '+JSON.stringify(e))
        // A group of large tufts sheds fine dust in free flight. Authored
        // single releases keep their own breakup times and density.
        const crumble=brushes[brush].crumble
        const split=e.split || (count>1 && crumble && slide+crumble.after+crumble.life<=life && crumble)
        if (split && (!brushes[split.brush] || !Number.isInteger(split.count) || split.count<1 ||
            !(split.after>0 && slide+split.after<life && split.life>0 && (!period || split.life<=period)) ||
            !(split.radius[0]>0 && split.radius[1]>=split.radius[0]) || !split.spread.every(Number.isFinite)))
            throw Error('Invalid breakup: '+JSON.stringify(split))
        for (let i=0;i<count;i++) {
            const p={brush:brushes[brush],path,slide,life,gravity,opacity,expose:burst || brush==='ice',
                birth:at+random()*duration,dx:scatter[0]*signed(),dy:scatter[1]*signed(),
                vx:velocity[0]+signed()*spread[0],vy:fallSpeed || velocity[1]+signed()*spread[1],
                radius:radius[0]+(radius[1]-radius[0])*random()**2,
                angle:spin ? random()*Math.PI : 0,spin:spin*signed()}
            list.push(p)
            if (!split || (!e.split && p.radius<1.38)) continue
            // The parent has already left the cubic rail. Evaluate its
            // ballistic position and velocity at breakup once, offline.
            const [x,y]=point(path,1),t=split.after
            const origin=[x+p.dx+t*p.vx,y+p.dy+t*(p.vy+.5*gravity*t)]
            for(let j=0;j<split.count;j++) {
                list.push({brush:brushes[split.brush],path:origin,slide:0,dx:0,dy:0,gravity,expose:true,
                    birth:p.birth+slide+t,life:split.life,opacity:opacity*(.62+.38*debris()),
                    vx:p.vx+(2*debris()-1)*split.spread[0],
                    vy:p.vy+gravity*t+(2*debris()-1)*split.spread[1],
                    radius:split.radius[0]+(split.radius[1]-split.radius[0])*debris(),
                    angle:debris()*Math.PI,spin:0})
            }
        }
    }
    return (tile,time)=>{
        for (const p of list) {
            let age=time-p.birth
            if (period) age-=period*Math.floor(age/period)
            if (age<0 || age>=p.life) continue
            const fade=clamp(10*age/p.life)*clamp(4*(1-age/p.life))
            paint(tile,box,p,age,p.opacity*fade)
        }
    }
}
