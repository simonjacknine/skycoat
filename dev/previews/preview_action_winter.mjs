// Use the four untouched Studio captures. For the presentation only, key the
// green canvas onto slate. The proof keeps the original green and pixel scale.
import {execFileSync} from 'node:child_process'
import {mkdirSync} from 'node:fs'
import assert from 'node:assert/strict'
import {master,reference} from '../action_studio.mjs'
import {compose,encodeMovie} from './profile_preview.mjs'
import {actionBackground} from './action_preview.mjs'

const out=process.argv[2]||'/tmp/skycoat-action'
mkdirSync(out,{recursive:true})
const fps=24,w=2688,h=344,left=576,top=888
const at=t=>Math.round(t*fps)
const seeds=[6261,6259,6257,6258]
const labels=['Nur Hauptleiste    ·    EXP volle Breite','Leiste 2 links    ·    EXP rechts',
    'Leiste 3 rechts    ·    EXP links','Leisten 2 und 3    ·    EXP-Wetter pausiert']
const image=(args,input)=>execFileSync('magick',args,{input,maxBuffer:32<<20})
const rawArgs=(width,height)=>['-size',width+'x'+height,'-depth','8','rgb:-']
function png(name,bytes,height=h,width=w) {
    image([...rawArgs(width,height),'-strip',out+'/Skycoat-ActionBar-'+name+'.png'],bytes)
}
function banner(title,subtitle) {
    return image(['-size',w+'x64','xc:#0a1929','-font','DejaVu-Sans-Bold','-fill','#e8f4ff',
        '-pointsize','32','-annotate','+58+44',title,'-font','DejaVu-Sans','-fill','#a3cbe9',
        '-pointsize','29','-gravity','East','-annotate','+58+0',subtitle,'-depth','8','rgb:-'])
}
function capture(ref,seed) {
    const bridge='from lupa.lua51 import LuaRuntime\nimport sys\nprint(LuaRuntime().execute("return assert(loadfile(\\"dev/previews/trace_action_winter.lua\\"))(...)",'+
        'int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]=="1", sys.argv[4]=="1"))'
    const {anchors,px}=ref
    const result=execFileSync(process.env.PYTHON||'python3',['-c',bridge,String(fps),String(seed),
        anchors.actionbar2?'1':'0',anchors.actionbar3?'1':'0'],{encoding:'utf8',maxBuffer:4<<20})
    const frames=result.slice(0,-1).split('\n').map(line=>!line?'':line.split(';').map(pose=>{
        const [key,path,x,y,...args]=pose.split(',')
        const box=anchors[key]
        return [path,box.left/px+Number(x),box.top/px+Number(y),...args].join(',')
    }).join(';'))
    assert.equal(frames.length,20*fps)
    assert(!frames[0] && !frames.at(-1))
    assert(frames[at(1)].includes('MainI01Full'))
    assert(frames[at(5)].includes('MainS02Grow'))
    assert(frames[at(10)].includes('MainS02Full') && !frames[at(10)].includes('Slide'))
    assert.equal(frames[at(12)].includes('GridW02'),!!(anchors.actionbar2||anchors.actionbar3))
    assert(frames[at(12)].includes('S04Slide') && frames[at(16)].includes('MainR05Thaw'))
    const {raw,base}=actionBackground(ref,w,h,left,top)
    const render=(n,proof=false)=>compose(n,proof?raw:base,frames,{w,h,px,ox:-left,oy:-top})
    const holds=frames[at(10)]
    const xp=holds.split(';').filter(pose=>pose.startsWith('ActionBar/XP') && pose.includes('S02Full'))
    assert.equal(xp.length,anchors.actionbar2 && anchors.actionbar3 ? 0 : 1)
    if(xp.length) {
        const [path,x,,width]=xp[0].split(',')
        const side=anchors.actionbar2?'Right':anchors.actionbar3?'Left':''
        const full=master.surfaces.XP.ui[0]
        assert(path.startsWith('ActionBar/XP'+side+'S02Full'))
        assert.equal(Number(width),side?full/2:full)
        assert.equal(Number(x),anchors.xp.left/px+(side==='Right'?full/2:0))
    }
    render.main=holds.match(/MainS02Full(V\d\d)?,/)[1]||'V01'
    render.grids=Array.from(holds.matchAll(/GridS02Full(V\d\d)?,/g),m=>m[1]||'V01')
    return render
}
const refs=master.references.map(reference)
const scenes=refs.map((ref,i)=>capture(ref,seeds[i]))
const headings=scenes.map((scene,i)=>{
    assert.equal(scene.main,'V0'+(i+1))
    const extra=scene.grids.length?'    ·    Zusatz '+scene.grids.join(' / '):''
    return banner('0'+(i+1)+'    '+labels[i],'Hauptleiste '+scene.main+extra+'    ·    Seed '+seeds[i])
})
const height=4*(h+64)
function sheet(index,proof=false) {
    return Buffer.concat(scenes.flatMap((scene,i)=>[headings[i],scene(index,proof)]))
}
png('Varianten',sheet(at(10)),height)
png('Studio',sheet(at(10),true),height)
// Compare all four snow shapes at the same scale on the left-hand row.
const strips=[6257,6260,6258,6261].flatMap((seed,i)=>{
    const render=capture(refs[1],seed)
    assert.equal(render.grids[0],'V0'+(i+1))
    const row=image([...rawArgs(w,h),'-crop','1344x148+116+38','+repage','-depth','8','rgb:-'],render(at(10)))
    const title=image(['-size','1344x56','xc:#0a1929','-font','DejaVu-Sans-Bold','-fill','#e8f4ff',
        '-pointsize','26','-annotate','+60+37','ActionBar 2    /    '+render.grids[0],
        '-gravity','East','-annotate','+60+0','Seed '+seed,'-depth','8','rgb:-'])
    return [title,row]
})
png('Schneedecken',Buffer.concat(strips),4*204,1344)
const phases=[[1,'Reif'],[5,'Aufbau'],[10,'Tiefschnee'],[12,'Verwehungen'],[16.8,'Tauwetter']]
const last=scenes.at(-1)
png('Verlauf',Buffer.concat(phases.flatMap(([t,title])=>[
    banner(title,'Beide Zusatzleisten    ·    Seed '+seeds.at(-1)),last(at(t))
])),phases.length*(h+64))
if(!process.argv.includes('--still')) {
    await encodeMovie(out+'/Skycoat-ActionBar-Winter.mp4',w+'x'+height,fps,20*fps,sheet)
}
