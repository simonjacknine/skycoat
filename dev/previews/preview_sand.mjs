// Run with the repository's Lua 5.1 bridge, ImageMagick and FFmpeg.
// The only source pixels are Forever UI Studio captures and packaged TGAs.
// Keep the green Studio proof separate from the keyed presentation.
import {mkdirSync,readFileSync} from 'node:fs'
import {execFileSync} from 'node:child_process'
import assert from 'node:assert/strict'
import {compose,encodeMovie,player} from './profile_preview.mjs'
import {target} from './target_preview.mjs'
import {master,reference} from '../action_studio.mjs'
import {actionBackground} from './action_preview.mjs'

const out=process.argv[2]||'/tmp/skycoat-sand'
mkdirSync(out,{recursive:true})
const fps=24,step=4*fps
const titles=['Feiner Sandstaub','Sandflug','Schwerer Sandsturm','Sturmböen','Wüstensturm','Windstille']
const captions=['Erste Körner auf den Kanten','Kleine Dünen in den Vertiefungen',
    'Dicke Auflagen und rieselnder Sand','Viel Wind bei wenig Auflage','Dichte Verwehungen an den Rändern',
    'Sand bleibt nur auf tragenden Kanten']
const count=step*titles.length
const read=path=>JSON.parse(readFileSync(path))
const {poses:weather,stages,frames:windFrames}=read('docs/art/Sand/master.json')
const samples=[weather.dust,weather.drift,weather.banks,weather.gale,weather.desert,[1,0]]
    .flatMap(pose=>Array(step).fill(pose))
for(const wet of [0,.08]) for(let i=1;i<=stages;i++) samples.push([i/stages,0,wet])
const transitions=process.argv.includes('--transitions')
if(transitions) {
    // Controlled film and mass ramps allow inspection of the thresholds in
    // a short reel. The native FlipBook clocks play at normal speed.
    samples.length=0
    for(let i=0;i<step*5;i++) {
        const u=(i%step)/step
        samples.push([
            [0,0,0,Math.min(1,.1+u)],
            [.83*u,Math.min(1,2*u),0,1-.6*u,false],
            [.83,1,0,.4,true],
            [.83,Math.max(0,1-3*u),u*.09,.4*(1-u),true],
            [.83*(1-u)**2,0,.09*(1-u),0],
        ][Math.floor(i/step)])
    }
}
const magick=(args,input)=>execFileSync('magick',args,{input,maxBuffer:40<<20})
const rgb=(w,h)=>['-size',w+'x'+h,'-depth','8','rgb:-']
const bars=reference(master.references[3])
const frames={}

