import {featherMotion} from './motion_edges.mjs'
// Sand is evaluated in the local coordinates of the Studio contact, never
// on a live frame. Coordinates and random sequences are stable across phases.
import {pixels,raster,randomStream,over} from './atlas.mjs'
import {master as action} from './action_studio.mjs'
import {shed} from './sand_gravity.mjs'
import {zones} from './wind_paths.mjs'

const {sin,cos,PI,exp,hypot,abs,min,max,round,floor}=Math
const TAU=2*PI
const sat=v=>min(1,max(0,v))
const ramp=v=>sat(v)**2*(3-2*sat(v))
const byte=v=>round(255*sat(v))
const bell=v=>exp(-v*v)

export function clearance(id,s,x,y) {
    let c=Infinity
    for(const [a,b,r,d] of s.protect||guards[id]||[]) {
        c=min(c,d===undefined?hypot(x-a,y-b)-r:hypot(max(0,a-x,x-r),max(0,b-y,y-d)))
    }
    return c
}
const guards=Object.fromEntries(Object.entries(zones).map(([id,z])=>[id,Object.values(z)]))

function locate(s,image,i,j) {
    const [u,v,w,h]=s.box
    const {width,height}=image
    const edge=min(i,j,width-i-1,height-j-1,s.splits?abs(i+.5-width/2)-.5:Infinity)
    return [u+(i+.5)*w/width,v+(j+.5)*h/height,edge]
}

// Upwind rise, short steep slip face, then a smaller lee ripple.
function dune(u,peaks,circular) {
    let h=0
    for(const [center,half,height] of peaks) {
        const d=(circular?(u-center+540)%360-180:u-center)/half
        h+=height*(bell(d<0?d*.94:d*1.56)+.19*bell((d-.84)*1.8))
    }
    return h
}

// Project vertically onto the supporting crown. A nearest-point projection
// would also coat the steep neck or the underside of a wing.
function crown(s,repose) {
    if(!s.contact) return
    const path=action.surfaces[s.contact].contacts[s.crest]
    const supports=[]
    for(let i=1;i<path.length;i++) {
        const [left,y]=path[i-1],[right,end]=path[i]
        const slope=(end-y)/(right-left)
        if(abs(slope)<=Math.tan(repose*PI/180)) supports.push({left,right,y,slope})
    }
    const a=supports[0].left,b=supports.at(-1).right,d=b-a
    const peaks=[[a+.27*d,.23*d,4.7],[a+.71*d,.17*d,6.1]]
    return (x,y,bank)=>{
        const p=supports.find(q=>q.left<=x&&x<=q.right)
        if(p) bank(x,p.y+(x-p.left)*p.slope-y,peaks,min(x-a,b-x))
    }
}

