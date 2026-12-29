// Render the shipped textures in the actual rail coordinates from Forever UI
// Studio. The contact sheet keeps the original green. No text or UI is mocked.
import assert from 'node:assert/strict'
import {execFileSync} from 'node:child_process'
import {mkdirSync,readFileSync} from 'node:fs'
import {compose,encodeMovie} from './profile_preview.mjs'

const dir='docs/art/ChatFrame1-RightRail/',out=process.argv[2]||'/tmp/skycoat-chat'
mkdirSync(out,{recursive:true})
const ref=JSON.parse(readFileSync(dir+'reference.json'))
const studio=JSON.parse(readFileSync(dir+ref.studioExport))
const rail=studio.regions.find(r=>r.id===ref.rendererAnchor.studioRegion).previewPx
const px=studio.baseUnitToPixels*studio.effectiveScale
const fps=24
const bridge='from lupa.lua51 import LuaRuntime\nimport sys\nsys.stdout.write(LuaRuntime().execute(\'return assert(loadfile("dev/previews/trace_chat_winter.lua"))(...)\',24,8471))'
const frames=execFileSync(process.env.PYTHON||'python3',['-c',bridge],{encoding:'utf8'}).split('\n')
assert.equal(frames.length,20*fps)
const magick=(args,input)=>execFileSync('magick',args,{input,maxBuffer:16<<20})
const png=(name,w,h,buffer)=>magick(['-size',w+'x'+h,'-depth','8','rgb:-','-strip',out+'/Skycoat-Chat-'+name+'.png'],buffer)
const crop=(x,y,w,h,zoom)=>{
    const raw=magick([dir+ref.capture.originals[0].filename,'-crop',w+'x'+h+'+'+x+'+'+y,
        '+repage','-resize',zoom*100+'%','-depth','8','rgb:-'])
    const geom={ox:(rail.left-x)*zoom,oy:(rail.top-y)*zoom,w:w*zoom,h:h*zoom,px:px*zoom}
    const base=Buffer.from(raw)
    for(let i=0;i<base.length;i+=3) {
        // Key the studio background only for the presentation. Keep the two
        // native buttons and preserve the original frame's relative shading.
        const u=x+(i/3%geom.w)/zoom,v=y+Math.floor(i/3/geom.w)/zoom
        if(u>=1497 && u<1535 && (v>=929 && v<966 || v>=1182 && v<1221)) continue
        const green=base[i+1]-Math.max(base[i],base[i+2])
        if(green<32) continue
        const factor=green/255
        const light=Math.exp(-(((u-2240)/540)**2+((v-937)/312)**2))
        base[i]=factor*(27+29*light)
        base[i+1]=factor*(53+42*light)
        base[i+2]=factor*(77+43*light)
    }
    return {raw,base,geom}
}
const scene=crop(1440,880,960,400,1)
const detail=crop(2309,927,84,232,3)
const title=[
    [0,'Reif','Die Kante kühlt ab','Feiner Reif folgt dem rechten Rand.'],
    [2,'Schnee','Schnee sammelt sich','Die Auflage wächst in neun Stufen. Einzelne Flocken rutschen ab.'],
    [8,'Eingabe','Ruhe beim Tippen','Die Partikel pausieren. Die Schneemenge bleibt erhalten.'],
    [10,'Wind','Wind löst Pulverschnee','Lockerer Schnee rutscht am Rand ab und zerfällt in kleine Körner.'],
    [14,'Kälte','Der Schnee bleibt liegen','Der Wind lässt nach. Bei Frost bleibt die Schneedecke erhalten.'],
    [16,'Tauen','Die Kante taut auf','Acht nasse Zwischenstufen führen zurück zum freien Rahmen.']
]
const w=1360,h=768
const label=(x,y,size,color,text,bold=false)=>['-font',bold?'DejaVu-Sans-Bold':'DejaVu-Sans',
    '-pointsize',String(size),'-fill',color,'-annotate','+'+x+'+'+y,text]
const layouts=title.map(([,_,heading,line],index)=>magick(['-size',w+'x'+h,'xc:#0a1827',
    ...label(46,47,19,'#91d5f7','SKYCOAT    /    CHATFENSTER',true),
    ...label(859,47,19,'#91d5f7','WINTER   V01',true),
    ...label(44,110,43,'#f3f8fc',heading,true),
    ...label(46,150,22,'#bbd2e6',line),
    ...label(46,628,18,'#8eb3ce','Forever UI Studio    ·    Originalmaßstab    ·    Wetterverlauf beschleunigt'),
    ...label(1098,747,17,'#bbd2e6','Rechte Kante   ×3',true),
    ...title.flatMap(([,name],i)=>label(46+i*160,733,19,i===index?'#edf9ff':'#8ba4ba',name,true)),
    '-depth','8','rgb:-']))
function blit(canvas,stride,source,width,x,y) {
    for(let i=0;i<source.length/(3*width);i++) {
        source.copy(canvas,3*((i+y)*stride+x),3*i*width,3*(i+1)*width)
    }
}
function render(i) {
    const stage=title.findLastIndex(([t])=>i>=fps*t)
    const canvas=Buffer.from(layouts[stage])
    for(const [{base,geom},x,y] of [[scene,46,184],[detail,1062,18]]) {
        blit(canvas,w,compose(i,base,frames,geom),geom.w,x,y)
    }
    for(let k=0;k<title.length;k++) {
        const elapsed=(i/fps-title[k][0])/((title[k+1]?.[0]||20)-title[k][0])
        for(let y=674;y<679;y++) for(let x=0;x<149;x++) {
            const p=3*(y*w+46+k*160+x)
            canvas.writeUIntBE(x<149*elapsed?0x8bddff:0x26425e,p,3)
        }
    }
    return canvas
}
png('Winter',w,h,render(Math.round(7.5*fps)))
png('Original',960,400,compose(9*fps,scene.raw,frames,scene.geom))
const proof=Buffer.alloc(10*detail.geom.w*detail.geom.h*3)
for(const [i,t] of [0,1.9,3.3,4.7,6,9,10.69,16.9,18.3,19.5].entries()) {
    blit(proof,detail.geom.w*10,compose(Math.round(t*fps),detail.raw,frames,detail.geom),detail.geom.w,i*detail.geom.w,0)
}
png('Phasen',detail.geom.w*10,detail.geom.h,proof)
if(!process.argv.includes('--still')) {
    await encodeMovie(out+'/Skycoat-Chat-Winter.mp4',w+'x'+h,fps,frames.length,render)
}
