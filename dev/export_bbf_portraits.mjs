// An open unit-frame rim. Normalise the exterior radius, not the
// portrait mask or the transparent padding around the artwork.
import {mkdirSync,readFileSync} from 'node:fs'
import {bbfMedia,writeBBFPalette} from './bbf_palette.mjs'
import {pathToFileURL} from 'node:url'
import {raster,writeTGA,over} from './pipeline/atlas.mjs'
import {readTGA} from './pipeline/tga.mjs'
import {wetGlass} from './water_material.mjs'

export const master=JSON.parse(readFileSync('docs/art/BetterBlizzFrames/Portrait/master.json'))
export const media=bbfMedia+'BBFPortrait'
const shared='Skycoat_Palettes/Media/PortraitArc'
const {min,max,sin,cos,abs,hypot,sqrt,exp}=Math
const clip=t=>min(1,max(0,t))
const smooth=t=>clip(t)**2*(3-2*clip(t))
const bell=(x,c,w)=>exp(-(((x-c)/w)**2))
const radius=master.radiusPx/master.scale
const [w,h]=master.canvasPx
const [cx,cy]=master.originPx
const band=(x,a,b)=>smooth((x-a)*master.scale+.5)*smooth((b-x)*master.scale+.5)

// Use a stable grain field for every stage, including the wet version.
// The snow lip follows the gold rim. Its crown has a gentler curvature.
function cap(kind,x,y,mass,n){
    const t=x/radius
    if(abs(t)>=1||y>0)return
    const contact=-sqrt(radius*radius-x*x)
    const v=y-contact
    const fade=smooth((t+.97)/.36)*smooth((.86-t)/.29)
    const snow=kind==='S02',wet=kind==='D03'
    const wave=.67+.36*bell(x,-9,10)+.17*bell(x,10,7)+.035*sin(.53*x)
    const depth=(snow?7:4.7)*mass**.77*wave*fade
    const seat=(snow?1.4:.9)*(.54+.46*mass)*fade
    const a=band(v,-depth,seat)*smooth(fade*3)*smooth((mass+.055*sin(x*.43))/.23)
    if(a<=0)return
    const z=(v+depth)/(depth+seat)
    const light=bell(z,.17,.24),shadow=smooth((z-.3)/.72)
    const value=light*24-shadow*77+4*cos(.33*x)+n*(snow?10:32)
    if(snow)return [229+value,242+.91*value,251+.58*value,a*(1-.18*shadow)]
    return [217+value-(wet?57:0),176+value-(wet?51:0),113+.85*value-(wet?30:0),a*.96]
}

function clearance(x,y){
    let fade=1
    for(const [u,b,r] of master.badges)fade*=smooth((hypot(x-u,y-b)-r)/2)
    return fade
}

// Cut out the badge and bar junction before shading. The lower contact
// on Retail's player frame is horizontal even though the portrait is round.
function edge(kind,flat,x,y,mass,n){
    const lower=y>0,glaze=kind==='I02'
    if(lower&&glaze)return
    const straight=lower&&flat
    const v=radius-(straight?y:hypot(x,y))
    if(v < -2 || v>3)return
    let fade
    if(lower){
        fade=smooth((x+1)/6)*smooth(((straight?radius:21)-x)/5)
    }else{
        fade=smooth((-y-2)/7)*smooth((.89*radius-x)/6)
    }
    fade*=clearance(x,y)
    if(fade<=0)return
    const s=straight?x:radius*Math.atan2(x,-y)
    if(kind==='R03'){
        // Follow the measured arc in UI units, including the open area
        // beside the badge. Only a level ledge can hold a standing bead.
        const [r,g,b,a]=wetGlass(s,v,mass,lower ? 1:0,straight)
        const lip=lower&&!straight ? smooth((v+.7)*master.scale):1
        return [r,g,b,a*fade*lip]
    }
    const wave=.52+.19*sin(s*.32)+.16*cos(s*.67)+.12*sin(s*1.35)
    const amount=smooth((mass-.53+.78*wave)*1.6)
    const depth=(glaze ? .62:1.55)*(.42+.64*mass)*(.65+.59*wave)
    const outside=glaze ? .17:.16+(.25+.58*wave)*mass
    const seat=glaze ? .95:0
    const z=(v+outside-seat)/(depth+outside)
    const sparkle=bell(z,.24,.21)
    const light=77*sparkle+34*bell(z,.75,.14)+13*n+7*sin(s*3)
    const alpha=band(v,seat-outside,seat+depth)*(glaze ? .38:.88)
    return [130+light,173+light*.92,211+light*.61,alpha*amount*fade]
}

