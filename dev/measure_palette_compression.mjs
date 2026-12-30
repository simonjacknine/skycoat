// Inventory and full reports cover shared palettes only. The package-wide
// audit (dev/pipeline/audit_weather_assets.py) includes core and host media.
// Offline only. Compare encodings in memory, never replace shipped artwork.
// Run from the repository root with ImageMagick 7 and Info-ZIP 3.0.
import assert from 'node:assert/strict'
import {createHash} from 'node:crypto'
import {execFileSync} from 'node:child_process'
import {existsSync, readFileSync, readdirSync} from 'node:fs'
import {join, relative} from 'node:path'
import {pathToFileURL} from 'node:url'
import {encodeBLP} from './onboarding_blp.mjs'
import {decodeMotionBLP} from './motion_blp.mjs'
import {decodeTGA,packTGA,readTGA} from './pipeline/tga.mjs'

const root='Skycoat_Palettes/Media'
const digest=bytes=>createHash('sha256').update(bytes).digest('hex')

function paletteFiles(){
    return readdirSync(root,{recursive:true}).filter(name=>/\.(tga|blp)$/.test(name))
        .map(name=>name.replaceAll('\\','/')).sort()
}

function inventory(files){
    const tga=files.filter(name=>name.endsWith('.tga')).length
    return {root,tga,blp:files.length-tga,total:files.length}
}

// Measure only the deflated payload. ZIP compresses every file separately.
// Use the central directory since a streamed entry can have a data descriptor.
function sizes(input){
    const archive=execFileSync('zip',['-qX6','-','-'],{input,maxBuffer:input.length+65536})
    const end=archive.length-22
    assert.equal(archive.readUInt32LE(end),0x06054b50)
    const directory=archive.readUInt32LE(end+16)
    assert.equal(archive.readUInt32LE(directory),0x02014b50)
    assert.equal(archive.readUInt32LE(directory+24),input.length)
    return {bytes:input.length,zip:archive.readUInt32LE(directory+20)}
}

// A single BLP2 palette can address 256 BGR colors. Do not quantize colors,
// even on transparent texels. Store opacity in a separate eight-bit plane.
export function indexedBLP(bgra,width,height){
    const count=width*height, colors=new Map()
    assert.equal(bgra.length,count*4)
    const data=Buffer.alloc(1172+count*2)
    data.write('BLP2')
    data.writeUInt32LE(1,4)
    data[8]=1
    data[9]=8
    data.writeUInt32LE(width,12)
    data.writeUInt32LE(height,16)
    data.writeUInt32LE(1172,20)
    data.writeUInt32LE(count*2,84)
    for(let i=0;i<count;i++){
        const color=bgra.readUInt32LE(4*i)&0xffffff
        if(!colors.has(color)){
            if(colors.size===256) return
            data.writeUInt32LE(color,148+4*colors.size)
            colors.set(color,colors.size)
        }
        data[1172+i]=colors.get(color)
        data[1172+count+i]=bgra[4*i+3]
    }
    const start=data.readUInt32LE(20)
    const decoded=Buffer.alloc(bgra.length)
    for(let i=0;i<count;i++){
        decoded.writeUInt32LE(data.readUInt32LE(148+4*data[start+i]),4*i)
        decoded[4*i+3]=data[start+count+i]
    }
    assert.ok(decoded.equals(bgra),'indexed round trip changed BGRA')
    return data
}

// Straight alpha, both backgrounds used by the existing winter seam test.
// Count each visible pixel once using its largest channel error on either.
export function differences(before,after){
    assert.equal(before.length,after.length)
    let visible=0,emerged=0,lost=0,changedAlpha=0,over8=0,peak=0,total=0
    for(let i=0;i<before.length;i+=4){
        const a=before[i+3], b=after[i+3]
        if(!a&&!b) continue
        visible++
        if(!a) emerged++
        if(!b) lost++
        if(a!==b) changedAlpha++
        let error=0
        for(const light of [12,240]) for(let c=0;c<3;c++){
            const reference=Math.round(light+(before[i+c]-light)*a/255)
            const actual=Math.round(light+(after[i+c]-light)*b/255)
            error=Math.max(error,Math.abs(actual-reference))
        }
        if(error>8) over8++
        peak=Math.max(peak,error)
        total+=error
    }
    return {visible,emerged,lost,changedAlpha,over8,peak,total}
}

