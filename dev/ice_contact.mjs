// Geometry and shading are evaluated by the art exporters, never by WoW.
import {over} from './atlas.mjs'
const {abs,cos,max,min,sin,sqrt}=Math
const clamp=x=>max(0,min(1,x))

// Follow the outside envelope of the portrait and rail. Round only the
// intersection, so the two slopes meet without a vertical step.
export function lowerRim(cx,cy,radius,rail) {
    return x=>{
        const arc=cy+sqrt(max(0,radius**2-(x-cx)**2))
        return max(rail,arc)+.5*clamp(1-abs(rail-arc)/2)**2
    }
}

// Use the measured rim for the shoulder of each painted needle. Let the
// tip hang straight down even where the shoulder follows a steep curve.
export function fringe(rim,banks,needles) {
    const roots=needles.map(([x,width,length,start])=>({x,width,length,start,y:rim(x)}))
    return (x,y,paint)=>{
        const line=rim(x),d=y-line
        if(d< -2.35) return
        if(d<3) {
            let mass=0
            for(const [center,radius,weight] of banks) {
                const t=(x-center)/radius
                mass=max(mass,weight*max(0,1-t*t)**1.4)
            }
            const wave=.44*sin(.49*x)+.27*cos(1.33*x)+.21*sin(.17*x)
            const depth=.6+1.3*mass+.46*wave
            const edge=clamp((depth-abs(d-.18*wave))*1.65+.35)
            if(edge && mass) {
                paint(55+5.88*x,522+18*d+7*wave,edge*clamp(1.25*mass)*(.8+.19*wave),
                    .028+.14*abs(d)+.13*(1-mass))
            }
        }
        for(const root of roots) {
            const u=(x-root.x)/root.width
            if(abs(u)>=1.65) continue
            const local=d+(line-root.y)*clamp(d/4)
            const v=(local+1.12)/root.length
            if(v<0 || v>=1) continue
            paint(622+65*u,694+228*v,clamp((1.65-abs(u))*1.7)*clamp(v*24+.25),
                root.start+v*(.94-root.start))
        }
    }
}

// Frost tends to collect around joints. Leave stretches of the underlying
// bevel exposed, with sparse glints between the larger deposits.
export function rimFrost(x,y,distance,corner,grain) {
    const vein=.31*sin(.14*x+.13*y)+.23*cos(.32*y-.071*x)+.11*sin(.59*x-.34*y)
    const body=clamp(.17+.86*corner+vein)
    const light=clamp(.39+.32*sin(.56*x-.61*y)+.47*(grain-.4))
    const feather=clamp(1.22-distance/(.88+1.88*body+.76*grain))
    const alpha=feather*(.065+.86*body)*(.36+.48*grain+.15*light)
    return [105+145*light,162+88*light,207+48*light,alpha]
}

// Paint in edge-local coordinates so a narrow XP seam, curved gryphon and
// vertical column use the same material without scaling up the snow cover.
export function barRime(bytes,k,u,d,depth,edge,bank,wave,grain) {
    const body=clamp(.01+bank*1.08+.24*wave+.15*cos(.103*u))
    const bend=u+1.14*sin(.26*u)+1.65*sin(.071*u)
    const facet=abs(sin(.62*bend+.36*d)+.42*sin(1.59*u-.5*d))
    const peak=depth*edge*clamp(.055+body*(.64+.24*facet+.1*sin(.31*bend))+.065*wave)
    const distance=abs(d)
    const rim=clamp(.5+(peak-distance)*1.8)
    if(!rim || !body) return 0
    const ridge=clamp(distance/max(.01,peak))
    const glint=clamp(.18+.54*ridge+.17*facet+.22*(grain-.5)+.17*cos(.85*bend-.68*d))
    const cover=clamp(.085+1.26*body)*clamp(edge*4)*rim
    over(bytes,k,91+161*glint,151+101*glint,201+54*glint,
        cover*(.52+.22*glint+.16*grain))
    return ridge
}
