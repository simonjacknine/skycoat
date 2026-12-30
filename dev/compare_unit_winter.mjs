// Compare two local checkouts of Skycoat with identical Studio references.
// node dev/compare_unit_winter.mjs /path/to/old-checkout /tmp/skycoat-compare
import {execFileSync} from 'node:child_process'
import {mkdirSync,writeFileSync} from 'node:fs'
import {resolve} from 'node:path'
import {fileURLToPath} from 'node:url'
import assert from 'node:assert/strict'
import {target} from './previews/target_preview.mjs'
import {player,compose as render} from './previews/profile_preview.mjs'

const [baseline,dest]=process.argv.slice(2)
assert(baseline && dest,'Specify a reference checkout and an output directory')
const repo=process.cwd(),out=resolve(dest)
const geometry={player,target}
const lua=fileURLToPath(new URL('./previews/trace_unit_winter.lua',import.meta.url))
mkdirSync(out,{recursive:true})

function trace(seed,full=false) {
    const script=`from lupa.lua51 import LuaRuntime
import sys
from pathlib import Path
script = Path(sys.argv[1])
runtime = LuaRuntime()
# Share the test client across revisions, but read each revision's own TOCs.
runtime.globals().fixture = (script.parents[1] / "tests").as_posix()
runtime.execute("""
    local original=dofile
    function dofile(path)
        if path:sub(1,6)=="tests/" then path=fixture..path:sub(6) end
        return original(path)
    end
""")
print(runtime.execute(script.read_text(encoding="utf-8"),int(sys.argv[2]),sys.argv[3]=='full'))`
    const rows=execFileSync(process.env.PYTHON||'python3',
        ['-c',script,lua,String(seed),full?'full':'thaw'],{encoding:'utf8',maxBuffer:8<<20})
    return rows.trimEnd().split('\n').map(line=>{
        const [tick,snow,player,target,p,t]=line.split('|')
        return {seconds:Number(tick)/10,snow:Number(snow),player,target,writes:{player:+p,target:+t}}
    })
}

// Paint one black layer at half opacity over white at quarter-UI sample points.
// The 20% alpha threshold maps to exactly 229.5 before channel rounding.
function contact(compose,key,poses) {
    const geom={ox:.5,oy:48.5,px:4,w:792,h:349}
    const white=Buffer.alloc(geom.w*geom.h*3,255)
    function mask(pattern) {
        const pose=poses.split(';').find(s=>pattern.test(s.split(',')[0]))
        assert(pose,pattern.source)
        const fields=pose.split(',')
        fields[5]=Number(fields[5])/2
        fields.fill(0,9)
        return compose(0,white,[fields.join(',')],geom)
    }
    const cover=mask(/S02/),pocket=mask(/S03/),lip=mask(/Lip/)
    let triple=0,gap=0
    for(let i=0;i<geom.w;i++){
        let bank=false,inside=false
        for(let j=0;j<geom.h;j++){
            const offset=(i+j*geom.w)*3
            if(cover[offset]<230) {
                bank=true
                if(lip[offset]<230 && pocket[offset]<230) triple++
            }
            if(j/4-12>5.4 && j/4-12<15.4 && lip[offset]<230) inside=true
        }
        if(i/4>=63.25 && i/4<=73.5 && inside && !bank) gap++
    }
    return key==='player'?{tripleOverlapUI2:triple/16}:{unsupportedLipInWindGapUI:gap/4}
}

function difference(before,after,highlight) {
    let count=0
    for(let i=0;i<after.length;i+=3) {
        const changed=Math.max(Math.abs(after[i]-before[i]),Math.abs(after[i+1]-before[i+1]),
            Math.abs(after[i+2]-before[i+2]))>=24
        if(changed) count++
        if(highlight){
            highlight[i]=changed?255:after[i]*.47
            highlight[i+1]=changed?178:after[i+1]*.52
            highlight[i+2]=changed?61:after[i+2]*.59
        }
    }
    return count
}

function save(key,name,rgb) {
    const {w,h}=geometry[key]
    const path=out+'/'+name+'.png'
    execFileSync('magick',['-size',w+'x'+h,'-depth','8','rgb:-','-strip',path],{input:rgb})
    return path
}