export function paint(kind,mass,flat=false){
    const img=raster(master.canvasPx)
    const deposit=kind==='S02'||kind==='D02'||kind==='D03'
    for(let j=0;j<h;j++)for(let i=0;i<w;i++){
        const x=(i+.5-cx)/master.scale,y=(j+.5-cy)/master.scale
        const grain=sin(i*15.771+j*62.148)*46731.55
        const n=grain-Math.floor(grain)-.5
        const pixel=deposit?cap(kind,x,y,mass,n):edge(kind,flat,x,y,mass,n)
        if(!pixel||pixel[3]<=0)continue
        const [r,g,b,a]=pixel
        over(img.bytes,4*(j*w+i),min(255,r),min(255,g),min(255,b),clip(a))
    }
    return img
}

// The original three fern patterns have a narrower gap for the level.
// Bake the larger BBF clearance once. No extra mask or work per frame.
function frost(name,stage){
    const {sizeUI,canvasPx,stages}=master.glass
    const phase=stage===stages?'Full':'Grow'+stage
    const src=readTGA('Skycoat_Palettes/Media/PortraitFrost/'+name+phase+'.tga')
    const img=raster(canvasPx)
    if(src.readUInt16LE(12)!==img.width||src.readUInt16LE(14)!==img.height)
        throw Error('Unexpected glass size')
    for(let i=0;i<img.width*img.height;i++){
        const k=i*4,p=k+18
        if(!src[p+3])continue
        const x=((i%img.width+.5)/img.width-.5)*sizeUI
        const y=((Math.floor(i/img.width)+.5)/img.height-.5)*sizeUI
        over(img.bytes,k,src[p+2],src[p+1],src[p],src[p+3]/255*clearance(x,y))
    }
    return img
}

function generate(){
    mkdirSync(media,{recursive:true})
    mkdirSync(shared,{recursive:true})
    const lua=[
        '-- Generated by dev/export_bbf_portraits.mjs. Coordinates relative to the centre.',
        'local root="Interface\\\\AddOns\\\\"..addon.."\\\\Media\\\\BBFPortrait\\\\"',
        'local function stages(name,count)',
        '    if not name then return end',
        '    local paths={}',
        '    for i=1,count do paths[i]=root..name.."'+master.variant+'P"..i..".tga" end',
        '    return paths',
        'end',
        'local function layer(class,name,count,wet)',
        '    return {class=class,point="TOPLEFT",relativePoint="TOPLEFT",',
        '        x='+(-cx)+',y='+cy+',width='+w+',height='+h+',phases=stages(name,count),thaw=stages(wet,count)}',
        'end',
        'local arc,flat={},{}'
    ]
    let count=0
    for(const {id,stages,foot,wet,sharedArc,class:cls} of master.layers){
        const isShared=shape=>sharedArc&&shape==='Arc'
        for(const shape of foot?['Arc','Flat']:['Arc']){
            for(const kind of [id,wet].filter(Boolean)){
                for(let i=1;i<=stages;i++){
                    const stem=shape+kind+master.variant+'P'+i
                    writeTGA(isShared(shape)?shared:media,stem,paint(kind,i/stages,shape==='Flat'))
                    count++
                }
            }
        }
        const layer=shape=>isShared(shape)?'palette.portraitArc.arc['+sharedArc+']':
            'layer("'+cls+'","'+shape+id+'",'+stages+(wet?',"'+shape+wet+'"':'')+')'
        lua.push('arc[#arc+1]='+layer('Arc'),'flat[#flat+1]='+(foot?layer('Flat'):'arc[#arc]'))
    }
    lua.push('local glass={}')
    for(const name of master.glass.variants){
        const stem='PortraitFrost'+name
        for(let stage=1;stage<=master.glass.stages;stage++){
            writeTGA(media,stem+master.variant+'P'+stage,frost(name,stage))
            count++
        }
        lua.push('glass[#glass+1]={class="ice",glass=true,point="TOPLEFT",relativePoint="TOPLEFT",',
            '    x=0,y=0,width=60,height=60,phases=stages("'+stem+'",'+master.glass.stages+')}')
    }
    lua.push('palette.registerPortrait('+master.radiusPx+',arc,flat,glass)')
    writeBBFPalette('BBFPortrait',lua)
    console.log(count+' portrait textures')
}
if(process.argv[1]&&pathToFileURL(process.argv[1]).href===import.meta.url)generate()