function capture(scene,expect,ledges) {
    const bridge=`from lupa.lua51 import LuaRuntime
import sys, json
lua=LuaRuntime()
sys.stdout.write(lua.execute('return assert(loadfile("dev/previews/trace_sand.lua"))(...)',
    sys.argv[1],int(sys.argv[2]),lua.table_from(json.load(sys.stdin),recursive=True),6257))`
    const trace=execFileSync(process.env.PYTHON||'python3',['-c',bridge,scene,String(fps)],
        {input:JSON.stringify(samples),encoding:'utf8',maxBuffer:8<<20}).split(/\r?\n/)
    assert.equal(trace.length,samples.length)
    // Check each ledge separately, before combining the ring with the
    // minimap header or the action bars with their caps.
    const westCells=new Map(ledges.map(name=>['Sand/'+name+'D01',[]]))
    for (const key of expect) frames[key]=[]
    for(const [index,line] of trace.entries()) {
        const poses=Object.fromEntries(expect.map(key=>[key,[]]))
        assert(line||transitions,scene+' has no sand in frame '+index)
        for(const row of line.split(';').filter(Boolean)) {
            const [key,path,x,y,...args]=row.split(',')
            if(transitions && index>=2*step-1 && index<3*step && westCells.has(path)) {
                const cells=westCells.get(path)
                const [,,,cell,cols,rows]=args.map(Number)
                assert.equal(cols*rows,windFrames,path)
                assert.equal(cells.length,index-(2*step-1),path+' at sample '+index)
                cells.push(cell)
            }
            if(index>=count) assert(path.endsWith((index<count+stages?'D02P':'D03P')+((index-count)%stages+1)),path)
            const id=scene==='action'?'action':key==='minimapHeader'?'minimap':key
            const box=scene==='action'?bars.anchors[key]:key==='minimapHeader'?header:null
            const px=scene==='action'?bars.px:map.px
            const dx=box?box.left/px:0,dy=box?box.top/px:0
            poses[id].push([path,Number(x)+dx,Number(y)+dy,...args].join(','))
        }
        for(const key of expect) {
            const paths=poses[key]
            if(transitions) {
                if(scene==='weather' && index===step-1) assert(paths.some(row=>row.startsWith('Fog/')))
                frames[key].push(paths.join(';'))
                continue
            }
            assert(paths.length,key+' has no sand')
            const windy=samples[index][1]>0
            assert.equal(paths.some(row=>row.includes('D01')),windy,key+' wind')
            if(index<count) assert(paths.some(row=>row.includes('D02P')),key+' has no deposit')
            if(!windy && index<count) {
                assert(paths.every(row=>row.includes('D02P'+stages+',')),key+' lost its bank')
                if(index>count-step) assert.equal(paths.join(';'),frames[key].at(-1),key+' moved in still air')
            }
            frames[key].push(poses[key].join(';'))
        }
    }
    if(transitions) for(const [path,[east,...west]] of westCells) {
        // The last eastward interval finishes at the turn. At 24 fps the
        // same sheet must then hold or step back one cell, even at wrap.
        assert.equal(west.length,step,path)
        assert((west[0]-east+windFrames)%windFrames<=1,path+' at turn')
        assert.equal(new Set(west).size,windFrames,path)
        for(let i=1;i<step;i++)
            assert((west[i-1]-west[i]+windFrames)%windFrames<=1,path+' west at sample '+i)
    }
}

function studio(folder,left,top,w,h) {
    const dir='docs/art/'+folder+'/',ref=read(dir+'reference.json')
    const sample=ref.measurements?.['one-line']
    const studio=read(dir+(sample||ref).studioExport)
    const region=id=>studio.regions.find(r=>r.id===id).previewPx
    const px=studio.effectiveScale*studio.baseUnitToPixels
    // Both chat edges share the primary message frame origin.
    const chat=ref.rendererAnchor.frame==='ChatFrame1'
    const box=chat?studio.nativeFrameBounds.previewPx:region(sample?.headerArtStudioRegion||ref.rendererAnchor.studioRegion)
    const shot=sample?.original||ref.capture.original||ref.capture.originals[0]
    const raw=magick([dir+shot.filename,'-crop',w+'x'+h+'+'+left+'+'+top,'+repage','-depth','8','rgb:-'])
    const base=Buffer.from(raw)
    const zone=folder==='Minimap-Standardring' && region('zone')
    for(let i=0;i<base.length;i+=3) {
        const x=left+i/3%w,y=top+Math.floor(i/3/w)
        if(zone && x>=zone.left && x<zone.right && y>=zone.top && y<zone.bottom && raw[i+1]>147) continue
        if(chat && x>=1497 && x<1535 && (y>=929 && y<966 || y>=1182 && y<1221)) continue
        const green=raw[i+1]-Math.max(raw[i],raw[i+2])
        if(green<12) continue
        const a=Math.min(1,green/251)*(chat?1.45:1)
        const light=Math.exp(-(((i/3%w-w/2)/(w*.5))**2+((Math.floor(i/3/w)-h/2)/(h*.65))**2))
        base[i]=Math.min(255,raw[i]+a*(8+13*light))
        base[i+1]=Math.min(255,raw[i+1]-green+a*(17+22*light))
        base[i+2]=Math.min(255,raw[i+2]+a*(30+31*light))
    }
    return {base,raw,w,h,px,ox:box.left-left,oy:box.top-top,region,box}
}
const map=studio('Minimap-Standardring',1600,758,640,640)
const header={left:map.region('header').left-map.box.left,top:map.region('header').top-map.box.top}
const tracker=studio('QuestTracker-PrimaryHeader-C60',1590,906,660,330)
const chat=studio('ChatFrame1-RightRail',1440,840,960,480)
const action={...actionBackground(bars,2816,400,512,880),w:2816,h:400,ox:-512,oy:-880,px:bars.px}
capture(transitions?'weather':'hud',['player','target','minimap','tracker'],['Player','Target','Ring','Header','Tracker'])
capture('action',['action'],['Grid','GridB','Left','Right'])
capture('chat',['chat'],['Sill'])

