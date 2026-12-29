// Compare the native slide books using one trace from the packaged addons.
import {execFileSync} from 'node:child_process'
import {mkdirSync} from 'node:fs'
import assert from 'node:assert/strict'
import {master,reference} from '../action_studio.mjs'
import {actionBackground} from './action_preview.mjs'
import {compose,encodeMovie} from './profile_preview.mjs'

const out=process.argv[2]||'/tmp/skycoat-slides'
mkdirSync(out,{recursive:true})
const file=out+'/Skycoat-Schneerutschen'
const ref=reference(master.references[3]),fps=24
const bridge='from lupa.lua51 import LuaRuntime\nprint(LuaRuntime().execute("return assert(loadfile(\\"dev/previews/trace_action_winter.lua\\"))(24,6258,true,true,2,true)"))'
const trace=execFileSync(process.env.PYTHON||'python3',['-c',bridge],{encoding:'utf8',maxBuffer:8<<20})
const hud=[],vertical=[]
for(const frame of trace.slice(0,-1).split('\n')) {
    const row=[],bars=[]
    for(const entry of frame.split(';')) {
        if(!entry) continue
        const [key,path,x,y,...args]=entry.split(',')
        const anchor=ref.anchors[key]
        if(anchor) row.push([path,anchor.left/ref.px+Number(x),anchor.top/ref.px+Number(y),...args].join(','))
        else {
            assert(key==='actionbar4' || key==='actionbar5')
            bars.push([path,(key==='actionbar4'?50:0)+Number(x),y,...args].join(','))
        }
    }
    hud.push(row.join(';'))
    vertical.push(bars.join(';'))
}
assert.equal(hud.length,fps*20)
for(const list of [hud,vertical]) {
    assert(list[fps].includes('SlideLight,') && list[5*fps].includes('SlideMedium,'))
    assert(list[9*fps].includes('Slide,') && !list[13*fps].includes('Slide'))
    assert(list[16*fps].includes('Slide') && !list.at(-1))
}
const magick=(args,input)=>execFileSync('magick',args,{input,maxBuffer:24<<20})
const label=(x,y,n,s,color='#dfedfa')=>['-font','DejaVu-Sans-Bold','-pointsize',String(n),
    '-fill',color,'-annotate','+'+x+'+'+y,s]
const rgb=['-depth','8','rgb:-']
const W=1760,H=976
const bg=magick(['-size',W+'x'+H,'xc:#0a1726',
    ...label(40,38,19,'SKYCOAT    /    WINTER    /    V01','#96d4fb'),
    ...label(39,85,36,'Rutschender Schnee'),
    ...label(40,379,23,'Greif und linke Kanten'),
    ...label(755,379,23,'Leisten 1, 2 und 3'),
    ...label(1240,379,23,'Leisten 5 und 4'),
    ...label(40,952,18,'WoW Forever UI Studio    /    Originalaufnahme mit Skycoat-Texturen','#9cbcd2'),
    ...label(1240,952,18,'Technisches Raster ohne Spielgrafik','#9cbcd2'),...rgb])
const titles=[[0,'Leichter Wind'],[3.9,'Mäßiger Wind'],[7.8,'Starker Wind'],[11.7,'Windstille und Kälte'],[14,'Tauwetter'],[19.5,'Abgetaut']]
    .map(([t,s])=>({t,bytes:magick(['-size','620x75','xc:#0a1726','-gravity','East',
        ...label(1,0,30,s,'#96d4fb'),...rgb])}))
const {base,raw}=actionBackground(ref,2688,344,576,888)
const rawSize=['-size','2688x344',...rgb]
function panel(x,y,left,top,width,height,w,h) {
    const crop=width+'x'+height+'+'+(left-576)+'+'+(top-888)
    const image=magick([...rawSize,'-crop',crop,'+repage','-resize',w+'x'+h+'!',...rgb],base)
    const ratio=w/width
    assert.equal(ratio,h/height)
    const spec={w,h,ox:-left*ratio,oy:-top*ratio,px:ref.px*ratio}
    return {x,y,w,draw:i=>compose(i,image,hud,spec)}
}
const diagram=magick(['-size','480x520','xc:#101f30','-fill','#29445e',
    '-draw','rectangle 50,148 229,519 rectangle 250,148 429,519',
    ...label(123,356,42,'5','#91afc8'),...label(323,356,42,'4','#91afc8'),...rgb])
const panels=[panel(40,110,576,888,2688,344,1680,215),
    panel(40,395,605,929,345,260,690,520),
    panel(755,395,1780,929,230,260,460,520),
    {x:1240,y:395,w:480,draw:i=>compose(i,diagram,vertical,{w:480,h:520,px:4,ox:50,oy:148})}]
function render(i) {
    const image=Buffer.from(bg)
    function paste(bytes,w,x,y) {
        const pitch=w*3
        for(let j=0;j<bytes.length/pitch;j++) bytes.copy(image,3*((y+j)*W+x),j*pitch,(j+1)*pitch)
    }
    paste(titles.findLast(({t})=>i>=t*fps).bytes,620,1100,17)
    for(const p of panels) paste(p.draw(i),p.w,p.x,p.y)
    return image
}
const still=Math.round(8.42*fps)
magick(['-size',W+'x'+H,...rgb,'-strip',file+'.png'],render(still))
magick([...rawSize,'-strip',file+'-Studio.png'],compose(still,raw,hud,{w:2688,h:344,px:ref.px,ox:-576,oy:-888}))
if(!process.argv.includes('--still')) await encodeMovie(file+'.mp4',W+'x'+H,fps,hud.length,render)
