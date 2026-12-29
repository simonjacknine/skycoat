// Author the Classic weather textures in the local coordinates of BBF's rim.
// Numeric edge traces are the only input from BBF. No source pixels are shipped.
import {mkdirSync,readFileSync,writeFileSync} from 'node:fs'
import {pathToFileURL} from 'node:url'
import {raster,writeTGA,over} from './atlas.mjs'
import {wetGlass} from './water_material.mjs'

const source='docs/art/BetterBlizzFrames/Dragon/'
export const master=JSON.parse(readFileSync(source+'master.json'))
const contours=JSON.parse(readFileSync(source+'contacts.json'))
export const media='Skycoat_Palettes/Media/BBF'
const {min,max,sin,cos,floor,exp,pow}=Math
const clamp=x=>max(0,min(1,x))
const soft=x=>clamp(x)**2*(3-2*clamp(x))
const bell=(x,c,w)=>exp(-((x-c)**2)/(w*w))
const grain=(x,y)=>{
    const g=sin(x*15.771+y*62.148)*46731.55
    return g-floor(g)-.5
}
const [ox,oy]=master.originUI
const [width,height]=master.canvasPx
const scale=master.scale

// Contact follows the plate closely. Only the exposed crest has a wide
// smoothing radius, so the snow cannot float above a hollow between horns.
function trace(points){
    const first=points[0][0],last=points.at(-1)[0]
    const samples=[]
    for(let i=0;i<points.length;i++){
        const [x,y]=points[i], [u,v]=points[i+1]||[x+1,y]
        for(let a=x;a<u;a++) samples[a]=y+(v-y)*(a-x)/(u-x)
    }
    function heightAt(x,sigma){
        let s=0,n=0
        for(let k=max(first,floor(x-3*sigma));k<=min(last,x+3*sigma);k++){
            const weight=bell(x,k+.5,sigma)
            s+=samples[k]*weight
            n+=weight
        }
        return s/n
    }
    return {start:first,end:last+1,heightAt}
}

function rows(id){
    const spec=master.contours[id], paths=contours[id]
    const edges=spec.shelves.map(name=>[name,'top',master.contacts[name][4]])
    edges.push(['foot','bottom',0],['outer','left',0],['flank','right',0],['tail','bottom',0])
    return contactRows(master,paths,edges)
}

// Separate Boss atlases have a different origin and a much shorter crest.
// Share the contact filter and brushes, retaining each master's own grid.
export function contactRows(canvas,paths,edges){
    const [ox,oy]=canvas.originUI,[width,height]=canvas.canvasPx,scale=canvas.scale
    const result=[]
    for(const [name,dir,depth] of edges){
        const {start,end,heightAt}=trace(paths[name])
        const side=dir==='right'||dir==='left'
        const flip=dir==='right'||dir==='bottom'
        const lip=name==='crest'||name==='ring'
        const breaks=paths[name].filter(([x,y],i,a)=>i&&Math.abs(y-a[i-1][1])>3)
        const small=name.startsWith('spine')
        const rail=name==='rail'||name==='longRail'
        const length=end-start
        for(let k=0;k<(side?height:width);k++){
            const x=(k+.5)/scale+(side?oy:ox)
            if(x<start||x>=end) continue
            const taper=min(5,length*.24)
            let fade=soft((x-start)/taper)*soft((end-x)/taper)
            if(name==='crest') fade=soft((x-start)/9)*soft((end-x)/10)
            if(dir!=='top')for(const [cut] of breaks) fade*=soft((Math.abs(cut-x)-.65)/2)
            const contact=heightAt(x,.88)
            const slope=heightAt(min(end-.5,x+.6),1)-heightAt(max(start+.5,x-.6),1)
            const mantle=heightAt(x,small?1.8:lip?6.6:3)
            const u=x+(canvas.crestOffset||0)
            const drift=rail ? .49+.6*bell(x,27,15)+.25*bell(x,72,12)+.4*bell(x,98,11):
                .61+.41*bell(u,149,13)+.23*bell(u,172,8)+.22*bell(u,205,12)
            // Exposed shelves carry much less material than the head or rail.
            const load=depth*drift*(.96+.067*sin(.27*x)+.045*cos(.51*x))*
                (small||lip?1:1-.32*soft(Math.abs(slope)-.5))
            result.push({canvas,name,dir,k,x,side,flip,fade,contact,mantle,load,rail,small})
        }
    }
    return result
}