const sources={
    player:[player,0,24,896,448],target:[target,68,24,896,448],
    minimap:[map,0,0,640,640],tracker:[tracker,0,0,660,330],chat:[chat,0,0,960,480],
    action:[action,0,0,2816,400],detail:[action,56,30,896,340,'action'],
    rail:[chat,714,32,246,322,'chat'],gryphon:[action,36,22,508,322,'action']
}
function tile(key,w,proof=false) {
    const [src,l,t,width,height,track=key]=sources[key]
    const scale=w/width,h=Math.round(height*scale)
    const base=magick([...rgb(src.w,src.h),'-crop',width+'x'+height+'+'+l+'+'+t,'+repage',
        '-resize',w+'x'+h+'!','-depth','8','rgb:-'],proof?src.raw:src.base)
    const geom={w,h,ox:(src.ox-l)*scale,oy:(src.oy-t)*scale,px:src.px*scale}
    return (back,stride,index,x,y)=>{
        const image=compose(index,base,frames[track],geom)
        for(let i=0;i<h;i++) image.copy(back,((y+i)*stride+x)*3,i*w*3,(i+1)*w*3)
    }
}
const gold='#ecc28a',paper='#f4f4ef',secondary='#a9bed0'
const typeface=font=>process.platform==='win32'
    ? {'Sans-Regular':'Segoe-UI','Sans-Bold':'Segoe-UI-Bold','Serif-Bold':'Georgia-Bold'}[font]
    : '/usr/share/fonts/truetype/noto/Noto'+font+'.ttf'
const label=(x,y,size,color,text,font='Sans-Regular')=>[
    '-font',typeface(font),'-pointsize',String(size),
    '-fill',color,'-annotate','+'+x+'+'+y,text]
const board=(w,h,...labels)=>magick(['-size',w+'x'+h,'xc:#091522',...labels.flat(),'-depth','8','rgb:-'])
const number=i=>'0'+(i+1)
if(transitions) {
    const {renderTransitions}=await import('./weather_proof.mjs')
    await renderTransitions({out,step,fps,tile,board,label,magick,rgb})
    process.exit(0)
}
function sheet() {
    const w=50+570*titles.length,h=2460
    const rows=[['player','SPIELER',228],['target','ZIEL',548],['minimap','MINIKARTE',868],
        ['tracker','QUESTTRACKER',1468],['chat','CHATFENSTER',1788],['action','AKTIONSLEISTE',2108],
        ['detail','GREIF UND LEISTENKANTE',2228]]
    const back=board(w,h,
        label(31,60,37,paper,'Skycoat   /   Sand und Sandsturm','Serif-Bold'),
        label(w-580,58,22,secondary,'Forever UI Studio    ·    Offline-Vorschau'),
        ...titles.flatMap((title,i)=>[label(31+i*570,135,38,gold,number(i),'Serif-Bold'),
            label(105+i*570,134,30,paper,title,'Sans-Bold'),label(31+i*570,173,22,secondary,captions[i])]),
        ...rows.map(([,text,y])=>label(32,y-11,19,gold,text,'Sans-Bold')))
    for(const [key,,y] of rows) {
        const draw=tile(key,560)
        for(let i=0;i<titles.length;i++) draw(back,w,i*step+Math.round(.92*fps),30+i*570,y)
    }
    magick([...rgb(w,h),'-strip',out+'/Skycoat-Sand-Vergleich.png'],back)
}
sheet()

