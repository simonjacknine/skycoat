// Offline grain trajectories in UI units, y positive down. Only the baked
// textures and their FlipBook dimensions enter the game.
import {randomStream} from './pipeline/atlas.mjs'

const {abs,cos,sin,sqrt,hypot,min,max,ceil,PI}=Math
const gravity=375, friction=.36

// Piecewise motion with constant tangential acceleration on each guide.
// A particle leaves the support with its current velocity, then free-falls.
function path(x,y,speed,radius,bottom) {
    const legs=[]
    let t=0
    function slide(nextX,nextY,normal) {
        const dx=nextX-x,dy=nextY-y,d=hypot(dx,dy)
        if(!(dy>0)) throw Error('Sand guides must descend')
        const tx=dx/d,ty=dy/d
        const a=gravity*ty-friction*(normal??gravity*abs(tx))
        const endSpeed=sqrt(speed*speed+2*a*d)
        if(!endSpeed) throw Error('Grain stopped before the end of the guide')
        const dt=2*d/(speed+endSpeed)
        legs.push({x,y,tx,ty,t,until:t+dt,speed,a})
        x=nextX
        y=nextY
        t+=dt
        speed=endSpeed
        return speed
    }
    function release() {
        const last=legs.at(-1),vx=last.tx*speed,vy=last.ty*speed
        const duration=t+(sqrt(vy*vy+2*gravity*(bottom-y))-vy)/gravity
        function at(age) {
            if(age>=t) {
                const dt=age-t
                return [x+vx*dt,y+vy*dt+.5*gravity*dt*dt,vx,vy+gravity*dt]
            }
            const p=legs.find(leg=>age<leg.until)
            const dt=age-p.t,d=dt*(p.speed+.5*p.a*dt),v=p.speed+p.a*dt
            return [p.x+p.tx*d,p.y+p.ty*d,p.tx*v,p.ty*v]
        }
        return {radius,duration,releaseTime:t,at}
    }
    return {slide,release}
}

export function gravityPaths(s) {
    const bottom=s.box[1]+s.box[3]
    const tracks=[]
    for(const [width,x,y,...points] of s.slides||[]) {
        const p=path(x,y,18,width,bottom)
        for(let i=0;i<points.length;i+=2) p.slide(points[i],points[i+1])
        tracks.push(p.release())
    }
    for(const [width,start] of s.rolls||[]) {
        const [cx,cy,r]=s.arc,dir=Math.sign(start)
        let angle=abs(start)*PI/180,velocity=.26*sqrt(gravity*r)
        const p=path(cx+dir*r*sin(angle),cy-r*cos(angle),velocity,width,bottom)
        // The rim can push a grain outwards but cannot pull it around the
        // bottom. Release as soon as the normal force reaches zero.
        for(;;) {
            const normal=gravity*cos(angle)-velocity*velocity/r
            if(normal<=0) break
            angle+=PI/180
            velocity=p.slide(cx+dir*r*sin(angle),cy-r*cos(angle),normal)
        }
        tracks.push(p.release())
    }
    return tracks
}

// Separate releases for each contact. On two-track surfaces the third
// motif divides a smaller shower between the two supports.
export function shed(s,tracks,strength,time,dab,motif) {
    const rnd=randomStream(s.seed+1747+(motif||0)*7919)
    const period=s.seconds
    const exposure=period/(s.frames||16)
    const density=[.18,.45,1,.32][strength]
    const gain=[.58,.82,1,.78][strength]
    const pixel=max(s.box[2]/s.cell[0],s.box[3]/s.cell[1])
    const paired=tracks.length===2&&motif===2
    for(const [index,track] of tracks.entries()) {
        if(!s.motionOnly&&!paired&&index!==motif) continue
        const {duration,radius,at,releaseTime}=track
        // A release fits between two transparent cells. The longer vertical
        // side sheets still use their original continuous density bands.
        const pulses=s.motionOnly?ceil(period/duration):1
        const spacing=period/pulses
        const room=period-duration-exposure
        if(!s.motionOnly&&room<=0) throw Error('Spill needs a clear seam')
        const window=s.motionOnly?.36*spacing:min(.22*period,room*(paired?.22:.5))
        // Limit the supply per second, even for wide rims or long drops.
        const count=ceil(spacing*(16+9*min(radius,1.8))*(paired?.42:1))
        const start=s.motionOnly?rnd()*spacing:room*(paired?(index===0?.25:.75):.5)
        for(let i=0;i<pulses;i++) {
            const onset=i*spacing+start
            const length=window*(.72+.28*rnd())
            const drift=rnd()-.5
            for(let j=0;j<count;j++) {
                const launch=onset+(rnd()+rnd()-1)*length
                const spread=(rnd()+rnd()-1)*radius*1.35
                const kick=radius*(rnd()-.5)*13
                const size=max(.43,pixel*.45)*(.76+.64*rnd())
                const light=rnd(),brightness=(.46+.47*light)*gain
                if(rnd()>density) continue
                const dt=time*period-launch
                const age=s.motionOnly?(dt+2*period)%period:dt
                if(age<0||age>=duration) continue
                const [x,y,vx,vy]=at(age)
                const u=age/duration,free=max(0,age-releaseTime)
                const lateral=spread+radius*drift*u+kick*free
                const speed=hypot(vx,vy)
                const streak=min(1.25*pixel,speed*exposure*.035)
                const alpha=brightness*min(1,u*10,(1-u)*3)
                const tx=vx/speed,ty=vy/speed
                if(j%3===0) dab(x+lateral,y,tx,ty,3*size+streak,2.7*size,alpha*.06,.55)
                dab(x+lateral,y,tx,ty,size+streak,size,alpha,.49+.5*light)
            }
        }
    }
}
