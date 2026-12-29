// Offline straight-alpha water. s follows a rim, v points into the metal.
// The same contact field is sampled for all four stages, including drying.
const {abs, sin, cos, exp, hypot, floor, max, min}=Math
const smooth=t=>t<=0?0:t>=1?1:t*t*(3-2*t)
const bell=t=>exp(-t*t)
const noise=i=>.5+.5*sin(i*39.71+sin(i*1.713)*15.13)

// A transparent dark core refracts the underlying UI. Only a small part
// of the surface reflects the sky, with a second glint on the lower lip.
function waterBead(u,v){
    const r=hypot(u,v)
    if(r>=1.12) return [0,0,0,0]
    const light=bell((r-.68)/.31)*smooth((-u*.63-v-.12)*2.45)
        +.92*bell((r-.77)/.25)*smooth((v+.48*u-.25)*2.7)
    const sky=bell((v+.33)/.49)*.38
    const a=min(1,1.3*light+sky*(1-light))
    return [12+232*a,27+224*a,38+217*a,smooth((1.12-r)/.29)*(.49+.43*max(a,r*.78))]
}

export function wetGlass(s,v,mass,seed=0,pool=true){
    if(v<=-1.35 || v>=1.6 || mass<=0) return [0,0,0,0]
    const x=s+seed*3.71
    const wave=.44*sin(.237*x)+.33*cos(.534*x)+.23*sin(.983*x)
    const wet=smooth(1.17*mass+.63*wave-.15)
    const thickness=(.46+.47*mass)*(.9+.31*wave)
    const z=(v-.19-.14*sin(.41*x))/thickness
    const glint=smooth(.42+.68*cos(.62*x)+.36*sin(1.33*x))
    const shine=glint*bell((z+.63)/.32)+.53*(1-glint)*bell((z-.53)/.29)
    const film=wet*smooth((1.27-abs(z))/.51)*(.43+.41*shine)

    // A wet flank has a reflection, never a permanent drop. Leave room
    // for the moving specular highlights when runoff is playing.
    if(!pool){
        const trace=(.18+.08*mass)*smooth((.68-abs(v))/.43)
        return [13+221*shine,31+213*shine,43+211*shine,max(film*.82,trace)]
    }

    // Break the edge up into fixed groups of lenses. A few keep holding
    // water while neighbouring patches dry. No re-seeding between stages.
    const i=floor(x/9)
    const dx=x-(i+.27+.46*noise(i))*9
    const size=noise(i+52)
    const radius=(.59+.65*size)*(.48+.52*mass)
    const dy=v-.12-.27*sin(4.87*i)
    const [r,g,b,a]=waterBead(dx/(radius*(1.08+.46*wet)),dy/radius)
    const bead=a*smooth(1.65*mass+.96*size-.65)
    const under=film*(1-bead),alpha=under+bead
    if(!alpha) return [0,0,0,0]
    return [((13+221*shine)*under+r*bead)/alpha,
        ((31+213*shine)*under+g*bead)/alpha,
        ((43+211*shine)*under+b*bead)/alpha,alpha]
}

// Coordinates in the centre of a button. Travel is measured along one
// side from twelve to six. A zero straight length gives a true circle.
export function buttonRim({size,inset,corner,release}){
    const r=size/2-inset, flat=r-corner, turn=corner*Math.PI/2
    const quarter=2*flat+turn
    if(flat<0 || corner<=0 || release.length!==paths.length ||
        release.some(d=>!d || abs(d)>=quarter)) throw Error('Invalid water rim')
    function point(s,side){
        const d=min(s,2*quarter-s),bottom=s>quarter?1:-1
        if(d<flat) return [side*d,bottom*r]
        if(d>flat+turn) return [side*r,bottom*(quarter-d)]
        const theta=(d-flat)/corner
        return [side*(flat+corner*sin(theta)),bottom*(flat+corner*cos(theta))]
    }
    function local(x,y){
        const u=abs(x)-flat,v=abs(y)-flat
        const depth=corner-(hypot(max(0,u),max(0,v))+min(0,max(u,v)))
        const d=u<=0?abs(x):v<=0?quarter-abs(y):flat+corner*Math.atan2(u,v)
        const s=y>0?2*quarter-d:d
        return [x<0?-s:s,depth]
    }
    // Signed distances from six o'clock, one per native take.
    function outlet(take){
        const d=release[take-1]
        const end=2*quarter-abs(d)
        return {end,at:s=>point(end*s,Math.sign(d))}
    }
    return {local,outlet}
}

// Integrate in premultiplied space, then store straight alpha. This keeps
// the glints stable even on the short, eight-texel XP strips.
function sampleFilm(tile,[left,top,w,h],sample){
    const {width,height,bytes}=tile
    for(let j=1;j<height-1;j++) for(let i=1;i<width-1;i++){
        let r=0,g=0,b=0,a=0
        for(const dx of [.25,.75]) for(const dy of [.25,.75]){
            const color=sample(left+(i+dx)*w/width,top+(j+dy)*h/height)
            if(!color) continue
            r+=color[0]*color[3];g+=color[1]*color[3];b+=color[2]*color[3];a+=color[3]
        }
        if(a<.008) continue
        const k=4*(j*width+i)
        bytes[k]=Math.round(r/a);bytes[k+1]=Math.round(g/a);bytes[k+2]=Math.round(b/a)
        bytes[k+3]=Math.round(255*a/4)
    }
}

