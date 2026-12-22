// Fixed compass proof. Coordinates come from the compass's own previewPx,
// rather than the cluster bounds that include the zone header.
import {readFileSync,mkdirSync,writeFileSync} from 'node:fs'
import {execFileSync} from 'node:child_process'
import assert from 'node:assert/strict'
import {capture,compose,renderMovie} from './profile_preview.mjs'

const dir='docs/art/Minimap-Standardring/'
const ref=JSON.parse(readFileSync(dir+'reference.json'))
const studio=JSON.parse(readFileSync(dir+ref.studioExport))
const box=studio.regions.find(entry=>entry.id===ref.rendererAnchor.studioRegion).previewPx
const out=process.argv[2]||'/tmp/skycoat-minimap'
const fps=24,seed=Number(process.argv[3]||6257)
mkdirSync(out,{recursive:true})
const w=640,h=640,left=1600,top=791
const size=w+'x'+h
const zone=studio.regions.find(entry=>entry.id==='zone').pixelRange
const px=(box.right-box.left)/ref.rendererAnchor.widthUI
const ox=box.left-left,oy=box.top-top
const geom={w,h,px,ox,oy}
const raw=execFileSync('magick',[dir+ref.capture.original.filename,'-crop',w+'x'+h+'+'+left+'+'+top,'+repage','-depth','8','rgb:-'],{maxBuffer:2<<20})
const base=Buffer.from(raw)
// The studio key shows through the translucent name strip as dark green.
// Keep the brighter native green lettering. The proof uses raw throughout.
for(let j=0;j<h;j++) for(let i=0;i<w;i++) {
    const k=3*(j*w+i)
    const green=base[k+1]-Math.max(base[k],base[k+2])
    if(green<12) continue
    const text=j+top>=zone.top && j+top<zone.bottom && i+left>=zone.left && i+left<zone.right
    const ink=text?Math.min(1,Math.max(0,(base[k+1]-117)/100)):0
    const t=Math.min(1,(green-12)/202)*(1-ink)
    const d=Math.hypot(i-ox-126.5*px,j-oy-126.5*px)
    const light=Math.exp(-((d/278)**2))
    base[k]=base[k]*(1-t)+t*(6+17*light)
    base[k+1]=(base[k+1]-green*(1-ink))*(1-t)+t*(11+29*light)
    base[k+2]=base[k+2]*(1-t)+t*(21+41*light)
}
const frames=(early,id=seed)=>capture(fps,id,early,true,'minimap').map(frame=>frame.split('|')[1])
const snow=frames(false),thaw=frames(true)
const at=t=>Math.round(t*fps)
for(const [time,key] of [[7.5,'S02Full'],[7.93,'I04Fall'],[11.12,'I05V01Motion'],[12.25,'I05V01RestFull'],[18,'I05V01Repair'],[22,'R05Thaw'],[26,'Rain/RingR03'],[26,'Rain/HeaderR032'],[27,'Rain/HeaderR031']]) {
    assert(snow[at(time)].includes(key),key)
}
assert(!snow.at(-1) && !thaw[at(20.8)])
for(const [time,key] of [[2.3,'HeaderS02Grow'],[7.5,'HeaderS02Full'],[7.5,'HeaderI03Full'],[8.9,'Gusts/RingW02'],[8.9,'Gusts/HeaderW02'],[13,'HeaderR04'],[22,'HeaderR05Thaw']]){
    assert(snow[at(time)].includes(key),key)
}
assert(!snow[at(10.65)].includes('W02') && !snow[at(13)].includes('W02'))
assert.equal(snow[at(12.25)],thaw[at(12.25)])
assert.equal(snow[at(14.4)],thaw[at(14.4)])
writeFileSync(out+'/trace.txt',snow.join('\n'))
function shot(name,t,frames=snow,background=base) {
    const img=compose(at(t),background,frames,geom)
    execFileSync('magick',['-size',size,'-depth','8','rgb:-','-strip',out+'/'+name+'.png'],{input:img})
}
shot('Skycoat-Minimap-Overlay',7.54,snow,raw)
shot('Skycoat-Minimap-Winter',7.54)
shot('Skycoat-Minimap-Schneesturm',8.9)
const regular='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
const bold='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
function board(id,title,stages,detail=false) {
    const cell=detail?330:442
    const args=['-size','1440x'+(166+2*(cell+70)),'xc:#091522']
    function label(x,y,size,font,color,content) {
        args.push('-font',font,'-pointsize',String(size),'-fill',color,'-annotate','+'+x+'+'+y,content)
    }
    label(45,48,18,bold,'#8bcfef','SKYCOAT    /    MINIMAP     ·     STANDARDRING')
    label(45,99,36,bold,'#f2f7ff',title)
    label(1100,95,17,regular,'#a6c5dc','Offline-Vorschau    ·    Seed '+seed)
    for(const [i,[t,caption,early]] of stages.entries()) {
        const name=id+(i+1)
        shot(name,t,early?thaw:snow)
        const x=42+i%3*459,y=131+Math.floor(i/3)*(cell+70)
        args.push('(',out+'/'+name+'.png')
        if(detail) args.push('-crop','313x232+288+277','+repage')
        args.push('-resize','442x'+cell,')','-geometry','+'+x+'+'+y,'-composite')
        label(x,y+cell+33,18,bold,'#88d0f1','0'+(i+1))
        label(x+42,y+cell+33,20,regular,'#f1f7fc',caption)
    }
    execFileSync('magick',[...args,'-depth','8','-strip',out+'/Skycoat-Minimap-'+id+'.png'])
}
board('Verlauf','Winter an Gebietsleiste und Ring',[
    [2.4,'Leichter Frost und Pulverschnee'],[5,'Kompakter Winterschnee'],[7.55,'Tiefschnee und Eiszapfen'],
    [8.9,'Schneesturm und Verwehungen'],[11.7,'Tauwetter und Eisbruch'],[22.8,'Schneeinseln und Tropfen']])
