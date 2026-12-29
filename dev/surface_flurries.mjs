// Offline S01. Derive flake sizes, paint and tumbling shapes from the player
// master. Short or narrow strips get softer, smaller flakes at the same speed.
import {readFileSync} from 'node:fs'
import {randomStream} from './pipeline/atlas.mjs'
import {rimAt,stamp} from './player_flurries.mjs'

const read=url=>JSON.parse(readFileSync(url))
const url=new URL('../docs/art/WinterHarmony/flurries.json',import.meta.url)
const style=read(url)
const {planes}=read(new URL(style.reference,url)).sheets.S01
const {sin,cos,min,max,PI}=Math
const smooth=x=>x<=0?0:x>=1?1:x*x*(3-2*x)

export function surfaceFlurries(seed,box,spec,brush,period) {
    const {count,side,rim,circle,opacity=1}=spec
    if(!Number.isInteger(count) || count<1 || !(period>0 && brush.fallSpeed>0))
        throw Error('Invalid S01 flurry')
    const [left,top,w,h]=box,random=randomStream(seed)
    const [wind0,wind1]=style.windUI
    const [entry,landing]=style.fadeUI
    const span=min(h,period*brush.fallSpeed)
    const scale=side?min(.74,w*.23):min(1,.50+span/52)
    const inset=min(w*.16,style.edgeFadeUI)
    const flakes=[]
    let remaining=count
    // Stratify the birth times separately in each plane. Offset the X
    // distribution so that trajectories, not just starting points, fill the lip.
    for(const [index,plane] of planes.entries()) {
        const n=index===planes.length-1 ? remaining : Math.round(count*style.density[index])
        remaining-=n
        const shift=random()
        for(let i=0;i<n;i++) {
            const sample=plane.paths[Math.floor(random()*plane.paths.length)]
            const drift=side?-.10*w:(wind0+(wind1-wind0)*random())*min(1,w/60)
            const x=left+inset+(w-2*inset)*((shift+i*.618034+random()*.15)%1)
            const life=side?min(period,1.58):span/brush.fallSpeed
            let startY=top
            if(side) startY+=random()*(h-life*brush.fallSpeed)
            if(circle) {
                const [cx,cy,r]=circle
                const y=cy-Math.sqrt(max(0,r*r-(x-cx)**2))
                startY=max(top,y-span*(.72+random()*.28))
            }
            flakes.push({plane,radius:scale*sample[3],birth:period*(i+random()*.8)/n,
                startX:x-drift*life*.42,startY,drift,life,phase:random()*2*PI,
                spin:random()*2.6-1.3,sway:side?.09*w:scale*(1.6+random()*1.8),frequency:3+random()*1.6})
        }
    }
    return (tile,time)=>{
        for(const p of flakes) {
            const age=(time-p.birth+period)%period
            if(age>=p.life) continue
            const t=p.phase+p.frequency*age
            const x=p.startX+p.drift*age+p.sway*(sin(t)-sin(p.phase))
            const vx=p.drift+p.sway*p.frequency*cos(t)
            const y=p.startY+brush.fallSpeed*age
            const endY=min(top+h,p.startY+p.life*brush.fallSpeed,rim?rimAt(rim,x):Infinity)
            const distance=circle?min(endY-y,Math.hypot(x-circle[0],y-circle[1])-circle[2]):endY-y
            const fade=smooth((y-p.startY)/min(entry,span*.3))*smooth(distance/min(landing,span*.34))
                *smooth((x-left)/inset)*smooth((left+w-x)/inset)
            if(fade<=0) continue
            // A short exposure bridges 32-cell samples while retaining a defined
            // leading edge. Both contributions go into the same atlas cell.
            const alpha=p.plane.opacity*opacity*fade
            const dt=min(age,style.shutterSeconds)
            stamp(tile,box,brush,p,x-vx*dt,y-brush.fallSpeed*dt,age-dt,vx,.34*alpha)
            stamp(tile,box,brush,p,x,y,age,vx,.82*alpha)
        }
    }
}