// The coordinate v increases towards the metal. After filtering, both
// mirrors keep a fractional-pixel cap across the outer contacts.
function stroke(bytes,row,lo,hi,paint){
    const {side,flip,k,contact}=row
    const {originUI:[ox,oy],canvasPx:[width,height],scale}=row.canvas
    const base=side?ox:oy, sign=flip?-1:1
    const l=contact+sign*lo, r=contact+sign*hi
    const start=max(0,floor((min(l,r)-base)*scale)-1)
    const end=min(side?width:height,Math.ceil((max(l,r)-base)*scale)+1)
    for(let j=start;j<end;j++){
        const v=sign*((j+.5)/scale+base-contact)
        const edge=soft((v-lo)*scale+.5)*soft((hi-v)*scale+.5)
        if(edge<=0) continue
        const i=side?4*(j+k*width):4*(k+j*width)
        const [red,green,blue,a]=paint(v,(v-lo)/(hi-lo),grain(j,k))
        over(bytes,i,min(255,red),min(255,green),min(255,blue),clamp(a*edge))
    }
}
function deposit(bytes,row,kind,mass){
    if(row.dir!=='top')return
    const {x,load,fade,mantle,contact,small,rail}=row
    const snow=kind==='S02',wet=kind==='D03'
    const strength=soft((mass+.055*sin(.31*x)+.03*cos(.8*x))/.26)
    const high=load*pow(mass,.76)*(snow?1:.64)
    const bottom=(snow ? .94:.64)*(.55+.45*mass)
    const offset=(mantle-contact)*soft(mass/.55)
    const height=max(.24,high-offset)*soft(fade)*(.45+.55*strength)
    const opacity=(.31+.69*strength)*soft(fade*2.4)*(small ? .9:1)
    stroke(bytes,row,-height,bottom,(v,t,n)=>{
        const shade=soft((t-.35)/.67), rim=bell(t,.17,.22)
        const light=4*cos(x*.29)+3*sin(x*.53)+n*(snow?10:32)
        if(snow){
            const sparkle=n>.48&&t<.68?17:0
            return [224+29*rim-88*shade+light+sparkle,239+16*rim-76*shade+light+sparkle,
                251+7*rim-48*shade+light*.64,opacity*(1-.18*shade)]
        }
        const glint=n>.41?19:0
        const value=light+glint+rim*30-75*shade
        return [210+value-(wet?57:0),167+value-(wet?51:0),103+value*.83-(wet?30:0),
            opacity*(rail ? .99:.91)]
    })
}
function coating(bytes,row,kind,mass){
    const {x,fade,rail,name,small}=row
    const glaze=kind==='I02'
    const foot=name==='foot',tail=name==='tail'
    const smooth=rail||foot||name==='outer'
    const slope=tail||name==='flank'||small
    const weight=tail ? .55:slope ? .75:1
    if(kind==='R03'){
        // The traces start at the outer shadow. Sit on the metal just
        // inside it, especially on the wider shadow below the frame.
        const seat=foot||tail ? 1.5:.65
        const seed=(row.side?2:0)+(row.flip?1:0)
        stroke(bytes,row,seat-1.35,seat+1.6,v=>{
            const [r,g,b,a]=wetGlass(x,v-seat,mass,seed,rail||foot)
            return [r,g,b,a*fade*weight]
        })
        return
    }
    const wave=.5+.24*sin(.24*x)+.17*cos(.77*x)+.09*sin(1.48*x)
    const strength=soft((mass-.53+.72*wave)*1.6)
    const alpha=fade*strength*weight
    if(!alpha)return
    if(glaze&&(!smooth||name==='outer'))return
    const depth=(glaze ? .76:1.55)*(.42+.64*mass)*(.65+.62*wave)
    const outside=glaze ? .22:.18+(.38+(foot?wave*1.1:.19))*mass
    const base=glaze ? .85:0
    stroke(bytes,row,base-outside,base+depth,(v,t,n)=>{
        const shine=bell(t,.28,.21),shine2=bell(t,.76,.14)*soft(.5+sin(2.4*x))
        const sparkle=(n*12+sin(5*x+t)*7+shine*76+shine2*48)
        return [122+sparkle,168+sparkle,206+sparkle,
            alpha*(glaze ? .38+.23*shine:.86+.12*shine)]
    })
}

