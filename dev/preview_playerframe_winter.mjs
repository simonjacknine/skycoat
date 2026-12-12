// Run from the repository root. See docs/art/PlayerFrame-Winter/README.md.
import {capture,player,compose as render} from './profile_preview.mjs'
import { mkdirSync, writeFileSync } from 'node:fs'
import { execFileSync, spawn } from 'node:child_process'
import { once } from 'node:events'
const out = process.argv[2] || '/tmp/skycoat-winter'
mkdirSync(out,{recursive:true})
const fps=24, seed=Number(process.argv[3] || 6257)
const {base,raw,w,h}=player
const compose=(frame,back=base,frames=trace)=>render(frame,back,frames)
const surface=process.argv.includes('--surface')
const trace=capture(fps,seed,false,false,surface?'surface':'winter')
const early=capture(fps,seed,true,false,surface?'surface':'winter')
writeFileSync(out+'/trace.txt',trace.join('\n'))
function snapshot(name,t,bg,frames) {
    execFileSync('magick',['-size',w+'x'+h,'-depth','8','rgb:-','-strip',out+'/'+name+'.png'],
        {input:compose(Math.round(fps*t),bg,frames)})
}
async function movie(name,poses) {
    const encoder=spawn('ffmpeg',['-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',w+'x'+h,
        '-r',fps,'-i','-','-an','-vcodec','libx264','-preset','medium','-crf','15','-pix_fmt','yuv420p',
        '-movflags','+faststart',out+'/'+name+'.mp4'],{stdio:['pipe','inherit','inherit']})
    for(let i=0;i<poses.length;i++){
        if(!encoder.stdin.write(compose(i,base,poses))) await once(encoder.stdin,'drain')
    }
    encoder.stdin.end()
    if((await once(encoder,'close'))[0]!==0) throw Error('ffmpeg failed')
}

function board(filename,title,prefix,labels,note='Offline-Vorschau    ·    Seed '+seed) {
    const regular='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
    const bold='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
    const args=['-size','1344x1280','xc:#09121f']
    function label(x,y,size,font,color,content) {
        args.push('-font',font,'-pointsize',String(size),'-fill',color,'-annotate','+'+x+'+'+y,content)
    }
    label(42,44,18,bold,'#87cfe7','SKYCOAT    /    PLAYERFRAME')
    label(42,91,36,bold,'#f3f8ff',title)
    label(977,89,18,regular,'#a8bcd2',note)
    for (const [i,text] of labels.entries()) {
        const x=40+644*(i%2), y=126+376*Math.floor(i/2)
        const crop=prefix==='I05-'?'502x292+394+76':'896x440+0+30'
        args.push('(',out+'/'+prefix+(i+1)+'.png','-crop',crop,'+repage','-resize','620x310',')',
            '-geometry','+'+x+'+'+(y+36),'-composite')
        label(x+2,y+20,19,bold,'#87cfe7','0'+(i+1))
        label(x+52,y+20,21,regular,'#e1edf9',text)
    }
    execFileSync('magick',[...args,'-strip','-depth','8',out+'/'+filename+'.png'])
}
if(surface) {
    snapshot('Overlay',5.9,raw)
    for(const [i,t] of [1.9,4.9,15.5,17.4,19.1,21.5].entries()) snapshot('Surface'+(i+1),t)
    for(const [i,t] of [5.24,5.35,5.89,6.6,10.43,10.43].entries()) snapshot('I05-'+(i+1),t,base,i===5?early:trace)
    board('Skycoat-PlayerFrame-Tauwetter','Vom Wasserfilm zum Eis und zurück','Surface',
        ['Wasser sammelt sich am Rahmen','Die Kanten vereisen','Schnee auf der Glasur',
            'Nasser Saum und erste Tropfen','Letzte Schneeinseln','Der Restfilm trocknet'])
    board('Skycoat-PlayerFrame-Eisplatte','Eisabriss an der rechten Außenkante','I05-',
        ['Geschlossene Eisplatte','Riss am Ansatz','Ablösung mit Splittern','Verankerte Restkante',
            'Bei Kälte wächst die Platte nach','Bei Wärme taut der Rest ab'])
    if(process.argv.includes('--movie')) {
        await movie('Skycoat-PlayerFrame-Tauwetter',trace)
        await movie('Skycoat-PlayerFrame-Abriss',early.slice(4*fps,13*fps))
    }
    process.exit(0)
}
snapshot('Overlay',8.4,raw)
for (const [i,t] of [2.4,5.25,8.4,8.91,11.8,16.75].entries()) snapshot('Pose'+(i+1),t)
if(process.argv.includes('--movie')) await movie('Skycoat-PlayerFrame-Winter',trace)
for (const [i,t] of [8.4,8.5,8.91,9.25,12.7,12.7].entries()) {
    snapshot('I04-'+(i+1),t,base,i===5 ? early : trace)
}
board('Skycoat-PlayerFrame-Winter','Schnee, Reif und Tauwasser','Pose',
    ['Leichter Reif und Pulverschnee','Schnee sammelt sich in den Ecken','Tiefschnee und Eiszapfen',
     'Die lange Eisspitze bricht ab','Verwehung am Porträtbogen','Tauwetter und ablaufende Tropfen'])
board('Skycoat-PlayerFrame-Eisbruch','Eisbruch am unteren Rand','I04-',
    ['Vollständig gewachsener Zapfen','Riss am Ansatz','Ablösung und Splitter',
     'Verankerte Restkante','Bei Kälte wächst die Spitze nach','Bei Wärme taut die Restkante ab'])

const covers=[6263,6260,6258,6257,6264]
const captions=['Originalaufnahme aus dem Studio']
snapshot('Cover1',0)
for (const [i,sceneSeed] of covers.entries()) {
    const frames=capture(fps,sceneSeed)
    const pose=frames[Math.round(8.4*fps)]
    if (!pose.includes('S02V0'+(i+1)+'Full')) throw Error('Unexpected base cover for seed '+sceneSeed)
    snapshot('Cover'+(i+2),8.4,base,frames)
    captions.push('V0'+(i+1)+'    ·    Seed '+sceneSeed)
}
board('Skycoat-PlayerFrame-Varianten','Fünf Schneedecken im Vergleich','Cover',captions,'Offline-Vorschau    ·    Vollauflage')
