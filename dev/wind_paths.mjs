// Both the occasional breeze and the storm follow the same measured contacts.
import {readFileSync} from 'node:fs'
import {master as action} from './action_studio.mjs'
const read=name=>JSON.parse(readFileSync('docs/art/IceWind/'+name))
const {hypot,sin,cos,PI}=Math
export const zones={
    Player:read('../PlayerFrame-Winter/master.json').protected,
    Target:read('../TargetFrame-PortraitOn-C60/Winter/master.json').protected,
    Ring:read('../Minimap-Standardring/Winter/master.json').protected,
    WyvernLeft:action.surfaces.WyvernLeft.protectedUI,
    WyvernRight:action.surfaces.WyvernRight.protectedUI,
}
const caps=action.surfaces
// Unit gusts travel in front of the portrait and text. Keep the original
// protection zones for settled sand and fog, which use the same paths.
export const windZones={...zones,Player:undefined,Target:undefined}

export function lane({arc,path,contact}) {
    if(arc) {
        const [cx,cy,r,a,b]=arc
        return t=>{
            const theta=(a+t*(b-a))*PI/180
            return [cx+r*sin(theta),cy-r*cos(theta),sin(theta),-cos(theta)]
        }
    }
    if(contact) path=caps[contact].contacts[1].map(([x,y])=>[x,y-3])
    const parts=[]
    let length=0
    for(let i=1;i<path.length;i++) {
        const [x,y]=path[i-1],dx=path[i][0]-x,dy=path[i][1]-y,d=hypot(dx,dy)
        parts.push({x,y,dx,dy,d,at:length})
        length+=d
    }
    return t=>{
        const s=t*length
        const part=parts.find(p=>p.at+p.d>=s)||parts.at(-1)
        const {x,y,dx,dy,d,at}=part
        return [x+dx*(s-at)/d,y+dy*(s-at)/d,dy/d,-dx/d]
    }
}
export function allowed(name,x,y) {
    for(const [a,b,c,d] of Object.values(windZones[name]||{})) {
        if(d===undefined?hypot(x-a,y-b)<c+2:x>=a-1&&x<=c+1&&y>=b-1&&y<=d+1) return false
    }
    return true
}