board('Eisplatte','Eisabriss am rechten Ringbogen',[
    [10.7,'Geschlossene Scholle'],[11.1,'Riss an der Außenkante'],[11.7,'Abriss und Splitter'],
    [12.26,'Haftender Rand'],[18.4,'Wiederaufbau bei Kälte'],[16.8,'Abtauen bei Wärme',true]],true)
// Contact proof for all four seeds. Both branches start at the same seam.
const backgrounds=['#091522','#8bcfef','#f2f7ff']
function label(args,x,y,size,text,accent=false) {
    args.push('-font',accent?bold:regular,'-pointsize',String(size),'-fill',backgrounds[accent?1:2],
        '-annotate','+'+x+'+'+y,text)
}
const sheet=['-size','1660x1560','xc:'+backgrounds[0]]
label(sheet,40,47,19,'SKYCOAT    /    MINIMAP     ·     WINTER     /     S02 + S04',true)
label(sheet,40,99,36,'Vier Schneedecken am festen Standardring')
label(sheet,1310,96,18,'Offline auf der Studioaufnahme')
const names=['Linke Schulter','Rechte Wechte','Doppelkrone','Breite Flanken']
const samples=[]
for(const [i,id] of [6259,6257,6258,6261].entries()) {
    const poses=id===seed?snow:frames(false,id)
    const wet=id===seed?thaw:frames(true,id)
    const tag='V0'+(i+1),lip='S04'+tag
    for(const [t,key] of [[7.55,'S02Full'+(i?tag:'')],[8.2,lip+'Motion'],[9,lip+'Rest9'],
        [14.5,lip+'Rest4'],[18.64,lip+'Repair'],[19.5,'S02Full']]) assert(poses[at(t)].includes(key),tag+' '+t)
    assert.equal(wet[at(14.4)],poses[at(14.4)])
    assert(!wet[at(20.8)])
    samples.push(poses)
    const x=40+i*400
    label(sheet,x,152,21,tag+'    '+names[i],true)
    label(sheet,x,183,17,'Seed '+id+'    ·    Abriss '+(i%2?'rechts':'links'))
    const crop='306x153+'+(i%2?314:20)+'+181'
    for(const [j,[t,caption,early]] of [[7.55,''],[7.93,'Bruchkante'],[8.39,'Gleitender Überhang'],
            [9.6,'Haftender Rest'],[18.94,'Neuschnee'],[16.2,'Tauwetter',true]].entries()) {
        const key=tag+'-'+j
        shot(key,t,early?wet:poses)
        const y=j?548+202*(j-1):202
        sheet.push('(',out+'/'+key+'.png')
        if(j) sheet.push('-crop',crop,'+repage','-resize','336x168')
        else sheet.push('-resize','338x338')
        sheet.push(')','-geometry','+'+x+'+'+y,'-composite')
        if(j) label(sheet,x+2,y+187,17,caption)
    }
}
execFileSync('magick',[...sheet,'-strip',out+'/Skycoat-Minimap-Varianten.png'])
function movie(id,frames,compare) {
    const banner=[]
    for(const [n,title] of ['Neuschnee und Wiederaufbau','Tauwetter und Ablauf'].entries()) {
        label(banner,44+n*w,31,15,'SKYCOAT    /    MINIMAP     ·     SEED '+seed,true)
        label(banner,44+n*w,64,24,title)
    }
    return renderMovie({out:out+'/Skycoat-Minimap-'+id+'.mp4',frames,compare,base,geom,fps,banner})
}
if(process.argv.includes('--movie')) {
    await movie('Winter',snow)
    await movie('Abriss',snow.slice(at(7),at(21)),thaw.slice(at(7),at(21)))
    // Consecutive single releases, with extra time to see the moving edge.
    await movie('Schneekanten',samples.flatMap(poses=>poses.slice(at(7.5),at(9.5)).flatMap(p=>[p,p])))
}
