// Offline overlays of shipped TGA stages on the original Studio measurements.
// Requires ImageMagick 7. The captured images are never overwritten.
import {execFileSync} from 'node:child_process'
import {readFileSync,mkdirSync} from 'node:fs'
import {readTGA} from '../pipeline/tga.mjs'
import {master,media} from '../export_bbf_materials.mjs'

const dir='docs/art/BetterBlizzFrames/'
const out=process.argv.slice(2).find(arg=>arg!=='--motion')||'.cache/BBF-Dragon'
mkdirSync(out,{recursive:true})
const refs=JSON.parse(readFileSync(dir+'reference.json'))
const density=refs.effectiveScale*refs.resolutionPx[1]/768
const left=1920,top=858,w=996,h=252
const magick=(...args)=>execFileSync('magick',args,{maxBuffer:12<<20})
const panels=[],studies=[]
const images=new Map()
function render(id,base,boxes,classes,mass){
    const rgb=Buffer.from(base)
    for(const layer of master.layers){
        if(!classes.includes(layer.id)||mass<=0)continue
        const n=Math.ceil(mass*layer.stages)
        const path=media+'/'+(layer.shared?'common':id)+layer.id+'V01P'+n+'.tga'
        if(!images.has(path))images.set(path,readTGA(path))
        const b=images.get(path), width=b.readUInt16LE(12),height=b.readUInt16LE(14)
        for(const [x0,y0,flip] of boxes){
            for(let y=0;y<h;y++){
                const v=((y+.5-y0)/density-master.originUI[1])*master.scale-.5
                if(v<0||v>=height-1)continue
                const dy=v%1
                for(let x=0;x<w;x++){
                    const u=((x+.5-x0)/density-master.originUI[0])*master.scale-.5
                    if(u<0||u>=width-1)continue
                    const ux=flip?width-1-u:u
                    const p=18+4*(Math.floor(v)*width+Math.floor(ux)),q=p+width*4
                    if(!(b[p+3]|b[p+7]|b[q+3]|b[q+7]))continue
                    const dx=ux%1, dst=(y*w+x)*3
                    const a=(1-dx)*(1-dy)*b[p+3]/255,c=dx*(1-dy)*b[p+7]/255
                    const d=(1-dx)*dy*b[q+3]/255,e=dx*dy*b[q+7]/255
                    for(let k=0;k<3;k++){
                        rgb[dst+2-k]=Math.round(rgb[dst+2-k]*(1-a-c-d-e)+a*b[p+k]+c*b[p+4+k]+d*b[q+k]+e*b[q+4+k])
                    }
                }
            }
        }
    }
    return rgb
}
function save(name,bytes,rows){
    execFileSync('magick',['-size',w+'x'+h*rows,'-depth','8','rgb:-',out+'/'+name+'.png'],{input:bytes})
}
for(const v of refs.variants.filter(v=>['classic','elite','rare'].includes(v.style))){
    const path=dir+v.directory+'/'
    const boxes=['player','target'].map(key=>{
        const json=JSON.parse(readFileSync(path+v[key].studioExport))
        const box=json.regions.find(row=>row.id==='border').localUI
        return [v[key].referenceLTRBpx[0]+box.left*density-left,v[key].referenceLTRBpx[1]+box.top*density-top,key==='player']
    })
    const sample=key=>magick(path+v.screenshots[key].filename,'-crop',w+'x'+h+'+'+left+'+'+top,'+repage','-depth','8','rgb:-')
    const original=sample('bothGreen')
    const scene=(ids,p=1)=>render(v.style,original,boxes,ids,p)
    const snow=['I01','I02','I03','S02']
    save(v.style,Buffer.concat([original,scene(snow,.3),scene(snow,.65),scene(snow),scene(['I01','I02','I03']),scene(['D02']),scene(['R03'])]),7)
    if(v.style!=='classic'){
        panels.push(scene(snow))
        const pair=sample('playerWhite'),right=sample('targetBlack')
        for(let y=0;y<h;y++)right.copy(pair,(y+.5)*w*3,(y+.5)*w*3,(y+1)*w*3)
        const print=(layers,mass)=>render(v.style,pair,boxes,layers,mass)
        studies.push({snow,print})
    }
}
save('winter',Buffer.concat(panels),panels.length)
magick(out+'/winter.png','-filter','Lanczos','-resize','180%',out+'/detail.png')
magick(out+'/winter.png','-filter','Lanczos','-resize','50%',out+'/small.png')
function sheet(index,mass){
    return Buffer.concat(studies.map(({print,snow})=>print([snow,['D02'],['R03'],['I01','I02','I03']][index],mass)))
}
save('contrast',Buffer.concat([0,1,2,3].map(i=>sheet(i,1))),8)
if(process.argv.includes('--motion')){
    // A single growth / melt cycle. The stage times are for inspection.
    const frames=[]
    for(let i=0;i<=10;i++)frames.push(sheet(0,i/10))
    const seq=[0,0,0,1,2,3,4,5,6,7,8,9,10,10,10,10,10,9,8,7,6,5,4,3,2,1,0]
    execFileSync('magick',['-size',w+'x'+2*h,'-depth','8','-delay','20','rgb:-','-loop','1',
        '-layers','Optimize',out+'/growth.gif'],{input:Buffer.concat(seq.map(i=>frames[i]))})
}