function proof() {
    const w=stages*432+48,h=3340
    const rows=[['player','SPIELER',134],['target','ZIEL',384],['minimap','MINIKARTE',634],
        ['tracker','QUESTTRACKER',1096],['chat','CHATFENSTER',1346],['action','AKTIONSLEISTE',1596]]
    const back=board(w,h,...['D02    Trockener Sand','D03    Feuchter Sand'].flatMap((title,j)=>{
        const top=j*1668
        return [label(28,top+49,32,paper,title,'Serif-Bold'),
            label(w-630,top+49,22,secondary,'Forever UI Studio    ·    Originalhintergrund'),
            ...Array.from({length:stages},(_,i)=>label(28+432*i,top+91,22,paper,'Stufe '+(i+1),'Sans-Bold')),
            ...rows.map(([,text,y])=>label(28,top+y-9,18,gold,text,'Sans-Bold'))]
    }))
    for(const [key,,y] of rows) {
        const draw=tile(key,424,true)
        for(let i=0;i<stages*2;i++) draw(back,w,count+i,28+i%stages*432,y+(i>=stages?1668:0))
    }
    magick([...rgb(w,h),'-strip',out+'/Skycoat-Sand-Studio.png'],back)
}
proof()

const w=1920,h=1080
const tiles=[['player',44,140,600],['target',44,452,600],['minimap',654,140,612],
    ['tracker',1276,140,600],['chat',1276,452,600],['action',44,764,1832]]
    .map(([key,x,y,width])=>[tile(key,width),x,y])
const cards=titles.map((title,i)=>board(w,h,
    label(44,43,20,gold,'SKYCOAT     /     SAND UND SANDSTURM','Sans-Bold'),
    label(42,109,48,gold,number(i),'Serif-Bold'),
    label(133,109,46,paper,title,'Serif-Bold'),
    label(1110,99,26,secondary,captions[i]),
    label(44,1061,18,secondary,'Forever UI Studio    ·    Offline-Vorschau    ·    Originale Spieltexturen'),
    ...titles.map((_,j)=>label(1410+80*j,1060,19,i===j?gold:secondary,number(j),'Sans-Bold'))))
const frame=index=>{
    const i=Math.floor(index/step)
    const back=Buffer.from(cards[i])
    for(const [draw,x,y] of tiles) draw(back,w,index,x,y)
    for(let k=0;k<titles.length;k++) for(let y=1051;y<1055;y++) for(let x=0;x<38;x++)
        back.writeUIntBE(index>=step*(k+x/38)?0xecc28a:0x314865,((y*w+1441+80*k+x)*3),3)
    return back
}
await encodeMovie(out+'/Skycoat-Sand.mp4',w+'x'+h,fps,count,frame)

// Two real Studio crops, using exactly the last eight seconds of the trace.
const rail=tile('rail',492),gryphon=tile('gryphon',1016)
const details=titles.slice(-2).map(title=>board(1600,900,
    label(36,60,37,paper,title,'Serif-Bold'),
    label(36,121,22,gold,'RECHTE CHATKANTE','Sans-Bold'),
    label(548,121,22,gold,'GREIF UND LEISTENKANTE','Sans-Bold'),
    label(36,852,22,secondary,'Forever UI Studio    ·    Offline-Vorschau    ·    Ausschnitte in doppelter Größe')))
await encodeMovie(out+'/Skycoat-Sand-Details.mp4','1600x900',fps,2*step,i=>{
    const back=Buffer.from(details[Math.floor(i/step)])
    rail(back,1600,count-2*step+i,36,146)
    gryphon(back,1600,count-2*step+i,548,146)
    return back
})
