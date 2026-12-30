// Offline only. Keep the fine variation of the painted snow in the colour
// channels, without letting individual grains decide the height of a drift.
import {copy,pixels,raster} from './pipeline/atlas.mjs'
import {lipDelayLimit} from './snow_lip.mjs'

const {ceil,exp,floor,max,min,round}=Math
const clamp=x=>max(0,min(1,x))
const kernel=sigma=>Array.from({length:ceil(3*sigma)+1},(_,i)=>exp(-.5*(i/sigma)**2))
const tint=[.48,.22,.05]

// A ledge has a single, measured contact. Average the mass along it in UI
// units, then sample the whole painted fold from its foot to its highlight.
// The same positive weights in every pose keep the coverage monotone.
export function ledgeSnow(source,mask,{box,ledge}) {
    const {width:w,height:h,bytes:b}=source
    const base=h*(1-(ledge.inset||0)/box[3])
    const weights=kernel(ledge.sigma*w/box[2])
    const total=weights.reduce((sum,v)=>sum+2*v,0)-1
    const depth=new Float64Array(w)
    pixels(source,(x,y,k)=>{depth[x]+=b[k+3]/255})
    // At an end stop the kernel still sees its full neighbours. Bring that
    // residual height down to the bevel instead of cutting it off vertically.
    const taper=new Float64Array(w)
    let span=0
    for(let x=0;x<w;x++) taper[x]=span=depth[x]?span+1:0
    span=0
    for(let x=w-1;x>=0;x--) {
        span=depth[x]?span+1:0
        const t=clamp(min(span,taper[x])/(weights.length*.66))
        taper[x]=t*(2-t)
    }
    return (p,thaw)=>{
        const mass=new Float64Array(w)
        pixels(source,(x,y,k)=>{
            const delay=mask.bytes[k+(thaw?1:0)]/255
            const local=p===1?1:clamp((p-delay)*8+.19)
            mass[x]+=b[k+3]/255*(.55*p+.45*local)
        })
        const out=raster([w,h])
        for(let x=0;x<w;x++) {
            if(!depth[x]) continue
            let sum=0
            for(let i=max(0,x-weights.length+1);i<min(w,x+weights.length);i++)
                sum+=mass[i]*weights[Math.abs(i-x)]
            const height=min(base-1.5,sum/total*taper[x])
            const fade=clamp(depth[x]/1.25)
            for(let y=1;y<base;y++) {
                const d=base-y-.5
                const a=min(height,clamp(.5+(height-d)/1.4))*clamp(d+.5)*fade
                if(!a) continue
                const v=max(0,min(h-1,base-.5-clamp(d/height)*depth[x]))
                const row=floor(v),i=4*(row*w+x),j=4*(min(row+1,h-1)*w+x)
                const lo=b[i+3]*(1-v+row),hi=b[j+3]*(v-row)
                const k=4*(y*w+x)
                const wet=thaw?(1-p)*(.72+.16*mask.bytes[k+2]/255):0
                for(let c=0;c<3;c++) {
                    const tone=lo+hi?(lo*b[i+c]+hi*b[j+c])/(lo+hi):245
                    out.bytes[k+c]=round(tone*(1-wet*tint[c]))
                }
                out.bytes[k+3]=round(255*a*(thaw?1-.30*(1-p):1))
            }
        }
        return out
    }
}

