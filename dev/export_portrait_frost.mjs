// I01 inside the glass. All branching, clipping and shading happen offline.
// Only --fit redraws the editable material and its growth/thaw mask.
import assert from 'node:assert/strict'
import {readFileSync,writeFileSync} from 'node:fs'
import {pixels,raster,randomStream,over} from './pipeline/atlas.mjs'
import {balanceSnow,winterCompiler} from './winter_layers.mjs'

const out='Skycoat_Palettes/Media/PortraitFrost'
const fit=process.argv.includes('--fit')
const {min,max,abs,hypot,sin,cos,floor,ceil,round,PI}=Math
const clamp=x=>max(0,min(1,x))
const smooth=x=>clamp(x)**2*(3-2*clamp(x))

// A feather grows from the bezel. Taper the spine and add pairs of short
// side branches, with much smaller needles along the strongest branches.
function ferns(spec) {
    const [left,top,w]=spec.box
    const [cx,cy,radius]=spec.aperture
    const random=randomStream(spec.seed)
    const n=spec.size[0]*3,scale=n/w
    const field=new Float32Array(n*n)
    function stroke(x,y,angle,length,width,strength) {
        const dx=cos(angle),dy=sin(angle)
        const endX=x+length*dx,endY=y+length*dy
        const reach=width+.4
        const l=max(0,floor((min(x,endX)-reach-left)*scale))
        const r=min(n,ceil((max(x,endX)+reach-left)*scale))
        const u=max(0,floor((min(y,endY)-reach-top)*scale))
        const b=min(n,ceil((max(y,endY)+reach-top)*scale))
        for(let j=u;j<b;j++) for(let i=l;i<r;i++) {
            const u=left+(i+.5)/scale-x,v=top+(j+.5)/scale-y
            const t=clamp((u*dx+v*dy)/length)
            const d=hypot(u-t*length*dx,v-t*length*dy)
            const taper=width*(.96-.82*t)
            const light=clamp((taper+.14-d)*scale*.68)*strength*(.88+.12*cos(t*19))
            field[j*n+i]=max(field[j*n+i],light)
        }
    }
    function feather(x,y,a,length,width,strength,depth) {
        stroke(x,y,a,length,width,strength)
        const count=depth===2?6:3
        const bend=.59+.29*random()
        for(let i=1;i<=count;i++) for(const side of [-1,1]) {
            const t=(i+random()*.8)/(count+1.9)
            const px=x+length*t*cos(a),py=y+length*t*sin(a)
            const turn=a+side*(bend+.24*random()-.1*t)
            const span=length*(.49-.28*t)*(.62+.48*random())
            const bright=strength*(.58+.29*random())
            if(depth>1 && span>2.2) feather(px,py,turn,span,width*.51,bright,depth-1)
            else stroke(px,py,turn,span,width*.42,bright)
        }
    }
    function root(degrees,length,tilt,weight,depth) {
        const a=degrees*PI/180
        feather(cx+(radius+.25)*cos(a),cy+(radius+.25)*sin(a),
            a+PI+tilt*PI/180,length,weight,.7+.3*random(),depth)
    }
    for(const spray of spec.sprays) root(...spray,.45,2)
    for(let i=0;i<76;i++) root(360*random(),1.6+random()**2*4.9,random()*105-52,.18,1)
    return (x,y)=>{
        let total=0
        for(let j=0;j<3;j++) for(let i=0;i<3;i++) total+=field[(y*3+j)*n+x*3+i]
        return total/9
    }
}

function points(image,spec,visit) {
    const [left,top,w,h]=spec.box
    const [cx,cy,radius]=spec.aperture
    const [hx,hy,rx,ry]=spec.clearEllipse
    const [lx,ly,lr]=spec.level
    pixels(image,(i,j,k)=>{
        const x=left+(i+.5)*w/image.width,y=top+(j+.5)*h/image.height
        const dx=x-cx,dy=y-cy,edge=radius-hypot(dx,dy)
        const clear=hypot((dx-hx)/rx,(dy-hy)/ry)-1
        const badge=hypot(x-lx,y-ly)-lr
        const blocked=edge<=0 || clear<=0 || badge<=0
        const border=!i||!j||i===image.width-1||j===image.height-1
        visit(dx,dy,k,edge,blocked,border,i,j,clear,badge)
    })
}

