// Player S01. All distances are in the measured portrait frame's UI space.
// Bake powder, drifting flakes and nearer crystals into a single FlipBook.
import {over,randomStream} from './pipeline/atlas.mjs'

const {sin,cos,hypot,atan2,exp,PI}=Math
const smooth=x=>x<=0?0:x>=1?1:x*x*(3-2*x)
export function rimAt(rim,x) {
    for(let i=1;i<rim.length;i++) {
        const [end,y]=rim[i]
        if(x>end) continue
        const [start,y0]=rim[i-1]
        return y0+(y-y0)*smooth((x-start)/(end-start))
    }
    return rim.at(-1)[1]
}

// Work in the direction of travel. The diffuse wake trails uphill. The
// rotating six lobes share a soft core and never turn into isolated specks.
export function stamp(tile,box,brush,p,x,y,age,vx,opacity) {
    const [left,top,w,h]=box
    const sx=tile.width/w,sy=tile.height/h
    const {radius:r,plane,phase,spin}=p
    const {arms,softness,wake}=plane
    const speed=hypot(vx,brush.fallSpeed)
    const dx=vx/speed,dy=brush.fallSpeed/speed
    const angle=phase+spin*age
    // The projected width and individual branches vary as a crystal rolls.
    const aspect=plane.aspect*(.84+.22*cos(2*angle))
    const lobes=arms*(.78+.22*sin(phase))
    const extent=r*(1.9+wake)
    const x0=Math.max(1,Math.floor((x-left-extent)*sx)),x1=Math.min(tile.width-1,(x-left+extent)*sx)
    const y0=Math.max(1,Math.floor((y-top-extent)*sy)),y1=Math.min(tile.height-1,(y-top+extent)*sy)
    for(let j=y0;j<y1;j++) for(let i=x0;i<x1;i++) {
        const u=(left+(i+.5)/sx-x)/r,v=(top+(j+.5)/sy-y)/r
        const along=u*dx+v*dy,across=v*dx-u*dy
        if(Math.abs(across)>2 || along>2) continue
        const length=hypot(along,across/aspect)
        const a=atan2(across/aspect,along)-angle
        const branches=cos(6*a)
        const edge=.80+lobes*(.70*branches+.32*sin(3*a+phase)+.36*cos(2*a+spin))+.08*sin(5*a+phase)
        const core=smooth(.5+(edge-length)/(2*softness))
        const powder=exp(-1.3*(along*along+across*across))
        const tail=along<0 ? smooth(-along)*exp(-4*(along/wake)**2-2*across**2) : 0
        const coverage=.67*core+.33*powder+.26*tail
        if(coverage<.001) continue
        const light=smooth(.90-.21*v-.49*length+.45*lobes*branches)
        const tone=k=>brush.dark[k]+(brush.light[k]-brush.dark[k])*light
        over(tile.bytes,(j*tile.width+i)*4,tone(0),tone(1),tone(2),opacity*coverage)
    }
}

export function playerFlurries({seed,box,loop},recipe,brush,density=5) {
    const period=loop[3],random=randomStream(seed)
    const {planes,rim,startY,fadeUI:[entrance,landing]}=recipe
    // Draw the same random parameters for every path before selecting it.
    // Flakes shared across levels must keep their exact spin, phase and sway.
    const flakes=planes.flatMap(plane=>plane.paths.map(([birth,start,drift,radius])=>({
        plane,birth,start,drift,radius,phase:random()*2*PI,spin:random()*2.6-1.3,
        sway:1.6+random()*1.8,frequency:3+random()*1.6
    })).filter((_,i)=>density===5 || recipe.firstDensity[plane.id][i]<=density))
    return (tile,time)=>{
        for(const p of flakes) {
            const age=(time-p.birth+period)%period
            const y=startY+age*brush.fallSpeed
            if(y>=box[1]+box[3]) continue
            const phase=p.phase+age*p.frequency
            const x=p.start+p.drift*age+p.sway*(sin(phase)-sin(p.phase))
            const vx=p.drift+p.sway*p.frequency*cos(phase)
            const fade=smooth((y-startY)/entrance)*smooth((rimAt(rim,x)-y)/landing)
                *smooth((x-box[0])/8)*smooth((box[0]+box[2]-x)/8)
            if(fade>0) stamp(tile,box,brush,p,x,y,age,vx,p.plane.opacity*fade)
        }
    }
}
