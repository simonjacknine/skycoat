// Native C60 contacts for issue #56. Only numeric atlas measurements cross
// over from the BBF authoring data. The shipped palettes stand alone.
import {mkdirSync,readFileSync} from 'node:fs'
import {contactRows,paintContacts} from './export_bbf_materials.mjs'
import {writeTGA} from './pipeline/atlas.mjs'

const source='docs/art/TargetFrame-PortraitOn-C60/Elite/'
const json=file=>JSON.parse(readFileSync(source+file))
const master=json('master.json')
const base=json(master.base),sheet=json(master.sheet),contacts=json(master.contacts)
const media=process.argv[2]||'Skycoat_Palettes/Media/Target/PortraitOnC60/Elite'
const {loadUI,clearanceUI}=master.rail

// Trace whole UI columns on the supporting edge. The upper contact ends
// before the snout while the bottom edge can reach the portrait shoulder.
const span=(start,end,y)=>[[Math.ceil(start),y],[Math.floor(end)-1,y]]
function railRows({left,top,right,bottom,upperEndUI=master.rail.upperEndUI}){
    return contactRows(master,{
        rail:span(left,upperEndUI,top),
        outer:span(top,bottom,left),
        foot:span(left,right,bottom)
    },[['rail','top',loadUI],['outer','left',0],['foot','bottom',0]])
}

function ornamentRows(shape,{topRightUI:[x,y],projectFrom=shape,atlasSizeUI}){
    const {cropPx,contacts:family}=sheet.contours[projectFrom]
    // The silver-winged atlas has the same 110-unit width but is one
    // unit shorter. Native silver must never use BBF's unwinged silver.
    const width=cropPx[2]/sheet.scale,height=cropPx[3]/sheet.scale
    const [targetWidth,targetHeight]=atlasSizeUI||[width,height]
    if(targetWidth!==width)throw Error('Contact columns must match the atlas width')
    // The common reference is centered in TargetFrameContainer (232 x 100).
    // All ornaments attach to the container's TOPRIGHT in native UI units.
    const [w,h]=master.profileBoxUI
    const dx=(232+w)/2+x-width,dy=(h-100)/2-y
    const paths={},edges=[]
    for(const [name,[dir,,,,,depth]] of Object.entries(sheet.paths[family])){
        if(dir!=='top')continue
        paths[name]=contacts[projectFrom][name].map(([u,v])=>[u+dx,v*targetHeight/height+dy])
        edges.push([name,dir,depth])
    }
    return contactRows(master,paths,edges)
}

// Rain and frost follow the outside and lower edges. Taper their inner
// pixels before reaching the resource bar, even at full saturation.
function clearBars({width,bytes}){
    const {name,resource}=base.protected
    const [ox,oy]=master.originUI
    for(let i=3;i<bytes.length;i+=4){
        if(!bytes[i])continue
        const x=ox+(Math.floor(i/4)%width+.5)/master.scale
        const y=oy+(Math.floor(i/(4*width))+.5)/master.scale
        const bars=Math.max(name[0]-x,name[1]-y,x-resource[2],y-resource[3])
        const gap=Math.min(bars,base.compactLimits.auraTop-y)
        if(gap<clearanceUI)bytes[i]=Math.round(bytes[i]*Math.max(0,gap/clearanceUI))
    }
}

mkdirSync(media,{recursive:true})
let count=0
const rails={c60:railRows(base.rail),rare:railRows(master.rareRail)}
for(const [shape,{rail,ornament}] of Object.entries(master.banks)){
    const rows=rails[rail].concat(ornamentRows(ornament,master.ornaments[ornament]))
    for(const {id,wet,stages} of sheet.layers){
        for(const kind of [id,wet].filter(Boolean)){
            for(let n=1;n<=stages;n++){
                const image=paintContacts(rows,kind,n/stages)
                if(kind==='R03'||kind==='I01')clearBars(image)
                writeTGA(media,shape+kind+master.variant+'P'+n,image)
                count++
            }
        }
    }
}
console.log(count+' native C60 elite contact textures')