async function measure(dir,version) {
    // Separate module instances prevent the TGA cache leaking across checkouts.
    process.chdir(dir)
    try{
        const {compose}=await import('./previews/profile_preview.mjs?'+version)
        const result={},rows=trace(6257)
        assert.equal(rows[0].seconds,11.4)
        assert.equal(rows[1].seconds,11.5)
        for(const [key,g] of Object.entries(geometry)){
            const seed=key==='player'?6257:6258
            const pose=trace(seed,true).find(r=>r.seconds===150)[key]
            assert.match(pose,key==='player'?/S02V01Full/:/S02FullV02/)
            const name='Skycoat-'+key+'-'+version
            save(key,name,compose(0,g.base,[pose],g))
            save(key,name+'-Studio',compose(0,g.raw,[pose],g))
            let last=compose(0,g.base,[rows[0][key]],g)
            const changes=[]
            for(const r of rows.slice(1)){
                const frame=compose(0,g.base,[r[key]],g)
                const highlight=r.seconds===11.5?Buffer.alloc(frame.length):null
                const pixels=difference(last,frame,highlight)
                if(highlight) save(key,name+'-Differenz',highlight)
                changes.push({seconds:r.seconds,snow:r.snow,pixels})
                last=frame
            }
            const laterPeak=changes.slice(1).reduce((a,b)=>a.pixels>=b.pixels?a:b)
            const calls=i=>rows.at(i).writes[key]-rows[0].writes[key]
            result[key]={full:{seed,...contact(compose,key,pose)},first:changes[0],
                staticSetTexture:{atFirstThaw:calls(1),from11_4to151:calls(-1)},
                laterPeak,lastSnow:changes.find(row=>row.snow===0),changes}
        }
        return result
    } finally {process.chdir(repo)}
}

const before=await measure(resolve(baseline),'vorher')
const after=await measure(repo,'nachher')
writeFileSync(out+'/Skycoat-Rahmen-Messwerte.json',JSON.stringify({seed:6257,threshold:24,before,after},null,2)+'\n')
for(const version of [before,after]) for(const key in geometry){
    const {full,first,laterPeak,lastSnow,staticSetTexture}=version[key]
    console.log(key,full,first,laterPeak,lastSnow,staticSetTexture)
}