function material(spec,source) {
    const full=raster(spec.size),mask=raster(spec.size)
    const random=randomStream(spec.seed+842)
    const fern=ferns(spec)
    points(full,spec,(x,y,k,d,blocked,border,i,j,clear,badge)=>{
        if(blocked || border) return
        const grain=random(),phase=spec.seed*.004
        const vein=sin(.61*x+.31*y+phase)+.62*cos(y*.94-.45*x)+.38*sin(1.7*x-.9*y)
        const bank=clamp(.51+.25*sin(.17*x-.25*y+phase)+.22*cos(.27*x+.12*y)+.12*vein)
        const depth=1.6+7.5*bank+.65*vein+1.18*(grain-.5)
        const crystal=fern(i,j)
        const rim=smooth(1-d/3.6)
        const mist=smooth((depth+3-d)/6.7)
        const light=clamp(.34+.27*bank+.19*vein+.32*grain)
        // Sample a blue facet of the existing painted ice material.
        const u=round(618+37*sin(.32*x+.14*y)),v=round(735+30*cos(.54*y-.08*x))
        const q=4*(u+source.width*v)
        const ref=source.bytes[q+3]/255
        const pigment=(channel,base)=>base+ref*.45*(source.bytes[q+channel]-base)
        const glint=x+.54*y+15.2
        const sheen=.18*smooth(1-abs(glint)/3.3)+.085*smooth(1-abs(glint-4)/.93)
        over(full.bytes,k,108,184,229,.095+.05*bank+.065*rim)
        over(full.bytes,k,pigment(0,68+76*light),pigment(1,143+75*light),237,
            mist*(.10+.15*light+.16*grain)+rim*.16)
        over(full.bytes,k,221,248,255,clamp(sheen+1.10*crystal))
        const taper=smooth(d/.85)*smooth(clear/(.43-.29*crystal))*smooth(badge/1.45)
        // Windward patches feather into clear glass. Leave whole sections
        // of the rim untouched rather than reducing a uniform blue wash.
        const angle=Math.atan2(y,x)*180/PI+4*vein+2*(grain-.5)
        let patch=0
        for(const [center,span] of spec.lobes) {
            const delta=abs((angle-center+900)%360-180)
            patch=max(patch,smooth((1-delta/span)*1.58))
        }
        const alpha=round(taper*patch*min(spec.maxAlpha,full.bytes[k+3]*(.62+.23*crystal)))
        full.bytes[k+3]=alpha
        if(!alpha) return
        const delay=clamp(.04+d/(10.2+depth*.7)-.14*crystal-.065*bank+.065*grain+
            .18*(1-patch)+.09*(1+sin(angle*.038+phase)))
        const melt=clamp(delay+.07*grain+.045*vein+.08*(y/27))
        mask.bytes.set([round(236*delay),round(236*melt),round(255*grain),alpha],k)
    })
    balanceSnow(mask)
    return {full,mask}
}

const data=[]
for(const name of ['Player','Target']) {
    const dir='docs/art/PortraitFrost/'+name+'/'
    const master=JSON.parse(readFileSync(dir+'master.json'))
    assert.equal(master.name,name)
    const {source,exportMaterial,files}=winterCompiler({
        dir,out,fit,master,points,fitPlanes:(_,spec)=>material(spec,source)
    })
    const [x,y,w,h]=master.box
    data.push('    '+master.target+'={')
    for(const [id,offset,lobes] of master.patches) {
        exportMaterial(id,{...master,seed:master.seed+offset,lobes})
        data.push('        palette.winterLayer(media,"'+id+'",{class="'+master.class+
            '",glass=true,x='+x+',y='+(-y)+',width='+w+',height='+h+',stages='+master.stages+'}),')
    }
    data.push('    },')
    assert.equal(files.size,(2*master.stages-1)*master.patches.length)
}
writeFileSync('Skycoat_Palettes/Blizzard/PortraitFrost.lua',[
    '-- Generated by dev/export_portrait_frost.mjs. I01, seeded patch families.',
    'local addonName, palette = ...',
    'local media="Interface\\\\AddOns\\\\"..addonName.."\\\\Media\\\\PortraitFrost\\\\"',
    'palette.portraitFrost={',...data,'}',''
].join('\n'))
