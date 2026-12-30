import {compose,studioPlayer,encodeMovie} from './profile_preview.mjs'
import {mkdirSync} from 'node:fs'
import {execFileSync} from 'node:child_process'
import assert from 'node:assert/strict'
const w=1920,h=1380,fps=24,seconds=18,N=fps*seconds
const dir=process.argv[2]
assert.ok(dir,'Usage: node dev/previews/preview_motion.mjs OUTPUT_DIRECTORY [SEED]')
mkdirSync(dir,{recursive:true})
const dest=dir+'/ProfileMotion'
const seed=Number(process.argv[3]||6257)
assert.ok(Number.isInteger(seed)&&seed>0&&seed<2147483647)
const magick=(args,input)=>execFileSync('magick',args,{input,maxBuffer:40<<20,env:{...process.env,MAGICK_THREAD_LIMIT:'1'}})
const rgb=(w,h)=>['-size',w+'x'+h,'-depth','8','rgb:-']
const gold='#f5cb91',white='#f3eee4',pale='#b5c9d8',dim='#39546b'
function text(x,y,t,size,color=white,face='Sans-Regular',anchor='West'){
   const ox=x-(anchor==='Center'?w/2:0),oy=y-h/2
   return ['-gravity',anchor,'-font','/usr/share/fonts/truetype/noto/Noto'+face+'.ttf','-pointsize',String(size),'-fill',color,'-annotate',(ox>=0?'+':'')+ox+(oy>=0?'+':'')+oy,t]
}
const line=(x,y,x2,y2,c=dim)=>['-gravity','NorthWest','-stroke',c,'-strokewidth','1','-draw','line '+[x,y,x2,y2].join(','),'-stroke','none']
// Include the full weather envelope above the frame and below the outlets.
const player=studioPlayer(1674,781,448,280)
const tw=840,th=525,scale=tw/player.w
assert.equal(player.h*scale,th)
const resize=source=>magick([...rgb(player.w,player.h),'-resize',tw+'x'+th,'-depth','8','rgb:-'],source)
const base=resize(player.base)
const geom={w:tw,h:th,ox:player.ox*scale,oy:player.oy*scale,px:player.px*scale}
const blit=(dst,img,dx,dy,width,height)=>{for(let j=0;j<height;j++)img.copy(dst,((dy+j)*w+dx)*3,j*width*3,(j+1)*width*3)}
const bridge='from lupa.lua51 import LuaRuntime\nimport sys\nprint(LuaRuntime().execute("return assert(loadfile([[dev/previews/trace_motion.lua]]))(...)",*map(int,sys.argv[1:])))'
const poses=execFileSync(process.env.PYTHON||'python3',['-c',bridge,String(fps),String(seconds),String(seed)],
    {encoding:'utf8',maxBuffer:8<<20}).trimEnd().split(/\r?\n/)
assert.equal(poses.length,4*N)
for(const frame of poses) for(const pose of frame.split(';')){
    if(!pose) continue
    const [asset,x,y,width,height]=pose.split(',')
    const left=geom.ox+x*geom.px,top=geom.oy+y*geom.px
    const margin=Math.min(left,top,tw-left-width*geom.px,th-top-height*geom.px)
    assert.ok(margin>=4*geom.px,'Expand the Studio capture for '+asset)
}
const cols=[60,1020],ys=[153,760]
const titles=['Schneerutsch und Eissplitter','Sandflug und Abwurf','Regen und Wasserablauf','Nebel und Wind']
const labels=['01','02','03','04']
const cmd=['-size',w+'x'+h,'gradient:#102439-#07111d','-colorspace','sRGB',
       '(','Skycoat/Media/Onboarding/Brand.tga','-crop','382x98+0+0','+repage','-resize','226x',')','-gravity','NorthWest','-geometry','+38+14','-composite',
       ...line(292,21,292,67),...text(322,40,'ProfileMotion',36,white,'Serif-Bold'),...text(40,42,'Seed '+seed+'    ·    Tempo 100 %',26,pale,'Sans-Regular','East'),...line(38,88,w-39,88),
       ...text(38,h-28,'Forever UI Studio    ·    Offline-Vorschau am Spielerrahmen',22,pale),
       ...text(46,h-28,'18 Sekunden',21,pale,'Sans-Regular','East'),
       ...line(38,h-65,w-39,h-65),...line(960,110,960,1285),...line(38,696,w-39,696)]
const tracks=titles.map((title,k)=>{
    const x=cols[k%2],y=ys[k>>1],p=poses.slice(k*N,(k+1)*N)
    cmd.push(...text(x,y-38,labels[k],22,gold,'Sans-Bold'),...text(x+58,y-38,title,29,white,'Serif-Bold'))
    return (out,i)=>{const img=compose(i,base,p,geom);blit(out,img,x,y,tw,th)}
})
const board=magick([...cmd,'-depth','8','rgb:-'])
function frame(i){
 const out=Buffer.from(board)
 for(const render of tracks)render(out,i)
 const x=Math.floor(38+(w-76)*i/N)
 for(let j=h-66;j<=h-64;j++)for(let dx=38;dx<x;dx++)out.writeUIntBE(0xe9b572,(j*w+dx)*3,3)
 return out
}

magick([...rgb(w,h),dest+'.png'],frame(188))
await encodeMovie(dest+'.mp4',w+'x'+h,fps,N,frame)

// Across rows compare the same time. Across columns compare different loops.
function sheet(studio){
    const original=studio?resize(player.raw):base
    const ticks=[40,126,262,367], cw=512,ch=320
    const pixels=Buffer.alloc(4*cw*4*ch*3)
    for(let k=0;k<4;k++)for(let j=0;j<4;j++){
        const image=compose(k*N+ticks[j],original,poses,geom)
        const crop=magick([...rgb(tw,th),'-resize',cw+'x'+ch,'-depth','8','rgb:-'],image)
        for(let l=0;l<ch;l++)crop.copy(pixels,((k*ch+l)*4*cw+j*cw)*3,l*cw*3,(l+1)*cw*3)
    }
    const labels=[]
    for(let i=0;i<4;i++) labels.push('-gravity','NorthWest','-font','/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf',
        '-pointsize','21','-fill',gold,'-annotate','+'+(i*cw+21)+'+10',((ticks[i]+1)/fps).toFixed(2).replace('.',',')+' s')
    const name=studio?'-Studio.png':'-Kontaktbogen.png'
    magick([...rgb(cw*4,ch*4),'-background','#0a1a2a','-gravity','North','-splice','0x52',...labels,dest+name],pixels)
}
sheet(false)
sheet(true)