function magick(input,args){
    return execFileSync('magick',['-limit','thread','1','tga:-',...args],{input,maxBuffer:32*1024*1024})
}

export function measure(path){
    const stored=readFileSync(path)
    const name=relative(root,path).replaceAll('\\','/')
    const original={...sizes(stored),sha256:digest(stored)}
    if(name.endsWith('.blp')) return {name,original}
    const src=decodeTGA(stored)
    const width=src.readUInt16LE(12),height=src.readUInt16LE(14)
    assert.equal(src.subarray(0,12).toString('hex'),'000002000000000000000000',name)
    assert.equal(src.readUInt16LE(16),0x2820,name)
    assert.equal(src.length,18+4*width*height,name)
    const bgra=src.subarray(18)
    const packed=packTGA(src)
    assert.ok(packed.subarray(12,18).equals(src.subarray(12,18)),name)
    assert.ok(magick(packed,['-depth','8','bgra:-']).equals(bgra),name)
    const palette=indexedBLP(bgra,width,height)
    const rgba=Buffer.from(bgra)
    for(let i=0;i<rgba.length;i+=4){
        rgba[i]=bgra[i+2]
        rgba[i+2]=bgra[i]
    }
    const bc3=encodeBLP(rgba,width,height,true)
    const decoded=decodeMotionBLP(bc3,name)
    assert.equal(decoded.width,width)
    assert.equal(decoded.height,height)
    const error=differences(bgra,decoded.d.subarray(18))
    const variant=existsSync(join(root,'Motion',name.replace(/\.tga$/,'V2.blp')))
    return {name,original,variant,raw:sizes(src),rle:sizes(packed),indexed:palette&&sizes(palette),bc3:sizes(bc3),error}
}

// Legacy West sheets sampled (1-t)%1 for t = 0, 1/N, ... .
// Compare rows of pixels (TGA) or encoded 4x4 blocks (BC3) in place.
// An ordinary reversed array starts one cell too early.
export function sameReverseCycle(east,west,columns,rows,bc3){
    const header=bc3?1172:18, block=bc3?4:1, unit=bc3?16:4
    const width=east.readUIntLE(12,bc3?4:2),height=east.readUIntLE(bc3?16:14,bc3?4:2)
    assert.equal(east.length,header+width*height*unit/(block*block))
    if(east.length!==west.length || !east.subarray(0,header).equals(west.subarray(0,header))) return false
    assert.equal(width%(columns*block),0)
    assert.equal(height%(rows*block),0)
    const stride=width/block*unit, line=stride/columns, h=height/rows/block
    const frames=columns*rows
    const start=i=>header+Math.floor(i/columns)*h*stride+(i%columns)*line
    for(let i=0;i<frames;i++){
        const a=start((frames-i)%frames),b=start(i)
        for(let dy=0;dy<h*stride;dy+=stride){
            if(!east.subarray(a+dy,a+dy+line).equals(west.subarray(b+dy,b+dy+line))) return false
        }
    }
    return true
}

