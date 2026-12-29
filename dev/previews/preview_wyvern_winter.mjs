// Display the two independent Studio crops side by side. The gap, bags and
// XP strip are not reconstructed. All weather poses come from the addon.
import assert from 'node:assert/strict'
import {execFileSync} from 'node:child_process'
import {mkdirSync} from 'node:fs'
import {read,wyvern as ref} from '../action_studio.mjs'
import {actionBackground} from './action_preview.mjs'
import {compose,encodeMovie} from './profile_preview.mjs'

const dir='docs/art/ActionBar-Horde-Wyvern/'
const out=process.argv[2]||'/tmp/skycoat-wyvern'
mkdirSync(out,{recursive:true})
const name=out+'/Skycoat-Horde-Winter'
const studio=read(dir+ref.studioExport)
const shot=dir+ref.capture.original.filename
const fps=24,w=320,h=224,px=ref.capture.pixelsPerUI
const image=(args,input)=>execFileSync('magick',args,{input,maxBuffer:16<<20})
const rgb=(width,height)=>['-size',width+'x'+height,'-depth','8','rgb:-']
const save=(suffix,width,height,bytes)=>image([...rgb(width,height),'-strip',name+suffix+'.png'],bytes)
const banner=(width,height,title,detail,pt)=>image(['-size',width+'x'+height,'xc:#0a1929',
    '-font','DejaVu-Sans-Bold','-fill','#edf7ff','-pointsize',pt+'','-gravity','West',
    '-annotate','+'+pt+'+0',title,'-font','DejaVu-Sans','-fill','#9dccf0','-pointsize',(pt*.76)+'',
    '-gravity','East','-annotate','+'+pt+'+0',detail,'-depth','8','rgb:-'])
function join(images,width,height) {
    const row=3*width,result=Buffer.alloc(row*height*images.length)
    images.forEach((img,i)=>{
        assert.equal(img.length,row*height)
        for(let j=0;j<height;j++) img.copy(result,(j*images.length+i)*row,j*row,(j+1)*row)
    })
    return result
}
function origin(id) {
    const box=studio.regions.find(r=>r.id===id).previewPx
    return [box.left+studio.previewOriginPx.x,box.top+studio.previewOriginPx.y]
}
const main=origin(ref.mainActionBar.frame.studioRegion)
// Preserve the spell's green pixels. Its larger, transparent mask also
// contains the Studio background above the frame, so use the icon itself.
const icon=studio.regions.find(r=>r.id.endsWith('.ActionButton1.icon'))
const [left,top]=origin(icon.id)
const regions=[{id:'mainSlot1Icon',pixelRange:{left,top,
    right:left+icon.previewPx.right-icon.previewPx.left,
    bottom:top+icon.previewPx.bottom-icon.previewPx.top}}]
const crops=['left','right'].map(side=>{
    const cap=ref.endCaps[side],[x,y]=cap.screenBoxPx
    const left=Math.round(x+(cap.widthUI*px-w)/2),top=Math.round(y-35)
    const {raw,base}=actionBackground({shot,regions},w,h,left,top)
    const large=image([...rgb(w,h),'-resize','200%','-depth','8','rgb:-'],base)
    return {key:cap.target,left,top,x,y,raw,base,large}
})
const bridge='from lupa.lua51 import LuaRuntime\nimport sys\n'+
    'print(LuaRuntime().execute(\'return assert(loadfile("dev/previews/trace_action_winter.lua"))(...)\','+
    'int(sys.argv[1]), int(sys.argv[2]), False, False, None, False, True))'
function scene(seed,index) {
    const result=execFileSync(process.env.PYTHON||'python3',['-c',bridge,String(fps),String(seed)],
        {encoding:'utf8',maxBuffer:4<<20}).slice(0,-1).split('\n')
    assert.equal(result.length,20*fps)
    assert(!result[0]&&!result.at(-1))
    const variant='V0'+(index+1)
    for(const id of ['Main','WyvernLeft','WyvernRight']) {
        assert(result[fps*10].includes(id+'S02Full'+(index?variant:'')+','),id+variant)
    }
    const views=crops.map(({key,left,top,x,y,raw,base,large})=>{
        const frames=result.map(line=>line.split(';').flatMap(pose=>{
            const [target,path,dx,dy,...args]=pose.split(',')
            if(target!==key && !(target==='actionbar' && key==='actioncapleft')) return []
            const [ax,ay]=target===key?[x,y]:main
            return [[path,(ax-left)/px+Number(dx),(ay-top)/px+Number(dy),...args].join(',')]
        }).join(';'))
        for(const [t,id] of [[1,'I01Full'],[1,'IceWind/Wyvern'],[5,'S01'],[5,'S02Grow'],
            [12,'S04Slide'],[12,'W02'],[17,'R05Thaw']]) assert(frames[t*fps].includes(id),key+' '+id)
        return (n,scale,proof)=>compose(n,proof?raw:scale===1?base:large,frames,
            {w:w*scale,h:h*scale,px:px*scale,ox:0,oy:0})
    })
    return {variant,seed,render:(n,scale=1,proof=false)=>join(views.map(view=>view(n,scale,proof)),w*scale,h*scale)}
}
const scenes=[6261,6259,6257,6258].map(scene)
const chosen=scenes[2],width=4*w
const labels=['Breite Schneebänke','Verwehter Kamm','Hoher Mittelgrat','Geteilte Decke']
const rows=scenes.map(({variant,seed,render},i)=>Buffer.concat([
    banner(2*w,52,variant+'   '+labels[i],'Seed '+seed,20),render(10*fps)
]))
save('-Varianten',width,2*(h+52),Buffer.concat([join(rows.slice(0,2),2*w,h+52),join(rows.slice(2),2*w,h+52)]))
const stages=[[0,'Eiswind & Reif',1],[2,'Schneefall',5],[6,'Abrutschen',7.9],[9,'Ruhe bei Frost',10],
    [11,'Windböen',12],[14,'Tauwetter',17]]
const proof=stages.map(([,label,t])=>Buffer.concat([banner(2*w,44,label,'V03   /   '+t+' s',18),
    chosen.render(Math.round(t*fps),1,true)]))
save('-Studio',width,3*(h+44),Buffer.concat([0,2,4].map(i=>join(proof.slice(i,i+2),2*w,h+44))))
if(!process.argv.includes('--still')) {
    const title=banner(width,96,'Skycoat   /   Horde','Wyvern     ·     V03     ·     Seed '+chosen.seed,32)
    const foot=banner(width,80,'WoW Forever     /     Studio-Vorschau','Wetterwechsel beschleunigt',21)
    const titles=stages.map(([,label],i)=>banner(width,90,'0'+(i+1)+'    '+label,'Linkes und rechtes Endstück',28))
    const count=fps*20
    await encodeMovie(name+'.mp4',width+'x720',fps,count,n=>{
        const phase=stages.findLastIndex(([t])=>n>=fps*t)
        const line=Buffer.alloc(6*width*3,Buffer.from([33,57,78]))
        line.fill(Buffer.from([132,214,254]),0,3*Math.round(width*(n+1)/count))
        return Buffer.concat([title,chosen.render(n,2),titles[phase],line,foot])
    })
}
