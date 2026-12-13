// Compare the actual pre-cutover books with the W02 export. Studio crops
// and the output movie stay in the local review directory.
import {mkdirSync,readFileSync} from 'node:fs'
import {execFileSync} from 'node:child_process'
import {compose,encodeMovie,player} from './profile_preview.mjs'

const read=path=>JSON.parse(readFileSync('docs/art/'+path))
const storm=read('StormGusts/master.json'),base=read('IceWind/master.json').tracks
const output=process.argv[2]||'../dist/wind-review'
mkdirSync(output,{recursive:true})
const {w,h}=player,fps=30
const pose=(path,box,frame=0,cols=1,rows=1)=>[path,...box,1,frame,cols,rows,1,1,1].join(',')
function reference(name,title,left,top) {
    const dir=title+'/',ref=read(dir+'reference.json')
    const grid=ref.additionalActionBars?.bar2.grid
    const {studioPixelRange:box,widthUI}=grid?{...grid,studioPixelRange:grid.studioPixelBounds}:ref.rendererAnchor
    const scale=grid ? .8 : 2
    const height=grid ? 148 : h
    const raw=execFileSync('magick',['docs/art/'+dir+ref.capture.original.filename,'-crop',
        (w/scale)+'x'+(height/scale)+'+'+left+'+'+top,'+repage','-resize',(scale*100)+'%','-depth','8','rgb:-'],{maxBuffer:2<<20})
    const px=scale*(box.right-box.left)/widthUI,ox=scale*(box.left-left),oy=scale*(box.top-top)
    const back=Buffer.from(raw)
    for(let i=0;i<back.length;i+=3) {
        const x=(i/3%w-ox)/px,y=(Math.floor(i/3/w)-oy)/px
        if(name==='Target' && x>4&&x<125&&y>11&&y<54) continue
        const excess=back[i+1]-Math.max(back[i],back[i+2])
        if(excess<16) continue
        const a=Math.min(1,(excess-16)/198)
        const light=Math.exp(-(((x-94)/125)**2+((y-39)/69)**2))
        back[i]=back[i]*(1-a)+a*(9+19*light)
        back[i+1]=(back[i+1]-excess)*(1-a)+a*(17+32*light)
        back[i+2]=back[i+2]*(1-a)+a*(31+40*light)
    }
    return {base:back,raw,w,h:height,px,ox,oy}
}

const samples=[
    ['Player',player,'PlayerFrame/Winter/W01',[-13,-21,224,112],1.52,
        pose('PlayerFrame/PlayerFrameS02V01Full',[0,-12,198,99])],
    ['Target',reference('Target','TargetFrame-PortraitOn-C60',1694,952),
        'Target/PortraitOnC60/W02',[-18,-20,236,64],1.68,
        pose('Target/PortraitOnC60/S02Full',[-8,-16,216,108])],
    ['Ring',reference('Ring','Minimap-Standardring',1696,812),
        'Minimap/StandardRing/W02',[-46,0,345,266],1.84,
        pose('Minimap/StandardRing/S02Full',[6.5,0,240,120])],
    ['Grid',reference('Grid','ActionBar-Mit-XP-Und-Bar2-Bar3',834,893),
        'ActionBar/GridW02',[0,-28,562,28],1.8,
        pose('ActionBar/GridS02Full',[0,-16.5,562,18])]
]
const cuts=[370,370,446,148]
const height=cuts.reduce((a,b)=>a+b)
const controls=read('Minimap-Standardring/studio-export.json').regions
    .filter(r=>['header','tracking','calendar','addons'].includes(r.id))
function mapWinds(seconds,geom) {
    return controls.map(({id,previewPx},i)=>{
        const key=id==='header'?'Header':'Button'
        const {box:[x,y,w,h]}=base[key]
        const t=seconds/(storm.tracks[key].seconds*(.93+i*.045))
        const sheet=['ABC','BAC','CAB','CBA'][i][Math.floor(t)%3]
        const dx=(2*(previewPx.left-1696)-geom.ox)/geom.px
        const dy=(2*(previewPx.top-812)-geom.oy)/geom.px
        return pose('Gusts/'+key+'W02'+sheet,[x+dx,y+dy,w,h],Math.floor(t%1*32),4,8)
    }).join(';')
}
function comparison(seconds,studio=false) {
    const frame=Buffer.alloc(w*2*height*3)
    let dest=0
    samples.forEach(([id,geom,old,box,duration,snow],idx)=>{
        const spec={...base[id],...storm.tracks[id]}
        const t=seconds/spec.seconds
        const variant=['ACB','BAC','CAB','CBA'][idx][Math.floor(t)%3]
        const cells=[pose(old,box,Math.floor(seconds/duration%1*32),id==='Grid'?2:4,id==='Grid'?16:8),
            pose('Gusts/'+id+'W02'+variant,spec.box,Math.floor(t%1*32),4,8)]
        if(id==='Ring') cells[1]+=';'+mapWinds(seconds,geom)
        cells.forEach((gust,n)=>{
            const img=compose(0,studio?geom.raw:geom.base,[snow+';'+gust],geom)
            for(let j=0;j<cuts[idx];j++) {
                const from=(j+(idx<2?20:0))*3*w
                img.copy(frame,((dest+j)*2+n)*3*w,from,from+3*w)
            }
        })
        dest+=cuts[idx]
    })
    return frame
}
const size=(w*2)+'x'+height
execFileSync('ffmpeg',['-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',size,
    '-i','-','-frames:v','1',output+'/Studio.png'],{input:comparison(.91,true)})
await encodeMovie(output+'/Comparison.mp4',size,fps,Math.ceil(7*fps),i=>comparison(i/fps))
