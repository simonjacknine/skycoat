// Compile the contact between the unit frame's separate banks in FrameTexture
// coordinates. No additional composite texture or mask is loaded by the game.
import {readFileSync} from 'node:fs'
import assert from 'node:assert/strict'
import {pixels} from './atlas.mjs'

const {min,max,round,floor,sin,cos}=Math
const clamp=x=>max(0,min(1,x))
const soft=x=>clamp(x)**2*(3-2*clamp(x))
const media='Skycoat_Palettes/Media/'

// A pixel from the already packed bank is the reference even if the TGA
// exporter and the inner layers use different raster sizes or UI offsets.
function alphaAt(path,[l,t,w,h]) {
    const bytes=readFileSync(media+path+'.tga')
    const width=bytes.readUInt16LE(12),height=bytes.readUInt16LE(14)
    assert(bytes[2]===2 && bytes[16]===32 && bytes[17]===40 && bytes.length===18+width*height*4)
    return (x,y)=>{
        const i=floor((x-l)*width/w),j=floor((y-t)*height/h)
        if(i<0||i>=width||j<0||j>=height) return 0
        return bytes[21+4*(i+j*width)]/255
    }
}

// Read the lower envelope of each crown and how much snow rests on it.
// Shared artwork follows the common contact. A wind gap has its own bank.
export function crownContact(key,config,variants) {
    const profiles=variants.map(id=>{
        const path=key==='player'?'PlayerFrame/PlayerFrameS02'+id+'Full':
            'Target/PortraitOnC60/S02Full'+(id==='V01'?'':id)
        return alphaAt(path,config.coverBox)
    })
    const columns=[]
    const [left,top,width]=config.coverBox
    for(let i=0;i<width*4;i++) {
        const x=left+(i+.5)/4
        let support=1,total=0,base=0
        for(const sample of profiles) {
            let depth=0,edge=top
            for(let y=top+.125;y<17;y+=.25) {
                const a=sample(x,y)
                if(a>.2) edge=y
                depth+=a*.25
            }
            support=min(support,soft(depth/1.5))
            total+=depth
            base+=edge
        }
        columns.push({support,depth:total/profiles.length,base:base/profiles.length})
    }
    return x=>columns[max(0,min(columns.length-1,floor((x-left)*4)))]
}

// One grain field across all material rasters. Keep the fine grain fixed
// when an artist changes a neighbouring bank or redraws its growth mask.
export function snowGrain(x,y) {
    return .5+.21*sin(2.2*x+1.4*y)+.16*cos(4.4*y-1.6*x)+.13*sin(3.1*x-2.7*y)
}

// S03 supplies the soft underside of the crown, never a second white crest.
export function seatPocket(b,k,y,column,grain) {
    const d=y-column.base
    const a=soft((d+1.85+grain*.45)/2.3)
    const shade=soft((d+.8)/3)
    b[k+3]=round(b[k+3]*a*(.80+.13*grain))
    b[k]=round(b[k]*(.94-.22*shade))
    b[k+1]=round(b[k+1]*(.96-.13*shade))
    b[k+2]=round(b[k+2]*(1-.045*shade))
}

// Each lip pose spans several possible outer poses. Require support already
// at the smallest mass in that interval, including on a held refrozen bank.
// The lower ledges and portrait have their own metal supports.
export function lipSteps(profile,stages,variants=profile.contact.variants) {
    const {key,contact,box:[left,top,w,h]}=profile
    const [l,r,rail]=profile.rails[0]
    return (image,mask,p,thaw)=>{
        snowStep(image,mask,p,thaw)
        const n=1+floor((round(p*stages)-1)*contact.stages/stages)
        const banks=variants.map(id=>{
            const suffix=String(n).padStart(2,'0')
            // Both lip directions must fit the smaller wet bank: the snow
            // can refreeze while the outer pose is still in its thaw bin.
            const path=key==='player'?'PlayerFrame/Surface/S02'+id+'R05Thaw'+suffix:
                'Target/PortraitOnC60/R05Thaw'+n+(id==='V01'?'':id)
            return alphaAt(path,contact.coverBox)
        })
        for(let i=0;i<image.width;i++) {
            const x=left+(i+.5)*w/image.width
            if(x<l || x>r) continue
            // The lip has fewer texels than the snow above it. Measure the
            // whole footprint so an isolated fleck cannot carry a white ledge.
            const half=.5*w/image.width
            let support=soft(p*1.35)
            for(const sample of banks) for(const offset of [-half,0,half]) {
                let depth=0
                for(let y=contact.coverBox[1];y<rail+3;y+=.25) depth+=.25*sample(x+offset,y)
                support=min(support,soft(depth/1.05))
            }
            if(support===1) continue
            for(let j=0;j<image.height;j++) {
                const y=top+(j+.5)*h/image.height
                if(y>rail+10) break
                const k=4*(i+j*image.width)+3
                image.bytes[k]=round(image.bytes[k]*support)
            }
        }
    }
}

// Only thin additional layers go through this curve. Their phase durations
// differ, so use the same local order of deposition in both directions. The
// lower the remaining mass, the more the wet mask exposes the supporting ice.
export function snowStep(image,mask,p,thaw,cap=false) {
    const b=image.bytes,m=mask.bytes
    const wet=thaw?(1-p)**3:0
    const end=thaw?soft((.325-p)/.21):0
    pixels(image,(_,__,k)=>{
        if(!b[k+3]) return
        const delay=m[k]/255
        const pore=max(0,m[k+1]-m[k])/255
        const progress=p-delay-pore*wet*.30
        const coverage=cap?clamp(progress*8+.19):clamp(progress*5+.32)
        const damp=wet*(.65+.35*m[k+2]/255)
        // Let the porous edge wash out first, leaving a few denser cores.
        const erosion=end*(.34+.42*(1-coverage))
        b[k+3]=round(b[k+3]*coverage*(1-.085*damp-erosion))
        b[k]=round(b[k]*(1-.28*damp))
        b[k+1]=round(b[k+1]*(1-.12*damp))
        b[k+2]=round(b[k+2]*(1-.035*damp))
    })
}

// Keep the socket and the painted taper fixed as a frozen surface becomes
// glossy. Restrict additional recession to the melt side of each growth
// threshold. The last, short remnant loses opacity before it disappears.
export function iceStep(image,mask,p,thaw,player=false) {
    const b=image.bytes,m=mask.bytes
    const wet=thaw?(1-p)**2:0
    const end=thaw?soft((.27-p)/.16):0
    pixels(image,(_,__,k)=>{
        if(!b[k+3]) return
        const delay=m[k]/255
        const retreat=max(0,m[k+1]/255-delay)*(.23*wet+.48*end)
        const d=p-delay-retreat
        const coverage=player?clamp(d*11):clamp(d*8+.19)
        const sheen=wet*(.55+.45*m[k+2]/255)
        b[k+3]=round(b[k+3]*coverage*(1-.09*sheen-.59*end))
        b[k]=floor(b[k]*(1-.20*sheen))
        b[k+1]=floor(b[k+1]*(1-.065*sheen))
    })
}
