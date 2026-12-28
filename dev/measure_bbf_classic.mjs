// Extract contact lines only. The addon and the exporter never need BBF's artwork.
import {readFileSync,writeFileSync} from 'node:fs'
import {join} from 'node:path'
import {execFileSync} from 'node:child_process'
import assert from 'node:assert/strict'
const dir='docs/art/BetterBlizzFrames/Dragon'
const master=JSON.parse(readFileSync(dir+'/master.json'))
const folder=process.argv[2]||process.env.BBF_MEDIA
assert(folder,'Supply BetterBlizzFrames/media/classicTextures/Original')
const lines={}
for(const [id,spec] of Object.entries(master.contours)){
    const bytes=execFileSync('magick',[join(folder,spec.source),'-alpha','extract','-depth','8','gray:-'])
    assert.equal(bytes.length,256*128)
    const at=(x,y)=>bytes[x+24+y*256]||0
    const paths=lines[id]={}
    function trace(name,lo,hi,start,end,axis=false){
        const sign=Math.sign(end-start),points=[]
        for(let i=lo;i<=hi;i++){
            const opacity=j=>axis?at(j,i):at(i,j)
            for(let j=start;(end-j)*sign>=0;j+=sign){
                const a=opacity(j),b=opacity(j-sign)
                if(a<master.alphaThreshold) continue
                if(b<master.alphaThreshold){
                    const d=(a-master.alphaThreshold)/(a-b)
                    points.push([i,Math.round((j+.5-sign*d)*100)/100])
                }
                break
            }
        }
        assert(points.length>2,name)
        paths[name]=points
    }
    for(const name of spec.shelves) trace(name,...master.contacts[name].slice(0,4))
    trace('foot',5,113,72,61)
    trace('outer',24,63,0,9,true)
    if(id==='classic'){
        trace('flank',24,55,204,173,true)
        trace('tail',127,165,85,58)
    }else{
        trace('flank',20,id==='rare'?73:60,231,173,true)
        trace('tail',114,190,99,68)
    }
}
const data=Object.entries(lines).map(([id,line])=>
    '  "'+id+'": {\n'+Object.entries(line).map(([k,v])=>'    "'+k+'": '+JSON.stringify(v)).join(',\n')+'\n  }')
writeFileSync(dir+'/contacts.json','{\n'+data.join(',\n')+'\n}\n')