// One comparison sheet. Both sides use exactly the same crop and output scale.
const sheet=['-size','1728x2208','xc:#08131f']
const regular='/usr/share/fonts/truetype/dejavu/DejaVuSans'
const mint='#89e2da',gold='#ffd08c',text='#eaf3ff',muted='#a3bdd4'
function label(x,y,size,title,color=text,bold=false) {
    sheet.push('-font',regular+(bold?'-Bold':'')+'.ttf','-pointsize',String(size),
        '-fill',color,'-annotate','+'+x+'+'+y,title)
}
function rule(x,y,width,color='#27415a',height=2) {
    sheet.push('-fill',color,'-draw','rectangle '+x+','+y+' '+(x+width-1)+','+(y+height-1))
}
function inset(key,source,x,y,cx,cy,uiWidth,w,h) {
    const g=geometry[key],cw=Math.round(g.px*uiWidth),ch=Math.round(cw*h/w)
    const left=Math.round(g.ox+g.px*cx-cw/2),top=Math.round(g.oy+g.px*cy-ch/2)
    assert(left>=0 && top>=0 && left+cw<=g.w && top+ch<=g.h)
    sheet.push('(',source,'-crop',cw+'x'+ch+'+'+left+'+'+top,'+repage','-resize',w+'x'+h+'!',')',
        '-geometry','+'+x+'+'+y,'-composite')
}
const fmt=n=>n.toLocaleString('de-DE',{maximumFractionDigits:1})
label(56,60,24,'SKYCOAT     /     WINTERPALETTEN',mint,true)
label(1302,60,21,'STUDIO   ·   IMMERSIV',muted,true)
label(56,135,58,'Schnee und Eis am Rahmen',text,true)
rule(56,168,1616)
for(const [col,name] of ['vorher','nachher'].entries()){
    const x=56+821*col,accent=col?mint:gold
    const result=col?after:before
    label(x,227,29,col?'Neue Paletten':'Vorher',accent,true)
    for(const [row,key] of ['player','target'].entries()){
        const y=260+row*650,src=out+'/Skycoat-'+key+'-'+name
        const title=row?'TargetFrame   ·   C60   /   V02':'PlayerFrame   /   V01'
        label(x,y+21,25,title,text,true)
        label(x+552,y+21,21,row?'Seed 6258':'Seed 6257',muted)
        inset(key,src+'.png',x,y+40,97,36,226,795,368)
        inset(key,src+'.png',x,y+418,row?68:49,row?9:5,94,795,152)
        const m=result[key].full
        label(x,y+608,22,row?'Windlücke   ·   Innenlippe auf '+fmt(m.unsupportedLipInWindGapUI)+' von 10,5 UI-Einheiten':
            'Gesamter Rahmen   ·   Drei Schneelagen auf '+fmt(m.tripleOverlapUI2)+' UI²',muted)
    }
}
rule(56,1556,1616)
label(56,1624,39,'Erstes Tauwasser',text,true)
label(1210,1621,23,'11,4 → 11,5 s    ·    Seed 6257',muted)
label(56,1673,24,'Orange markiert die Bildpunkte, die sich beim Wechsel in die Schmelze deutlich verändern.',muted)
for(const [col,name] of ['vorher','nachher'].entries()){
    const x=56+821*col
    label(x,1731,24,col?'Neue Paletten':'Vorher',col?mint:gold,true)
    for(const [row,key] of ['player','target'].entries()){
        const left=x+row*405,stats=(col?after:before)[key]
        inset(key,out+'/Skycoat-'+key+'-'+name+'-Differenz.png',left,1755,97,36,226,390,182)
        label(left,1976,21,(row?'Target':'Player')+'   ·   '+fmt(stats.first.pixels)+' Pixel',text,true)
    }
}
rule(56,2020,1616)
label(56,2074,22,'Oben nach 150 s Schneefall. Unten nach 9,5 s Schneefall bei −12 °C und anschließendem Wechsel in einen warmen Raum.',muted)
label(56,2115,22,'Die Bildmessung zählt Änderungen ab 24 von 255 Stufen in mindestens einem RGB-Kanal. Brüche und Partikel sind aus.',muted)
label(56,2156,22,'Offline-Vorschau auf den Studio-Referenzen. Das leere Zielporträt und das Grün der Leisten stammen aus der Vorlage.',muted)
execFileSync('magick',[...sheet,'-depth','8','-strip',out+'/Skycoat-Rahmenvergleich.png'])

// Show the new palettes at several points in a second, uninterrupted run.
sheet.length=0
sheet.push('-size','1728x2376','xc:#08131f')
label(56,60,24,'SKYCOAT     /     WINTERPALETTEN',mint,true)
label(56,135,58,'Aufbau und Schmelze',text,true)
rule(56,168,1616)
const captions=['Erste Taschen','Aufbau','Volle Decke','Tauwetter','Rückzug','Letzte Reste']
for(const [col,key] of ['player','target'].entries()) {
    const g=geometry[key],seed=after[key].full.seed,x=340+677*col
    label(x,227,29,(col?'TargetFrame   ·   C60   /   V02':'PlayerFrame   /   V01'),mint,true)
    label(x+519,225,21,'Seed '+seed,muted)
    const stages=trace(seed,true)
    assert.equal(stages.length,captions.length)
    for(const [index,sample] of stages.entries()) {
        const y=260+index*332
        if(!col) {
            label(56,y+106,23,captions[index],text,true)
            label(56,y+157,29,fmt(100*sample.snow)+' %% Schnee',index<3?mint:gold,true)
            label(56,y+204,22,fmt(sample.seconds)+' s',muted)
        }
        const path=save(key,'Skycoat-'+key+'-Stufe'+index,render(0,g.base,[sample[key]],g))
        inset(key,path,x,y,97,36,226,655,310)
    }
}
rule(56,2260,1616)
label(56,2302,22,'150 s starker Schneefall bei −12 °C, dann Innenraum bei +20 °C. Die Prozentwerte zeigen die Schneemenge im Modell.',muted)
label(56,2342,22,'Studio-Referenzen mit statischen Schichten der Stufe Immersiv. Bewegte Partikel und Brüche sind ausgeblendet.',muted)
execFileSync('magick',[...sheet,'-depth','8','-strip',out+'/Skycoat-Rahmenverlauf.png'])
