// Run from the repo root with Node, sharp and ImageMagick 7.
// The two regions of the transparent Skycoat illustration and the three
// separate Eisgrat faces are placed once. All copy remains native text.
import {createRequire} from 'node:module'
import {mkdirSync,writeFileSync} from 'node:fs'
import {raster,writeTGA} from './pipeline/atlas.mjs'
import {encodeBLP} from './onboarding_blp.mjs'
const sharp = createRequire(import.meta.url)('sharp')
const src='docs/art/onboarding/'
const out='Skycoat/Media/Onboarding'
mkdirSync(out,{recursive:true})
const layers=[]
const add=(input,left,top)=>layers.push({input,left,top})
function draw(x,y,w,h,body){
    add(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}">${body}</svg>`),x,y)
}
const inlay='<path d="M5 53V22Q5 5 22 5H53M9 39V24L24 9H39M11 20L13 13L20 11L17 17Z" fill="none" stroke="#e2be86" stroke-width="1.1"/>'
draw(0,0,940,600,`
    <defs>
      <radialGradient id="sky" cx="50%" cy="0%" r="94%">
        <stop stop-color="#234f68"/><stop offset=".48" stop-color="#102539"/><stop offset="1" stop-color="#091828"/>
      </radialGradient>
      <linearGradient id="line"><stop stop-color="#213950"/><stop offset=".5" stop-color="#8098a6"/><stop offset="1" stop-color="#213950"/></linearGradient>
    </defs>
    <rect x="1" y="1" width="938" height="598" rx="18" fill="url(#sky)" fill-opacity=".98" stroke="#d3ac72" stroke-width="1.6"/>
    <rect x="7" y="7" width="926" height="586" rx="13" fill="none" stroke="#426177" stroke-opacity=".62"/>
    ${inlay}<g transform="translate(940) scale(-1 1)">${inlay}</g>
    <g transform="translate(0 600) scale(1 -1)">${inlay}</g>
    <g transform="translate(940 600) scale(-1 -1)">${inlay}</g>
    <path d="M44 489H448M492 489H896" stroke="url(#line)"/>
    <path d="M450 489H461L470 483L479 489H490M461 489L470 495L479 489" fill="none" stroke="#d5aa6b"/>
    <path d="M467 489l3-2 3 2-3 2Z" fill="#edc994"/>`)

async function sprite(file, left, top, width, rect){
    const srcImage=sharp(src+file+'.png')
    if(rect)srcImage.extract(rect)
    return {input:await srcImage.resize({width}).png().toBuffer(),left,top}
}
function canvas(width,height){
    return sharp({create:{width,height,channels:4,background:'#00000000'}})
}
// The fine gold/blue boundaries are smaller than a BC3 block. Keep just
// the 380 x 94 logo at its original color depth, with transparent padding.
const brand=await canvas(512,128).composite([
    await sprite('Skycoat',2,2,113,{left:160,top:8,width:930,height:773}),
    await sprite('Skycoat',123,13,259,{left:42,top:858,width:1170,height:337}),
]).raw().toBuffer()
writeTGA(out,'Brand',raster([512,128],brand),{rle:false})
layers.push(await sprite('S07-Eisgrat-Primaer',560,608,356))
layers.push(await sprite('S07-Eisgrat-Sekundaer',560,728,356))
layers.push(await sprite('S07-Eisgrat-Symbol',920,608,96))

for(const [x,selected] of [[0,false],[280,true]]){
    const fill=selected?'#17364c':'#11263a'
    const stroke=selected?'#f7ce87':'#415f79'
    draw(x,608,272,248,`
       <rect x="1" y="1" width="270" height="246" rx="11" fill="${fill}" stroke="${stroke}" stroke-width="${selected?2:1}"/>
       <path d="M5 149H267" stroke="${stroke}" stroke-opacity=".65"/>
       <circle cx="243" cy="175" r="10" stroke="${selected?'#ffdf9f':'#9db5c4'}" fill="${selected?'#ffdf9f':'none'}"/>
       ${selected?'<path d="m238 175 3.5 3.5 6-7" fill="none" stroke="#102233" stroke-width="2.3" stroke-linecap="round"/>':''}`)
}
draw(560,852,108,24,'<rect x=".6" y=".6" width="106.8" height="22.8" rx="11" fill="#132c43" stroke="#cab17e"/>')
const icons=[
    'M10 10l20 20M30 10L10 30','M14 9v22M26 9v22','M13 8l19 12-19 12Z',
    'M5 20H34M23 9l11 11-11 11','M35 20H6M17 9 6 20l11 11','M6 20l9 9 18-19',
]
icons.forEach((d,i)=>draw(44*i,866,40,40,`<path d="${d}" stroke="white" fill="${i===2?'white':'none'}" stroke-linejoin="round" stroke-linecap="round" stroke-width="${i===1?6:3.5}"/>`))
const bytes=await canvas(1024,1024).composite(layers).raw().toBuffer()
writeFileSync(out+'/Art.blp',encodeBLP(bytes,1024,1024,true))
