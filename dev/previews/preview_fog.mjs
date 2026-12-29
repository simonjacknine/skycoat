// node dev/previews/preview_fog.mjs <output> [--still]
// Show the shipped H02 V01 at full mist, using the nominal loop periods.
// The contact sheet keeps the original green. Only the presentation is keyed.
import assert from 'node:assert/strict'
import {execFileSync} from 'node:child_process'
import {mkdirSync} from 'node:fs'
import {join} from 'node:path'
import {master,read,reference,wyvern} from '../action_studio.mjs'
import {actionBackground} from './action_preview.mjs'
import {compose,encodeMovie,player} from './profile_preview.mjs'
import {target} from './target_preview.mjs'

const out=process.argv.slice(2).find(arg=>!arg.startsWith('--'))||'dist/fog'
mkdirSync(out,{recursive:true})
const file=name=>join(out,'Skycoat-H02-'+name)
const dir='docs/art/Fog/'
const {profiles,anchors,columns,rows}=read(dir+'master.json')
const tracks=anchors?read(dir+anchors).tracks:{}
const frames=columns*rows
const image=(args,input)=>execFileSync('magick',args,{input,maxBuffer:40<<20})
const rgb=(w,h)=>['-size',w+'x'+h,'-depth','8','rgb:-']
const png=(name,w,h,data)=>image([...rgb(w,h),'-strip',file(name+'.png')],data)
const font=process.platform==='win32'?'Segoe-UI':'DejaVu-Sans'
const text=(x,y,size,color,words,bold=false)=>['-font',bold?font+'-Bold':font,
    '-pointsize',String(size),'-fill',color,'-annotate','+'+x+'+'+y,words]
const board=(w,h,labels)=>image(['-size',w+'x'+h,'xc:#0a1422',...labels.flat(),'-depth','8','rgb:-'])
const white='#edf5fc',muted='#a3bdd2',blue='#89d7ec'

function studio(folder,left,top,w,h) {
    const root='docs/art/'+folder+'/',ref=read(root+'reference.json')
    const sample=ref.measurements?.['one-line']
    const data=read(root+(sample||ref).studioExport)
    const region=id=>data.regions.find(r=>r.id===id).previewPx
    const chat=ref.rendererAnchor.frame==='ChatFrame1'
    const origin=chat?data.nativeFrameBounds.previewPx:region(sample?.headerArtStudioRegion||ref.rendererAnchor.studioRegion)
    const shot=sample?.original||ref.capture.original||ref.capture.originals[0]
    const raw=image([root+shot.filename,'-crop',w+'x'+h+'+'+left+'+'+top,'+repage','-depth','8','rgb:-'])
    const base=Buffer.from(raw),zone=folder==='Minimap-Standardring'&&region('zone')
    for(let i=0;i<base.length;i+=3) {
        const x=i/3%w,y=Math.floor(i/3/w),u=x+left,v=y+top
        if(zone&&u>=zone.left&&u<zone.right&&v>=zone.top&&v<zone.bottom&&raw[i+1]>147) continue
        if(chat&&u>=1497&&u<1535&&(v>=929&&v<966||v>=1182&&v<1221)) continue
        const green=raw[i+1]-Math.max(raw[i],raw[i+2])
        if(green<12) continue
        const a=Math.min(1,green/(chat?174:251))
        const light=Math.exp(-(((x/w-.5)*2)**2+((y/h-.5)*1.6)**2))
        base[i]=Math.min(255,raw[i]+a*(9+14*light))
        base[i+1]=Math.min(255,raw[i+1]-green+a*(19+25*light))
        base[i+2]=Math.min(255,raw[i+2]+a*(33+30*light))
    }
    return {raw,base,w,h,ox:origin.left-left,oy:origin.top-top,px:data.baseUnitToPixels*data.effectiveScale,region,origin}
}

const map=studio('Minimap-Standardring',1626,783,588,596)
const tracker=studio('QuestTracker-PrimaryHeader-C60',1566,932,708,262)
const chat=studio('ChatFrame1-RightRail',1440,821,960,470)
const bars=reference(master.references[1]) // Extra row on the left, exposed XP on the right.
const action={...actionBackground(bars,2688,366,576,870),w:2688,h:366,ox:-576,oy:-870,px:bars.px}
// The Horde studio shot uses different anchors. Preserve the separate crop.
const [wx,wy]=wyvern.endCaps.right.screenBoxPx
const wl=Math.round(wx)-85,wt=Math.round(wy)-52
const wing={w:448,h:168,ox:wx-wl,oy:wy-wt,px:wyvern.capture.pixelsPerUI,
    raw:image(['docs/art/ActionBar-Horde-Wyvern/'+wyvern.capture.original.filename,
        '-crop','448x168+'+wl+'+'+wt,'+repage','-depth','8','rgb:-'])}
