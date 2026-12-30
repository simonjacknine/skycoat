// Render the shipped poses over protected areas, without fabricating a
// Studio capture. The trace uses actual anchors and the Skycoat driver.
import assert from 'node:assert/strict'
import {execFileSync} from 'node:child_process'
import {mkdirSync,readFileSync} from 'node:fs'
import {compose,encodeMovie} from './profile_preview.mjs'

const out=process.argv[2]||'/tmp/skycoat-vertical'
mkdirSync(out,{recursive:true})
const file=out+'/Skycoat-ActionBar-Vertikal'
const master=JSON.parse(readFileSync('docs/art/ActionBar-Vertikal/master.json'))
const [barW,barH]=master.ui,stride=barW+master.grid.pairGap
const w=1440,h=1000,fps=24,at=t=>Math.round(t*fps)
function trace(columns) {
    const bridge='from lupa.lua51 import LuaRuntime\nimport sys\nprint(LuaRuntime().execute("return assert(loadfile(\\"dev/previews/trace_action_winter.lua\\"))(...)",'+
        'int(sys.argv[1]), 6257, False, False, int(sys.argv[2])))'
    const result=execFileSync(process.env.PYTHON||'python3',['-c',bridge,String(fps),String(columns)],
        {encoding:'utf8',maxBuffer:4<<20})
    const frames=result.slice(0,-1).split('\n').map(line=>!line?'':line.split(';').map(pose=>{
        const [key,path,x,...args]=pose.split(',')
        const offset=columns===2 && key==='actionbar4'?stride:0
        return [path,offset+Number(x),...args].join(',')
    }).join(';'))
    assert.equal(frames.length,20*fps)
    assert(!frames[0] && !frames.at(-1))
    for(const [t,name] of [[1,'I01Full'],[5,'S02Grow'],[7,'S01'],[10,'S02Full'],[12,'W02'],[17,'R05Thaw']]) {
        assert.equal(frames[at(t)].split(';').filter(p=>p.includes(name)).length,3*columns)
    }
    return frames
}
const solo=trace(1),pair=trace(2)
const ice='#95d8fd',pale='#e6f4ff',muted='#a3bdd3',ground='#0c1928',plane='#1b354d'
const magick=(args,input)=>execFileSync('magick',args,{input,maxBuffer:18<<20})
const rect=(x,y,r,b,fill)=>['-fill',fill,'-draw','rectangle '+[x,y,r,b].join(',')]
const label=(x,y,size,text,fill=pale,bold=false)=>['-font',bold?'DejaVu-Sans-Bold':'DejaVu-Sans',
    '-pointsize',String(size),'-fill',fill,'-annotate','+'+x+'+'+y,text]
const img=(args)=>magick(['-size',w+'x'+h,'xc:'+ground,...args,'-depth','8','rgb:-'])
const png=(name,bytes)=>magick(['-size',w+'x'+h,'-depth','8','rgb:-','-strip',file+name+'.png'],bytes)
const views=[{ox:108,oy:205,px:1.25,frames:solo},{ox:281,oy:205,px:1.25,frames:pair},
    {ox:556,oy:495,px:8,frames:pair}]
const bars=views.flatMap(({ox,oy,px,frames})=>{
    const large=px===8
    return (frames===solo?[4]:[5,4]).flatMap(n=>{
        const x=ox+(frames===pair && n===4?stride*px:0)
        const right=x+barW*px-1,bottom=large?907:oy+barH*px-1
        return [...rect(x,oy,right,bottom,'#39566e'),...rect(x+1,oy+1,right-1,bottom-1,plane),
            ...label(x+barW*px/2-(large?18:8),large?710:560,large?52:24,String(n),'#87a8c0',true)]
    })
})
const base=img([
    ...label(50,45,19,'SKYCOAT    /    WINTER    /    V01',ice,true),
    ...label(48,96,39,'Vertikale Aktionsleisten',pale,true),
    ...rect(50,119,1390,120,'#36516b'),...rect(462,143,463,905,'#2b4157'),
    ...label(62,157,20,'Leiste 4',muted,true),...label(262,157,20,'Leisten 4 + 5',muted,true),
    ...label(510,157,20,'Kopf und Innenkanten',muted,true),
    ...label(1238,157,18,'Detail  8×',ice,true),...bars,
    ...rect(0,919,1439,999,ground),...rect(50,928,1390,929,'#36516b'),
    ...rect(51,952,73,974,plane),...label(87,971,20,'Schutzfläche der Tasten',muted),
    ...label(451,971,20,'1 UI-Einheit bleibt frei',ice),
    ...label(891,971,20,'Technische Vorschau ohne Spielgrafik',muted)
])
const stages=[[0,'Reif'],[1,'Schneefall'],[1.8,'Schneeaufbau'],[9,'Kalte Schneedecke'],
    [11,'Verwehungen'],[14,'Tauwetter'],[19.5,'Abgetaut']].map(([time,text])=>({
    start:at(time),badge:magick(['-size','480x84','xc:'+ground,'-gravity','East',
        ...label(4,0,29,text,ice,true),'-depth','8','rgb:-'])
}))
function render(i) {
    let rgb=base
    for(const view of views) rgb=compose(i,rgb,view.frames,{w,h,...view})
    // Clip the panels to keep the labels clear of falling particles.
    base.copy(rgb,0,0,166*w*3)
    base.copy(rgb,908*w*3,908*w*3)
    const {badge}=stages.findLast(s=>i>=s.start)
    for(let y=0;y<84;y++) badge.copy(rgb,((y+19)*w+917)*3,y*1440,(y+1)*1440)
    return rgb
}
png('',render(at(10)))
// Same poses against light and dark backings for checking the alpha edges.
const phases=[[1,'Reif'],[4.4,'Aufbau'],[7,'Schneefall'],[10,'Volle Auflage'],[12,'Wind'],[16.8,'Tauwetter']]
const proof=phases.map(([t,name],i)=>{
    const x=(i%2)*720,y=Math.floor(i/2)*330
    const light=i>=4
    const canvas=magick(['-size','720x330','xc:'+(light?'#e4e9ef':ground),
        ...label(48,40,22,name,light?ground:ice,true),
        ...[75,375].flatMap(a=>rect(a,224,a+269,329,light?'#aabaca':plane)),'-depth','8','rgb:-'])
    const row=compose(at(t),canvas,pair,{w:720,h:330,ox:75,oy:224,px:6})
    canvas.copy(row,0,0,2160*52)
    return {x,y,row}
})
const sheet=Buffer.alloc(w*h*3)
for(const {x,y,row} of proof) for(let j=0;j<330;j++) row.copy(sheet,((y+j)*w+x)*3,j*2160,(j+1)*2160)
png('-Verlauf',sheet)
if(!process.argv.includes('--still')) await encodeMovie(file+'.mp4',w+'x'+h,fps,pair.length,render)
