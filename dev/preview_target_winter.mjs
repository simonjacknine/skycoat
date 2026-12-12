// Native C60 portrait and rail on their unmodified studio reference. Only
// the movie and contact sheet replace the green studio background.
import {readFileSync,mkdirSync,writeFileSync} from 'node:fs'
import {execFileSync} from 'node:child_process'
import assert from 'node:assert/strict'
import {capture,compose,encodeMovie,renderMovie} from './profile_preview.mjs'

const dir='docs/art/TargetFrame-PortraitOn-C60/'
const ref=JSON.parse(readFileSync(dir+'reference.json'))
const studio=JSON.parse(readFileSync(dir+ref.studioExport))
const box=studio.regions.find(entry=>entry.id===ref.rendererAnchor.studioRegion).previewPx
const out=process.argv[2]||'/tmp/skycoat-target'
const fps=24,seed=Number(process.argv[3]||6257)
mkdirSync(out,{recursive:true})
const w=1024,h=560,left=1662,top=952,scale=2
const size=w+'x'+h
const px=(box.right-box.left)*scale/ref.rendererAnchor.widthUI
const ox=(box.left-left)*scale,oy=(box.top-top)*scale
const geom={w,h,px,ox,oy}
const raw=execFileSync('magick',[dir+ref.capture.original.filename,'-crop',w/scale+'x'+h/scale+'+'+left+'+'+top,
    '+repage','-resize',size,'-depth','8','rgb:-'],{maxBuffer:2<<20})
const base=Buffer.from(raw)
for(let j=0;j<h;j++) for(let i=0;i<w;i++) {
    const k=3*(j*w+i),green=base[k+1]-Math.max(base[k],base[k+2])
    if(green<16) continue
    const x=(i-ox)/px,y=(j-oy)/px
    if(x>=4 && x<=125 && y>=11 && y<54) continue
    const t=Math.min(1,(green-16)/198)
    const light=Math.exp(-(((x-94)/125)**2+((y-39)/69)**2))
    base[k]=base[k]*(1-t)+t*(6+17*light)
    base[k+1]=(base[k+1]-green)*(1-t)+t*(11+29*light)
    base[k+2]=base[k+2]*(1-t)+t*(21+41*light)
}
const readMaster=file=>JSON.parse(readFileSync(dir+'Winter/'+file))
const master=readMaster('master.json')
const motifs=[master,...master.alternatives.map(readMaster)]
const at=t=>Math.round(t*fps)
function scenario(sampleSeed) {
    const snow=capture(fps,sampleSeed,false,false,'target')
    const thaw=capture(fps,sampleSeed,true,false,'target')
    const variant=snow[at(7.5)].match(/\/S02Full(V\d\d)?,/)[1]||'V01'
    const key='S04'+variant
    for(const [time,pose] of [[7.93,key+'Motion'],[9.6,key+'Rest9'],[14.4,key+'Rest4'],
        [18.64,key+'Repair1'],[19.5,'S02Full']]) assert(snow[at(time)].includes(pose),pose)
    assert(!snow.at(-1) && !thaw[at(20.8)])
    assert.equal(snow[at(12.25)],thaw[at(12.25)])
    assert.equal(snow[at(14.4)],thaw[at(14.4)])
    return {snow,thaw,variant}
}
const selected=scenario(seed)
const {snow,thaw,variant}=selected
const side=motifs.find(m=>m.variant===variant).lip.side
for(const [time,key] of [[7.5,'S02Full'],[7.93,'I04Fall'],[11.12,'I05V01Motion'],[12.25,'I05V01RestFull'],[18,'I05V01Repair'],[22,'R05Thaw'],[26,'R03Thaw']]) {
    assert(snow[at(time)].includes(key),key)
}
assert(!snow[at(10.65)].includes('W02') && !snow[at(13)].includes('W02'))
writeFileSync(out+'/trace.txt',snow.join('\n'))
function shot(name,t,frames=snow,background=base) {
    const img=compose(at(t),background,frames,geom)
    execFileSync('magick',['-size',size,'-depth','8','rgb:-','-strip',out+'/'+name+'.png'],{input:img})
}
shot('Skycoat-TargetFrame-Overlay',7.54,snow,raw)
shot('Skycoat-TargetFrame-Winter',7.54)
shot('Skycoat-TargetFrame-Schneesturm',8.9)
const regular='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
const bold='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
const backgrounds=['#091522','#8bcfef','#f2f7ff']
function label(args,x,y,size,text,accent=false) {
    args.push('-font',accent?bold:regular,'-pointsize',String(size),'-fill',backgrounds[accent?1:2],
        '-annotate','+'+x+'+'+y,text)
}
function board(id,title,stages,background=base) {
    const args=['-size','1440x1340','xc:'+backgrounds[0]]
    label(args,42,45,17,'SKYCOAT    /    TARGETFRAME     ·     C60     /     '+variant,true)
    label(args,42,98,36,title)
    label(args,1110,93,17,'Offline-Vorschau    ·    Seed '+seed)
    for(const [i,[t,caption,early]] of stages.entries()) {
        const name=id+(i+1)
        shot(name,t,early?thaw:snow,background)
        const x=42+i%2*688,y=133+Math.floor(i/2)*394
        args.push('(',out+'/'+name+'.png','-crop','960x474+32+28','+repage','-resize','668x330',
            ')','-geometry','+'+x+'+'+y,'-composite')
        label(args,x,y+361,18,'0'+(i+1),true)
        label(args,x+42,y+361,21,caption)
    }
    execFileSync('magick',[...args,'-depth','8','-strip',out+'/Skycoat-TargetFrame-'+id+'.png'])
}
const stages=[
    [2.4,'Reif und erster Pulverschnee'],[5,'Schnee über der Namensleiste'],[7.55,'Tiefschnee und Eiszapfen'],
    [8.38,side<0?'Wind löst den linken Überhang':'Wind löst den rechten Überhang'],[11.7,'Die linke Eisplatte bricht ab'],[22.8,'Schneeinseln und Tropfen']]
