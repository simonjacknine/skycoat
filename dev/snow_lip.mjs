// The same overhanging lip has finished forming at stage seven. The rest
// of the bank keeps growing, so three releases can share one native clip.
import assert from 'node:assert/strict'
import {copy,over,pasteCell,pixels,raster} from './pipeline/atlas.mjs'
import {particles} from './particles.mjs'

const {abs,atan2,cos,max,min,round,sin}=Math
const clamp=x=>max(0,min(1,x))
export const lipDelayLimit=171
export function fitLip(full,mask,spec,ring,lip,points) {
    const cut=raster(spec.size)
    const [cx,cy]=ring.center
    points(full,spec,(x,y,k,r)=>{
        if(!full.bytes[k+3]) return
        let d
        if(lip.rail) {
            // Only cut the unsupported curl to the left of the straight rail.
            const {seamX,slope,phase}=lip.rail
            d=seamX+slope*(y-8)+.37*sin(1.28*y+phase)+.27*cos(2.4*y)-x
        } else {
            const [start,end]=lip.arc
            const angle=lip.side*atan2(x-cx,cy-y)*180/Math.PI
            const edge=min(angle-start,end-angle)
            if(edge<0) return
            const seam=ring.contact+1.35+.46*sin(1.7*y)+.29*cos(.83*x)+max(0,3-edge)*1.8
            d=r-seam
        }
        if(d<0) return
        // The small rounded end has a much shorter repair run than a
        // portrait overhang. Spread the three poses over its own depth.
        const depth=lip.rail?2.45:11
        cut.bytes.set([255,round(255*clamp(1.5-d)),round(255*clamp(d/depth)),255],k)
        mask.bytes[k]=min(mask.bytes[k],lipDelayLimit)
    })
    return cut
}

export function bakeLip({id,lip,release,spec,painted,full,grow,thaw,cut,plane,save,safe,brushes}) {
    const [w,h]=spec.size
    const [x,y,width,height]=spec.box
    const unit=width/w
    assert.equal(height/h,unit)
    const [ox,oy]=lip.originPx
    const [cw,ch]=release.cell
    const [cols,rows,frames]=release.book
    const [cx,cy]=lip.pivotPx
    const box=[x+ox*unit,y+oy*unit,cw*unit,ch*unit]
    const asset=name=>'S04'+id+name
    function split(image) {
        const rest=copy(image),crack=copy(image),fragment=raster(spec.size)
        pixels(image,(_,__,k)=>{
            if(!cut.bytes[k]) return
            rest.bytes.fill(0,k,k+4)
            for(let c=0;c<3;c++) crack.bytes[k+c]=round(image.bytes[k+c]*(1-(.64-.15*c)*cut.bytes[k+1]/255))
            crack.bytes.copy(fragment.bytes,k,k,k+4)
        })
        return {rest,crack,fragment}
    }
    const original=split(painted)
    for(const key of ['Rest','Crack','Fragment']) {
        const img=original[key.toLowerCase()]
        const master=plane('S04'+key,spec.size,()=>img)
        assert(master.bytes.equals(img.bytes),id+' inconsistent S04'+key)
        safe(master,spec)
    }
    const source=split(full)
    assert(source.fragment.bytes.equals(original.fragment.bytes),id+' changed S04 fragment')
    const {fragment}=source
    for(let n=1;n<=spec.stages;n++) {
        const mature=release.phases.includes(n)
        const parts=split((mature?grow:thaw)[n])
        if(mature) {
            assert(parts.fragment.bytes.equals(fragment.bytes),id+' fragment mismatch at '+n)
            save(asset('Crack'+n),parts.crack)
        }
        safe(parts.rest,spec)
        save(asset('Rest'+n),parts.rest)
    }
    for(let n=1;n<=3;n++) {
        const image=copy(full)
        pixels(image,(_,__,k)=>{
            if(cut.bytes[k]) image.bytes[k+3]=round(full.bytes[k+3]*clamp(n*.8-2.6*cut.bytes[k+2]/255))
        })
        save(asset('Repair'+n),image)
    }
    const atlas=raster([cw*cols,ch*rows])
    const powder=particles({box,seed:1931+cx,emitters:[{
        brush:'powder',path:[x+cx*unit,y+cy*unit],at:.16,duration:.19,count:28,
        radius:[.36,1.4],velocity:[lip.side*32,7],spread:[11,15],scatter:[1.3,6],
        gravity:151,life:.55,spin:6,...(lip.powder || release.powder)
    }]},brushes)
    const path=[]
    const keys=lip.pathPx || release.pathPx
    for(let frame=0;frame<frames;frame++) {
        const index=max(1,keys.findIndex(key=>key[0]>=frame))
        const a=keys[index-1],b=keys[index],t=(frame-a[0])/(b[0]-a[0])
        assert(t>=0 && t<=1)
        const delta=i=>a[i]+t*(b[i]-a[i])
        const dx=lip.side*delta(1),dy=delta(2),degrees=lip.side*delta(3)
        path.push([frame,dx*unit,-dy*unit,degrees])
        const cs=cos(degrees*Math.PI/180),sn=sin(degrees*Math.PI/180)
        const cell=raster(release.cell)
        pixels(fragment,(i,j,k)=>{
            if(!fragment.bytes[k+3]) return
            const u=cx-ox+dx+(i-cx)*cs-(j-cy)*sn
            const v=cy-oy+dy+(i-cx)*sn+(j-cy)*cs
            assert(u>=1 && u<cw-1 && v>=1 && v<ch-1,id+' flight clipped at '+[frame,u,v])
        })
        pixels(cell,(i,j,k)=>{
            const u=ox+i-cx-dx,v=oy+j-cy-dy
            const col=round(cx+u*cs+v*sn),row=round(cy+v*cs-u*sn)
            if(col<0 || row<0 || col>=w || row>=h) return
            const offset=4*(row*w+col)
            fragment.bytes.copy(cell.bytes,k,offset,offset+4)
        })
        powder(cell,frame*release.seconds/frames)
        safe(cell,{box})
        if(frame<3) {
            const joined=copy(source.rest)
            pixels(cell,(i,j,k)=>{
                if(!cell.bytes[k+3]) return
                over(joined.bytes,4*((oy+j)*w+ox+i),cell.bytes[k],cell.bytes[k+1],cell.bytes[k+2],cell.bytes[k+3]/255)
            })
            assert(joined.bytes.equals(source.crack.bytes),id+' shifted seam')
        }
        pasteCell(atlas,cell,cols,frame)
    }
    save(asset('Motion'),atlas)
    return {box,path,offset:[ox*unit,-oy*unit,box[2],box[3]]}
}