// Leave a lens at each release point even when the rest is drying.
function contact(s,v,mass,seed,d,volume=1){
    const film=wetGlass(s,v,mass,seed)
    if(abs(d)>2) return film
    const a=(.5+.62*mass)*volume
    const bead=waterBead(d/(1.31*a),v/a)
    bead[3]*=(.48+.52*mass)*volume
    return bead[3]>film[3]?bead:film
}

export function waterFilm(tile,spec,mass,seed,drops){
    if(spec.rim){
        const rim=buttonRim(spec.rim)
        sampleFilm(tile,spec.box,(x,y)=>{
            const [s,v]=rim.local(x,y)
            if(v< -1.35 || v>1.6) return
            return wetGlass(s,v,mass,seed,false)
        })
        return
    }
    // Sample each ledge independently. Never bridge the gaps between
    // buttons, or stretch one rail's wet pattern over its neighbours.
    const rails=spec.rails.map(([left,y,right],i)=>({
        left,y,right,offset:seed+17*i,
        outlets:drops.filter(([x,v])=>x>=left && x<=right && abs(v-y)<=2.6)
    }))
    sampleFilm(tile,spec.box,(x,y)=>{
        const rail=rails.find(t=>x>=t.left && x<=t.right && abs(y-t.y)<1.6)
        if(!rail) return
        const {left,right,offset,outlets}=rail
        const outlet=outlets.find(([u])=>abs(u-x)<2)
        // Water pools unevenly on long ledges. Vary the width of the
        // lenses and avoid a row of equally bright beads at every drain.
        const u=x-left
        const s=u*.68+1.9*sin(u*.174+offset)+.46*cos(u*.49)
        const volume=outlet ? .57+.43*noise(outlet[0]+offset) : 1
        const color=contact(s,y-rail.y,mass,offset,outlet?x-outlet[0]:Infinity,volume)
        const mist=.57+.43*smooth(.55+.55*sin(.086*u+offset)+.3*cos(.33*u))
        color[3]*=mist*smooth(min(u,right-x)/1.3)
        return color
    })
}

// One clock for delivery, accumulation and release. A small second bead
// catches up to the first one. The wake retracts before the neck breaks.
// The point function supplies the position on the measured contour.
export function shedDrop({line,bead},point,t,radius,fall,arrival,release,feed){
    if(t<=0 || t>=1) return
    const u=min(1,t/arrival),s=u*(.55+.45*u)
    const fill=smooth((t-arrival)/(release-arrival))
    const air=max(0,(t-release)/(1-release))
    const life=smooth(t/.11)*smooth((1-t)/.108)
    const [x,y]=point(s)
    const trail=life*(1-fill)
    if(trail>0){
        let [a,b]=[x,y]
        for(let i=1;i<=6;i++){
            const [c,d]=point(max(0,s-i*feed/6))
            const alpha=(1-i/7)*trail
            line(a,b,c,d,.78,[20,53,75],.51*alpha)
            line(a-.25,b,c-.25,d,.32,[204,237,251],.91*alpha)
            a=c;b=d
        }
        const tail=max(0,s-feed*(1-fill))
        bead(...point(tail),radius*.49,.22,smooth(tail*5)*trail)
    }
    const r=radius*(.48+.21*u+.31*fill)
    const dy=radius*.75*fill+fall*air*air
    const neck=fill*(1-smooth(air*3.4))
    if(neck>0){
        line(x,y,x,y+dy,r*.5*neck,[76,142,177],.92*neck)
        line(x-.26,y,x-.26,y+dy,.35,[230,249,255],neck)
    }
    bead(x,y+dy,r,.15+.42*neck+.36*air,life)
}

// Different approach lengths and pooling times on the two sides. The
// native motion stream selects a take per pass, never per rendered frame.
const paths=[
    // lead, start, arrival, release, size
    [.02,.10,.46,.66,1   ],
    [.14,.28,.34,.63,.88 ],
    [.08,.19,.41,.69,.95 ],
    [.01,.07,.50,.71,.99 ],
    [.18,.32,.35,.57,.84 ],
    [.05,.22,.38,.59,.93 ],
]

export function buttonRunoff(pen,shape,t,take){
    const {end,at}=buttonRim(shape).outlet(take)
    const [lead,start,arrival,release,size]=paths[take-1]
    const age=(t-lead)/(1-lead)
    // Prime the lower lip with a little water. Merge it with the moving
    // bead as it arrives, leaving no bright spot once the drop has fallen.
    const pool=smooth((age/arrival-.65)/.35)*smooth((arrival+.08-age)/.13)
    if(pool>0) pen.bead(...at(1),shape.radius*.6*size,.08,pool)
    shedDrop(pen,s=>at(start+(1-start)*s),age,shape.radius*size,shape.fall,
        arrival,release,min(.34,8/(end*(1-start))))
}