board('Verlauf','Winter am Zielrahmen',stages)
board('Studio','Passform auf der Studioaufnahme',stages,raw)
board('Bruchkanten','Zwei Bruchkanten und ihr Wiederaufbau',[
    [7.93,side<0?'Riss am Leistenende und fallender Zapfen':'Riss am Porträt und fallender Zapfen'],
    [8.47,side<0?'Schnee gleitet links ab':'Schnee gleitet rechts ab'],
    [11.1,'Riss im linken Eisrand'],[11.76,'Scholle und Splitter fallen nach links'],
    [18.64,'Kälte und Neuschnee schließen die Lücken'],[16.2,'Bei Wärme tauen die Reste ab',true]])
function movie(id,frames,compare) {
    const banner=[]
    for(const [n,title] of ['Neuschnee und Wiederaufbau','Tauwetter und Ablauf'].entries()) {
        label(banner,44+n*w,31,15,'SKYCOAT    /    TARGETFRAME     ·     SEED '+seed,true)
        label(banner,44+n*w,64,24,title)
    }
    return renderMovie({out:out+'/Skycoat-TargetFrame-'+id+'.mp4',frames,compare,base,geom,fps,banner})
}
if(process.argv.includes('--movie')) {
    await movie('Winter',snow)
    await movie('Abriss',snow.slice(at(7),at(21)),thaw.slice(at(7),at(21)))
}

if(process.argv.includes('--variants')) {
    const names=['Porträtschulter','Linke Wechte','Doppelgipfel','Breite Schneedecke']
    const samples=motifs.map((m,i)=>{
        const sample=m.sampleSeed===seed?selected:scenario(m.sampleSeed)
        assert.equal(sample.variant,m.variant)
        return {...sample,name:names[i],seed:m.sampleSeed,edge:m.lip.side<0?'links':'rechts'}
    })
    // Keep the native scale in the four quadrants, with room for both exits.
    const gridSize='1920x1080',stride=1920*3
    function panel(sample,poses,detail) {
        const args=['-size','960x60','xc:'+backgrounds[0]]
        label(args,34,40,22,sample.variant,true)
        label(args,112,40,24,sample.name)
        label(args,576,39,19,detail||'Abriss '+sample.edge,true)
        label(args,789,39,19,'Seed '+sample.seed)
        const title=execFileSync('magick',[...args,'-depth','8','rgb:-'])
        return {poses,title}
    }
    function grid(panels,frame,background=base) {
        const img=Buffer.alloc(stride*1080)
        for(const [i,{poses,title}] of panels.entries()) {
            const start=(i%2)*960*3+Math.floor(i/2)*540*stride
            const scene=compose(frame,background,poses,geom)
            for(let j=0;j<60;j++) title.copy(img,start+j*stride,j*960*3,(j+1)*960*3)
            for(let j=0;j<480;j++) {
                const p=((j+41)*w+32)*3
                scene.copy(img,start+(60+j)*stride,p,p+960*3)
            }
        }
        return img
    }
    const all=samples.map(s=>panel(s,s.snow))
    for(const [id,t,background] of [['Varianten',7.55,base],['Varianten-Studio',7.55,raw],['Schneeabriss',8.4,base]]) {
        execFileSync('magick',['-size',gridSize,'-depth','8','rgb:-','-strip',out+'/Skycoat-TargetFrame-'+id+'.png'],
            {input:grid(all,at(t),background)})
    }
    if(process.argv.includes('--clips')) {
        await encodeMovie(out+'/Skycoat-TargetFrame-Varianten.mp4',gridSize,fps,snow.length,i=>grid(all,i))
        const pairs=[0,2].map(start=>samples.slice(start,start+2).flatMap(s=>[
            panel(s,s.snow,'Neuschnee'),panel(s,s.thaw,'Tauwetter')]))
        const segment=at(14)
        await encodeMovie(out+'/Skycoat-TargetFrame-Restkanten.mp4',gridSize,fps,2*segment,
            i=>grid(pairs[Math.floor(i/segment)],at(7)+i%segment))
    }
}
