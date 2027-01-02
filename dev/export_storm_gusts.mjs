import {featherMotion} from './motion_edges.mjs'
// W02. Bake several crossing plumes into one native FlipBook per visible
// ledge. Each front is [birth, death, start distance, end distance] in 0..1.
import assert from 'node:assert/strict'
import {readFileSync,writeFileSync} from 'node:fs'
import {pixels,raster,pasteCell,over,randomStream} from './pipeline/atlas.mjs'
import {lane,allowed,windZones} from './wind_paths.mjs'
import {winterCompiler} from './winter_layers.mjs'
const dir='docs/art/StormGusts/',out='Skycoat_Palettes/Media/Gusts'
const read=file=>JSON.parse(readFileSync(dir+file))
const master=read('master.json'),base=read(master.geometry).tracks
const {book:[columns,rows,frames],variants}=master
const fit=process.argv.includes('--fit')
const {plane,save}=winterCompiler({dir,out,fit,master})
const {min,max,sin,cos,PI,exp,ceil,floor}=Math
const smooth=x=>x<=0?0:x>=1?1:x*x*(3-2*x)

function draw(id,spec,{fronts,direction},seed) {
    const {box:[left,top,w,h],cell:[cw,ch],spread,lift=0,crest}=spec
    const sx=cw/w,sy=ch/h,point=lane(spec),random=randomStream(seed)
    const length=max(cw,ch),book=raster([cw*columns,ch*rows])
    const plumes=fronts.map(([start,end,from,to],i)=>({
        start,end,from,to,
        offset:(i%2===0?1:-1)*(.6+random()*.8),
        phase:random()*PI*2,tail:.14+random()*.19,swirl:4+random()*5,
        grains:Array.from({length:Math.max(7,ceil(length/20))},()=>({
            lag:random()*.35-.09, drift:(random()-.5)*3, phase:random()*2*PI
        }))
    }))
    // A tile has a transparent gutter AND a soft falloff towards every
    // boundary. A protected disk or label stays clear even on a tight bend.
    const mask=new Float32Array(cw*ch),guards=Object.values(windZones[id]||{})
    for(let j=1;j<ch-1;j++) for(let i=1;i<cw-1;i++) {
        const x=left+(i+.5)/sx,y=top+(j+.5)/sy
        let weight=smooth(min(i,cw-i-1)/min(12,cw*.28))*smooth(min(j,ch-j-1)/min(12,ch*.28))
        for(const [a,b,c,d] of guards) {
            const distance=d===undefined ? Math.hypot(x-a,y-b)-c-2 :
                Math.hypot(max(0,a-x-1,x-c-1),max(0,b-y-1,y-d-1))
            weight*=smooth(distance/(2*spread))
        }
        mask[j*cw+i]=weight
    }
    for(let frame=1;frame<frames-1;frame++) {
        const tile=raster(spec.cell)
        const time=frame/(frames-1)
        function dab(px,py,radius,opacity,bright) {
            const x=(px-left)*sx-.5,y=(py-top)*sy-.5
            const rx=max(.58,radius*sx),ry=max(.58,radius*sy)
            for(let j=max(1,floor(y-2*ry));j<=min(ch-2,ceil(y+2*ry));j++) {
                for(let i=max(1,floor(x-2*rx));i<=min(cw-2,ceil(x+2*rx));i++) {
                    const d=((i-x)/rx)**2+((j-y)/ry)**2
                    if(d<4) over(tile.bytes,4*(j*cw+i),bright?235:168,bright?249:219,255,opacity*exp(-d))
                }
            }
        }
        for(const layer of master.layers) for(const front of plumes) {
            const {start,end,from,to,offset,phase,tail,swirl,grains}=front
            const t=(time-start)/(end-start)
            if(t<=0||t>=1) continue
            const fade=smooth(t*4.2)*smooth((1-t)*3.1)
            const head=from+(to-from)*(t+.13*sin(PI*t))
            function deposit(lag,drift,radius,opacity) {
                const f=head-lag
                if(f<=0||f>=1) return
                const [x,y,nx,ny]=point(direction===1?f:1-f)
                const u=phase+swirl*f-3*t
                // Lift the curl above the snow. On the compass, bend over
                // the north ornament before descending the other shoulder.
                const rise=crest ? crest[2]*exp(-(((f-crest[0])/crest[1])**2)) : 0
                const d=lift+rise+spread*(offset*cos(PI*t)+.98*sin(u)+.29*sin(2.4*u-2*t)+drift)
                dab(x+d*nx,y+d*ny,radius,opacity*fade*smooth(min(f,1-f)*12),layer!=='powder')
            }
            if(layer==='grains') {
                for(const grain of grains) {
                    const g=grain.phase+t*11
                    const sparkle=.5+.5*sin(g)
                    deposit(grain.lag+.018*sin(g),grain.drift+.43*cos(g),.34+.31*sparkle,.36+.57*sparkle)
                }
            } else {
                const soft=layer==='powder'
                const steps=ceil(length*tail*1.65)
                for(let j=0;j<steps;j++) {
                    const v=j/steps,envelope=sin(PI*v)**1.4
                    const curl=sin(phase+v*5+t*4)
                    if(soft) {
                        deposit(tail*v,.37*curl,spread*(.43+.39*envelope),.083*envelope)
                    } else {
                        deposit(tail*v*.87,-.37+.52*curl,.46,.32*envelope)
                        deposit(tail*(v*.68+.2),.62-.38*curl,.31,.19*envelope)
                    }
                }
            }
        }
        // Feather the composite once so several wakes cannot add up to
        // an opaque wall at the border of an otherwise protected region.
        pixels(tile,(x,y,k)=>{
            const a=Math.round(tile.bytes[k+3]*mask[y*cw+x])
            if(a) tile.bytes[k+3]=a
            else if(tile.bytes[k+3]) tile.bytes.fill(0,k,k+4)
        })
        pasteCell(book,tile,columns,frame)
    }
    return book
}

const lua=['-- Generated by dev/export_storm_gusts.mjs.','local _,palette=...','palette.stormGusts={']
for(const [id,overrides] of Object.entries(master.tracks)) {
    const spec={...base[id],...overrides}
    const {box:[x,y,w,h],cell:[cw,ch],seconds}=spec
    const names=[]
    for(const [suffix,variant] of Object.entries(variants)) {
        const name=id+'W02'+suffix
        const seed=Array.from(name).reduce((n,c)=>(n*31+c.charCodeAt(0))%2147483647,master.seed)
        const book=plane(name,[cw*columns,ch*rows],()=>draw(id,spec,variant,seed))
        let mass=0
        pixels(book,(i,j,k)=>{
            if(!book.bytes[k+3]) return
            const u=i%cw,v=j%ch,f=floor(i/cw)+columns*floor(j/ch)
            assert(f>0&&f<frames-1&&u>0&&v>0&&u<cw-1&&v<ch-1,name+' boundary')
            assert(allowed(id,x+(u+.5)*w/cw,y+(v+.5)*h/ch),name+' protected')
            mass+=book.bytes[k+3]
        })
        assert(mass>0,name)
        save(name,featherMotion(book,columns,rows,'air'))
        names.push('"'+name+'"')
    }
    lua.push('    '+id+'={x='+x+',y='+(-y)+',width='+w+',height='+h+',sheets={'+names.join(',')+
        '},loop={columns='+columns+',rows='+rows+',frames='+frames+',seconds='+seconds+',gust=true}},')
    console.log(id+' '+names.join(' '))
}
writeFileSync('Skycoat_Palettes/Blizzard/StormGusts.lua',[...lua,'}',''].join('\n'))
