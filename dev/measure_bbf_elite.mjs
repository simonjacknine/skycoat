// Input: the locally decoded 2x Forever UIUnitFrameBossC60 sheet, 8-bit
// alpha only. Keep the reproducible numeric contacts, never the atlas.
import {readFileSync,writeFileSync} from 'node:fs'

const directory='docs/art/BetterBlizzFrames/Elite/'
const master=JSON.parse(readFileSync(directory+'master.json'))
const alpha=readFileSync(process.argv[2])
if(alpha.length!==512*512)throw Error('Expected 512 x 512 alpha samples for '+master.sheet)
const paths={}
for(const [id,shape] of Object.entries(master.contours)){
    const [left,top,w,h]=shape.cropPx
    const contacts=paths[id]={}
    for(const [name,[dir,start,end,min,max]] of Object.entries(master.paths[shape.contacts])){
        const points=contacts[name]=[]
        for(let x=start;x<end;x++){
            const lower=dir==='bottom'
            const hits=[]
            for(const u of [2*x,2*x+1]){
                if(u>=w||2*max>h)throw Error('Contact outside crop')
                for(let k=0;k<2*(max-min);k++){
                    const v=lower?max*2-1-k:min*2+k
                    if(alpha[(top+v)*512+left+u]>=master.alphaThreshold){
                        hits.push((v+(lower?1:0))/2)
                        break
                    }
                }
            }
            if(!hits.length)throw Error([id,name,x,'missing contact'].join(' '))
            points.push([x,(hits[0]+hits.at(-1))*.5])
        }
    }
}
writeFileSync(directory+'contacts.json',JSON.stringify(paths)+'\n')