export function paint(id,s,repose) {
    const Full=raster(s.size),Mask=raster(s.size)
    const random=randomStream(s.seed),cap=crown(s,repose)
    const small=id==='Main'
    const unit=small?.34:1,softness=min(.78,s.box[3]/Full.width)
    pixels(Full,(i,j,k)=>{
        const [x,y,edge]=locate(s,Full,i,j)
        if(!edge||id==='Target'&&y>=68) return
        const guard=ramp((clearance(id,s,x,y)-.42)/(id==='Ring'&&y<40?5:.92))
        if(guard===0) return
        const grain=random()-.5, fleck=random(), light=random()
        let opacity=0, shade=0,delay=0,channel=0
        function bank(u,z,peaks,tip,circular=false) {
            if(tip<=0||z < -unit||z>16*unit) return
            const m=u*.31+s.seed
            const noise=sin(m*.33)+.67*sin(m*.87)+.3*sin(m*2.35)
            const ridge=dune(u,peaks,circular)
            const taper=ramp(tip/(small?6:4))
            const h=min(tip*.68,(ridge+unit*(1.04+.48*noise+.54*grain))*taper)
            const skirt=unit*(.52+.22*sin(m*1.7)+.18*grain)*taper
            const depth=h+skirt
            const q=(z+skirt)/max(.2,depth)
            const rim=ramp(.52+(h-z)/softness)*ramp(.68+(z+skirt)/softness)
            const binding=sat(.28+depth/(3*unit))
            const mote=fleck>.82?light*bell((z-h)/(1.65*unit))*.67:0
            const a=taper*max(rim*binding,mote, .18*bell((z-.25*h)/(h+unit)))
            if(a<=opacity) return
            opacity=a
            const rill=bell(3.9*sin(.85*u+.57*q+.43*noise))
            const drift=.65+.13*sin(.42*m)+.08*sin(.66*m+q)
            // Lit upper plane and a narrow, uninterrupted specular crest.
            const face=.19+.56*ramp((q-.04)/drift)+.19*bell((q-drift)*11)
                -.19*ramp((q-drift)*4)+.07*sin(18*q+.6*noise)
            shade=mote>rim?.54+.46*light:sat(face+.28*grain+.04*noise+.15*(light>.93))
            channel=rill*(.65+.35*sin(.75*u+.45*z))
            delay=sat(.98*abs(q-.23)+.17*light+.15*grain+.21-.029*ridge/unit-.093*noise)
        }
        for(const [a,b,y0,peaks] of s.ledges||[]) bank(x,y0-y,peaks,min(x-a,b-x))
        if(s.arc) {
            const [cx,cy,r,peaks]=s.arc
            const degrees=Math.atan2(x-cx,cy-y)*360/TAU
            const room=(repose-abs(degrees))*PI*r/180
            bank(degrees,hypot(x-cx,y-cy)-r,peaks,room,true)
        }
        if(cap) cap(x,y,bank)
        const alpha=byte(opacity*guard)
        if(!alpha) return
        Full.bytes.set([round(109+143*shade),round(66+151*shade),round(38+124*shade),alpha],k)
        Mask.bytes.set([byte(delay),byte(channel),byte(1-shade),alpha],k)
    })
    // Narrow lips and broad dunes should both get a visible first dusting.
    // Rank the shared deposition mask by alpha mass, retaining every pocket
    // and crest in the same order for dry and washed stages.
    const weights=new Float64Array(256),mask=Mask.bytes
    let mass=0
    for(let i=0;i<mask.length;i+=4) {
        weights[mask[i]]+=mask[i+3]
        mass+=mask[i+3]
    }
    if(!mass) throw Error('Empty sand contact '+id)
    let sum=0
    const rank=weights.map(weight=>{
        sum+=weight
        return byte(.048+.952*(sum-weight*.5)/mass)
    })
    for(let i=0;i<mask.length;i+=4) if(mask[i+3]) mask[i]=rank[mask[i]]
    return {Full,Mask}
}

export function stage({Full,Mask},mass,wet) {
    const result=raster([Full.width,Full.height]),ink=Full.bytes,mask=Mask.bytes
    pixels(result,(x,y,k)=>{
        if(!mask[k+3]) return
        const rill=mask[k+1]/255,lee=mask[k+2]/255
        const opacity=mask[k+3]/255*ramp((mass-.92*mask[k]/255+.075)/.155)
        const wash=wet?1-.69*rill*(1-.45*mass):1
        const a=byte(opacity*wash)
        if(!a) return
        const dark=wet?.79-.22*lee-.14*rill:1
        const glint=wet?max(0,rill-.83)*320:0
        const b=result.bytes
        for(let c=0;c<3;c++) b[k+c]=round(ink[k+c]*dark+glint)
        b[k+3]=a
    })
    return result
}

// Catmull-Rom interpolation through the authored wind knots.
function streamline([radius,...points]) {
    const n=points.length/2-1
    function axis(i,t,c) {
        const a=points[2*max(i-1,0)+c],b=points[2*i+c],d=points[2*i+2+c],e=points[2*min(i+2,n)+c]
        return b+.5*t*((d-a)+t*((2*a-5*b+4*d-e)+t*(3*(b-d)+e-a)))
    }
    function point(u) {
        const t=n*sat(u),i=min(n-1,floor(t))
        return [axis(i,t-i,0),axis(i,t-i,1)]
    }
    return u=>{
        const [x,y]=point(u),[a,b]=point(u+.001)
        const h=hypot(a-x,b-y)||1
        return [x,y,(a-x)/h,(b-y)/h,radius]
    }
}

// Anisotropic splats keep the moving powder soft even at one UI unit per
// texel. Everything here runs in the offline compiler.
function brush(id,s,tile,dropping) {
    const [width,height]=s.cell,[x0,y0,w,h]=s.box
    const sx=width/w,sy=height/h
    return function dab(x,y,tx,ty,rx,ry,alpha,shine) {
        if(alpha<.002) return
        const u=(x-x0)*sx-.5,v=(y-y0)*sy-.5
        const dx=2.2*(abs(rx*tx)+abs(ry*ty))*sx,dy=2.2*(abs(rx*ty)+abs(ry*tx))*sy
        const r=169+84*shine,g=117+107*shine,b=68+104*shine
        for(let j=max(1,floor(v-dy));j<=min(height-2,v+dy);j++) {
            for(let i=max(1,floor(u-dx));i<=min(width-2,u+dx);i++) {
                const px=(i-u)/sx,py=(j-v)/sy
                const d=((px*tx+py*ty)/rx)**2+((py*tx-px*ty)/ry)**2
                if(d>=5) continue
                let a=alpha*exp(-d)
                // Narrow streams pass close to the rim. Applying the broad
                // dust-cloud feather here would hide the entire fall.
                if(dropping) {
                    const safe=clearance(id,s,x+px,y+py)
                    a*=ramp((safe-.6)/1.8)*ramp(min(i,width-i-1)/min(5,width*.25))
                }
                over(tile.bytes,4*(i+j*width),r,g,b,a)
            }
        }
    }
}