function icicles(bytes,row,mass){
    if(row.name!=='foot')return
    for(const [center,radius,drop] of master.icicles){
        const half=radius*(.75+.68*mass), dx=Math.abs(row.x-center)/half
        if(dx>=1)continue
        const h=drop*mass**1.4*pow(1-dx,1.08)
        stroke(bytes,row,-h,.84,(v,t,n)=>{
            const shine=bell(row.x,center-.28*half,.36*half)
            const light=shine*74+22*sin(v*1.9)+16*n
            return [148+light,190+light*.89,227+light*.48,(.31+.38*shine+.25*dx)*soft(mass*3)]
        })
    }
}

export function paintContacts(lines,kind,amount){
    const image=raster(lines[0].canvas.canvasPx)
    for(const row of lines){
        if(kind==='S02'||kind==='D02'||kind==='D03') deposit(image.bytes,row,kind,amount)
        else if(kind==='I03') icicles(image.bytes,row,amount)
        else coating(image.bytes,row,kind,amount)
    }
    return image
}

export function paint(id,kind,amount,lines=rows(id)){
    return paintContacts(lines,kind,amount)
}

function generate(){
    mkdirSync(media,{recursive:true})
    let count=0
    for(const id of Object.keys(master.contours)){
        const lines=rows(id)
        for(const layer of master.layers){
            if(layer.shared&&id!=='classic')continue
            for(const kind of [layer.id,layer.wet].filter(Boolean)){
                const stem=(layer.shared?'common':id)+kind+'V01P'
                for(let stage=1;stage<=layer.stages;stage++){
                    writeTGA(media,stem+stage,paint(id,kind,stage/layer.stages,lines))
                    count++
                }
            }
        }
    }
    const lua=['-- Generated by dev/export_bbf_materials.mjs from the Classic contact master.',
        'local addon,palette=...',
        'local media="Interface\\\\AddOns\\\\"..addon.."\\\\Media\\\\BBF\\\\"',
        'local function stages(shape,kind,count)',
        '    if not kind then return end',
        '    local paths={}',
        '    for i=1,count do paths[i]=media..shape..kind.."V01P"..i..".tga" end',
        '    return paths',
        'end',
        'local layers={}',
        'local function material(class,id,count,wet,shared)',
        '    local banks={}',
        '    for _,shape in ipairs({"classic","elite","rare","rareElite"}) do',
        '        local name=shared and "common" or shape',
        '        banks[shape]={phases=stages(name,id,count),thaw=stages(name,wet,count)}',
        '    end',
        '    layers[#layers+1]={class=class,point="TOPLEFT",relativePoint="TOPLEFT",',
        '        x='+ox+',y='+(-oy)+',width='+width/scale+',height='+height/scale+',',
        '        phases=banks.classic.phases,thaw=banks.classic.thaw,contours=banks}',
        'end']
    for(const {id,stages,wet,shared,class:cls} of master.layers){
        lua.push('material("'+cls+'","'+id+'",'+stages+(wet?',"'+wet+'"':shared?',nil,true':'')+')')
    }
    lua.push('palette.registerClassic(layers)')
    writeFileSync('Skycoat_Palettes/BBFClassic.lua',lua.join('\n')+'\n')
    console.log(count+' Classic contact textures')
}
if(process.argv[1]&&pathToFileURL(process.argv[1]).href===import.meta.url) generate()