// Optionally check the removed art against a pre-migration Media folder.
// Ordinary builds and measurements need only the current forward sheets.
function verifyWest(reference){
    const lua=readFileSync('Skycoat_Palettes/Blizzard/SandData.lua','utf8')
    let sheets=0,cells=0
    const profiles=/(\w+)=\{.*?stages=(\d+),loop=\{columns=(\d+),rows=(\d+),frames=(\d+),/g
    for(const [,name,stages,cols,rows,frames] of lua.matchAll(profiles)){
        if(!Number(stages)) continue
        assert.equal(cols*rows,Number(frames),name)
        for(const density of ['Light','Medium','','Gale']){
            for(const suffix of ['.tga','V2.blp','V3.blp','V4.blp']){
                const bc3=suffix.endsWith('.blp')
                const stem=join(bc3?'Motion/Sand':'Sand',name+'D01')
                const read=bc3?readFileSync:readTGA
                const east=read(join(root,stem+density+suffix))
                const west=join(reference,stem+'West'+density+suffix)
                assert.ok(sameReverseCycle(east,read(west),Number(cols),Number(rows),bc3),west)
                sheets++
                cells+=Number(frames)
            }
        }
    }
    assert.equal(sheets,272,'expected the complete pre-migration D01 set')
    console.log(sheets+' West sheets verified, '+cells+' identical cells')
}

function report(records){
    const files=paletteFiles()
    assert.deepEqual(records.map(r=>r.name).sort(),files,'incomplete or duplicate measurement rows')
    const seen=new Set(),duplicates=[]
    for(const entry of records){
        const {name,original}=entry
        assert.equal(digest(readFileSync(join(root,name))),original.sha256,'stale measurement: '+name)
        if(seen.has(original.sha256)) duplicates.push(entry)
        seen.add(original.sha256)
    }
    // All values are bytes. Positive savings exclude filenames and ZIP metadata.
    function totals(group,format){
        const items=group.filter(r=>r[format])
        const sum=fn=>items.reduce((acc,r)=>acc+fn(r),0)
        const result={count:items.length,bytes:sum(r=>r[format].bytes),zip:sum(r=>r[format].zip)}
        if(format!=='original'){
            result.saved=sum(r=>r.original.bytes-r[format].bytes)
            result.zipSaved=sum(r=>r.original.zip-r[format].zip)
        }
        if(format==='bc3'){
            for(const k of ['visible','changedAlpha','lost','emerged','over8','total']) result[k]=sum(r=>r.error[k])
            result.peak=items.reduce((max,r)=>Math.max(max,r.error.peak),0)
        }
        return result
    }
    const groups={media:records,tga:records.filter(r=>r.bc3),duplicates}
    for(const family of new Set(records.map(r=>r.name.split('/')[0]))){
        groups[family]=records.filter(r=>r.name.startsWith(family+'/'))
    }
    const air=groups.Sand.filter(r=>r.name.includes('D01')&&r.variant&&!/Flank|Rail/.test(r.name))
    groups.air=air
    groups.portraitAir=air.filter(r=>/^Sand\/(Player|Target)D01/.test(r.name))
    groups.spill=groups.Sand.filter(r=>r.name.includes('D01Spill'))
    groups.deposits=groups.Sand.filter(r=>/D0[23]P/.test(r.name))
    for(const format of ['indexed','rle']){
        groups[format+'SmallerBoth']=records.filter(r=>r[format]&&r[format].bytes<r.original.bytes&&r[format].zip<r.original.zip)
    }
    const output={inventory:inventory(files)}
    for(const [name,group] of Object.entries(groups)){
        output[name]={}
        for(const format of ['original','raw','bc3','rle','indexed']){
            const stat=totals(group,format)
            if(stat.count) output[name][format]=stat
        }
    }
    return output
}

if(process.argv[1] && import.meta.url===pathToFileURL(process.argv[1]).href){
    const files=process.argv.slice(2)
    if(files[0]==='--inventory'){
        assert.equal(files.length,1,'--inventory counts all shared palettes')
        console.log(JSON.stringify(inventory(paletteFiles())))
    }else if(files[0]==='--verify-west'){
        assert.equal(files.length,2,'provide the former Skycoat_Palettes/Media directory')
        verifyWest(files[1])
    }else if(files[0]==='--report'){
        const data=readFileSync(files[1],'utf8').trim().split('\n').map(line=>JSON.parse(line))
        console.log(JSON.stringify(report(data),null,2))
    }else{
        if(!files.length){
            for(const name of paletteFiles()) files.push(join(root,name))
        }
        for(const file of files) console.log(JSON.stringify(measure(file)))
    }
}