function layer(src,id,anchor,dx=0,dy=0,scale=1) {
    const spec=profiles[id]
    assert(spec?.seconds>0,'Missing H02 profile for '+id)
    const [x,y,w,h]=spec.box||tracks[id].box
    const xx=src.ox+(anchor?anchor.left-(src.origin?.left||0):0)+(x+dx)*src.px
    const yy=src.oy+(anchor?anchor.top-(src.origin?.top||0):0)+(y+dy)*src.px
    const planes=src.planes??=[]
    planes.push({id,x:xx,y:yy,w:w*src.px*scale,h:h*src.px,seconds:spec.seconds})
}
layer(player,'Player')
layer(target,'Target')
layer(map,'Ring')
layer(map,'Header',map.region('header'))
layer(tracker,'Tracker')
layer(tracker,'TrackerLower')
layer(chat,'Chat',chat.region('ChatFrame1.ChatFrame1RightTexture'))
// ProfileChat translates the 439 x 32 upper canvas from the message frame.
layer(chat,'Sill',null,2,-32)
layer(action,'Main',bars.anchors.actionbar)
layer(action,'Grid',bars.anchors.actionbar2)
layer(action,'Left',bars.anchors.actioncapleft)
layer(action,'Right',bars.anchors.actioncapright)
layer(action,'XP',bars.anchors.xp,master.surfaces.XP.ui[0]/2,0,.5)
layer(wing,'WyvernRight')

// Crop the background once. Transform every overlay with the very same scale.
function view(stride,source,left,top,width,height,x,y,w,h,proof=false) {
    const crop=width+'x'+height+'+'+left+'+'+top
    const tile=image([...rgb(source.w,source.h),'-crop',crop,'+repage','-resize',w+'x'+h+'!',
        '-depth','8','rgb:-'],proof?source.raw:source.base)
    assert.equal(tile.length,3*w*h)
    const planes=[]
    for(const p of source.planes) {
        const xx=(p.x-left)*w/width,yy=(p.y-top)*h/height
        const ww=p.w*w/width,hh=p.h*h/height
        if(xx>=w||yy>=h||xx+ww<=0||yy+hh<=0) continue
        planes.push({path:'Fog/'+p.id+'H02',x:xx,y:yy,w:ww,h:hh,seconds:p.seconds})
    }
    return (dst,time,cell)=>{
        const poses=planes.map(p=>[p.path,p.x,p.y,p.w,p.h,1,cell??Math.floor(time*frames/p.seconds)%frames,
            columns,rows,1,1,1].join(','))
        const panel=compose(0,tile,[poses.join(';')],{w,h,px:1,ox:0,oy:0})
        for(let j=0;j<h;j++) panel.copy(dst,((y+j)*stride+x)*3,j*w*3,(j+1)*w*3)
    }
}

const W=1920,H=1080
const panels=[
    ['Spieler',player,0,30,896,378,48,158,612,258],
    ['Ziel',target,58,42,898,378,48,472,612,258],
    ['Minikarte',map,0,0,588,596,684,158,564,572],
    ['Questtracker',tracker,0,0,708,262,1272,158,600,222],
    ['Chatfenster',chat,0,0,960,470,1272,436,600,294],
    ['Aktionsleisten, Greifen und Erfahrungsleiste',action,0,0,2688,366,48,794,1824,248],
]
const base=board(W,H,[
    text(48,43,20,blue,'SKYCOAT     /     H02',true),
    text(46,93,42,white,'Nebel und Dunst',true),
    text(1272,49,22,white,'Forever UI Studio',true),
    text(1272,82,20,muted,'Originalaufnahmen mit simuliertem Nebel'),
    ...panels.map(([name,,,,,,x,y])=>text(x,y-14,22,blue,name,true)),
])
const views=panels.map(([, ...args])=>view(W,...args))
function render(t) {
    const dst=Buffer.from(base)
    for(const draw of views) draw(dst,t)
    return dst
}
png('Vorschau',W,H,render(0))

// Compare identical phase indices, including both sides of the wrap.
const details=[
    ['Spieler',player,0,57,896,336],['Ziel',target,60,56,896,336],
    ['Minikarte',map,0,0,588,220],['Questtracker',tracker,18,0,672,252],
    ['Chatkante',chat,504,33,448,168],['Zusatzleiste',action,276,24,448,168],
    ['Greif',action,0,90,448,168],['Wyvern',wing,0,0,448,168],
    ['XP-Leiste',action,1750,90,448,168],
]
const sheetW=2104,sheetH=168+214*details.length
const cells=[0,Math.floor(frames/4),Math.floor(frames/2),frames-1]
const sheet=board(sheetW,sheetH,[
    text(32,54,31,white,'Skycoat    /    H02    /    Phasenvergleich',true),
    text(32,95,20,muted,'Ausschnitte der Originalaufnahmen mit Nebel auf dem Studiohintergrund'),
    ...cells.map((cell,k)=>text(216+466*k,142,21,blue,'Bild '+(cell+1)+' von '+frames,true)),
    ...details.map(([title],i)=>text(32,258+214*i,21,white,title,true)),
])
for(const [i,[, ...crop]] of details.entries()) for(const [k,cell] of cells.entries()) {
    view(sheetW,...crop,216+466*k,162+214*i,448,168,true)(sheet,0,cell)
}
png('Kontaktbogen',sheetW,sheetH,sheet)

if(!process.argv.includes('--still')) {
    const fps=30,seconds=2*Math.max(...panels.flatMap(([,src])=>src.planes.map(p=>p.seconds)))
    await encodeMovie(file('Nebel.mp4'),W+'x'+H,fps,Math.ceil(seconds*fps)+1,i=>render(i/fps))
}