// Upper portrait and compass banks: the mask measures distance from the
// frame. Using that distance alone cuts a level shelf across tall folds.
// Follow the local crown as it rises, retaining the original thaw offset.
// Only trim the exposed top. Do not extend into a gap or move the S04 lip.
export function roundCrown(painted,mask,box,cut,{rail,ring}) {
    const full=copy(painted)
    const {width:w,height:h,bytes:b}=full
    const m=mask.bytes,weights=kernel(2.8*w/box[2])
    const top=new Float64Array(w).fill(h),base=new Float64Array(w)
    pixels(full,(x,y,k)=>{
        if(b[k+3]<64) return
        top[x]=min(top[x],y+1-b[k+3]/255)
        base[x]=y+b[k+3]/255
    })
    for(let x=0;x<w;x++) {
        if(base[x]-top[x]<3) continue
        let sum=0,mass=0
        for(const side of [-1,1]) for(let d=0;d<weights.length;d++) {
            const i=x+side*d
            if(!base[i] || Math.abs(top[i]-top[x])>weights.length) break
            const a=weights[d]*(d?1:.5)
            sum+=top[i]*a
            mass+=a
        }
        const crest=max(top[x],sum/mass)
        const depth=base[x]-crest
        if(depth<2) continue
        // The lower edge at the rolled end and the sides of a portrait is
        // not a floor. Keep those folds growing from the original contact.
        const u=box[0]+(x+.5)*box[2]/w
        const flat=rail?clamp(min(u-rail.left-2,rail.right-u)/7):0
        const arc=clamp((.88-Math.abs(u-ring.center[0])/ring.contact)/.27)
        const facing=max(flat,arc)
        const blend=.68*clamp((depth-3)/10)*facing
        for(let y=0;y<base[x];y++) {
            const k=4*(x+y*w)
            if(!b[k+3] || cut.bytes[k]) continue
            const edge=clamp(.5+(y+.5-crest)/1.8)
            b[k+3]=min(b[k+3],round(255*(1-facing*(1-edge))))
            const delay=255*clamp((base[x]-y-.5)/depth)*.94
            const shift=round((delay-m[k])*blend)
            m[k]+=shift
            m[k+1]=max(0,min(255,m[k+1]+shift))
        }
    }
    return full
}

// Corners, rings, lips and crests with multiple supports cannot be filled
// column by column. Fit a local plane to the two delay channels instead.
// Unlike a blur this preserves a linear ramp even at the edge of the mask.
// Never enlarge the footprint or move an authored release seam.
export function smoothSnowMask(mask,box,cut) {
    const {width:w,height:h,bytes:b}=mask
    const input=Buffer.from(b)
    // On a thin vertical trim the contact spine is only a few texels
    // wide. Filter along it, without washing across both sides.
    const vertical=box[3]>4*box[2]
    const wx=kernel(vertical ? .85 : min(3,max(1.2,w/box[2]*1.05)))
    const wy=kernel(min(3,max(1.2,h/box[3]*(vertical?1.05:.78))))
    pixels(mask,(x,y,k)=>{
        if(!b[k+3]) return
        let s=0,u=0,v=0,uu=0,uv=0,vv=0,r=0,rx=0,ry=0,g=0,gx=0,gy=0
        for(let j=max(0,y-wy.length+1);j<min(h,y+wy.length);j++) {
            const dy=j-y
            for(let i=max(0,x-wx.length+1);i<min(w,x+wx.length);i++) {
                const q=4*(j*w+i)
                if(!input[q+3]) continue
                const dx=i-x,a=input[q+3]*wx[Math.abs(dx)]*wy[Math.abs(dy)]
                s+=a; u+=a*dx; v+=a*dy
                uu+=a*dx*dx; uv+=a*dx*dy; vv+=a*dy*dy
                const dry=a*input[q],wet=a*input[q+1]
                r+=dry; rx+=dry*dx; ry+=dry*dy
                g+=wet; gx+=wet*dx; gy+=wet*dy
            }
        }
        // A small ridge term also handles one-texel-wide painted edges.
        uu+=.025*s
        vv+=.025*s
        const det=uu*vv-uv*uv
        const a=(u*vv-v*uv)/det,d=(v*uu-u*uv)/det
        const weight=s-a*u-d*v
        // The lip can build smoothly too, but must be complete before
        // the first eligible release (same limit as the painted cut).
        const limit=cut && cut.bytes[k]?lipDelayLimit:255
        b[k]=max(0,min(limit,round((r-a*rx-d*ry)/weight)))
        // A fitted slope can overshoot a boundary. Where the artist
        // painted recession only, thaw must remain inside growth.
        const earliest=input[k+1]>=input[k]?b[k]:0
        b[k+1]=max(earliest,min(255,round((g-a*gx-d*gy)/weight)))
    })
}