export function grains(id,s,strength,time,tracks,motif) {
    const tile=raster(s.cell)
    shed(s,tracks,strength,time,brush(id,s,tile,true),motif)
    return featherMotion(tile,1,1)
}

export function wind(id,s,strength,time,west=false) {
    if(west) time=(1-time)%1
    const tile=raster(s.cell),[width,height]=s.cell,[,,w,h]=s.box
    const sx=width/w,sy=height/h
    const dab=brush(id,s,tile,false)
    const random=randomStream(s.seed+49)
    const power=[.21,.57,1,.91][strength]
    const gale=strength===3
    for(const path of s.winds||[]) {
        const pos=streamline(path),radius=path[0]
        let length=0
        for(let i=3;i<path.length;i+=2) length+=hypot(path[i]-path[i-2],path[i+1]-path[i-1])
        const thin=radius<1
        const freq=random()*TAU
        const curl=u=>sin(TAU*(u*2-time)+freq)+.38*sin(TAU*(u*3.4-time)+freq)
        // The dust cloud, slipstreams and particles advect along the same
        // contact. Integer phase advance closes the loop without an end hold.
        for(let strand=0;strand<8;strand++) {
            const broad=strand<2
            const offset=(random()-.5)*(broad?1.7:3.4)
            const phase=random()*TAU
            const radiusX=max(thin?1.5:3,radius*(broad?3.7:2.1))
            const radiusY=max(thin?.26:.5,radius*(broad?(gale?1.05:1.9):.13+.31*random()))
            const count=max(12,round(2.6*length/radiusX))
            for(let i=0;i<count;i++) {
                const u=(i+time)%count/count
                const [x,y,tx,ty]=pos(u)
                const spin=TAU*(u*2-time)+phase
                const weight=.52+.35*sin(spin)+.12*sin(2*spin+phase)
                const lobe=radius*(offset+.63*curl(u)+.43*sin(spin))
                const glow=power*(broad?(gale?.049:.135):.094)*ramp(9*min(u,1-u))*weight
                dab(x-lobe*ty,y+lobe*tx,tx,ty,radiusX,radiusY*(.6+weight),glow,broad?.42:.85)
            }
        }
        // The sparse tail is shared between strengths to keep the direction
        // and characteristic bands stable as the weather changes.
        for(let p=0;p<length*1.98;p++) {
            const u=(random()+time)%1
            const [x,y,tx,ty]=pos(u)
            const offset=radius*((random()+random()-1)*4.7+.66*curl(u))
            const brightness=random(),spark=random(),streak=random()<(gale?.37:.11)
            const alpha=ramp(min(u,1-u)*7)*(.08+.45*brightness)*(.4+.6*power)
            const size=max(.55/sx,.55/sy)*(.63+.55*random())
            if(spark>.3+.7*power) continue
            dab(x-ty*offset,y+tx*offset,tx,ty,size*(streak?1+3.1*power:1),size*.86,alpha,.6+.4*brightness)
        }
    }
    pixels(tile,(i,j,k)=>{
        if(!tile.bytes[k+3]) return
        const [x,y,edge]=locate(s,tile,i,j)
        const reach=id==='Tracker'?3:id==='Ring'?19:min(12,h*.2)
        const safe=ramp((clearance(id,s,x,y)-.65)/reach)
        // The last texel is a transparent filter guard. Feather in UI space
        // before it, including the two independently exposed XP half ends.
        const fx=min(i,width-i-1,s.splits?abs(i+.5-width/2)-.5:Infinity)
        const fy=min(j,height-j-1)
        const featherY=id==='Tracker'&&y>31.8?5:min(14,h*.28)
        const fade=ramp(fx/(sx*min(22,w*.18)))*ramp(max(0,fy-.5)/max(min(3,height/2-1)-.5,sy*featherY-.5))
        const a=edge?round(tile.bytes[k+3]*safe*fade):0
        if(a===0) tile.bytes.fill(0,k,k+4)
        else tile.bytes[k+3]=a
    })
    return tile
}
