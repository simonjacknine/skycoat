import {featherMotion} from './motion_edges.mjs'
// One local contact strip per exposed rail. The tracker anchor never grows
// with its quest list. --fit rebuilds the two editable planes per material.
import assert from 'node:assert/strict'
import {readFileSync,writeFileSync} from 'node:fs'
import {over,pixels,randomStream,raster,pasteCell} from './atlas.mjs'
import {fringe,rimFrost} from './ice_contact.mjs'
import {balanceSnow,winterCompiler} from './winter_layers.mjs'
import {particles} from './particles.mjs'
import {railSnow,cornice} from './rail_snow.mjs'

const dir='docs/art/QuestTracker-PrimaryHeader-C60/Weather/'
const out='Skycoat_Palettes/Media/Tracker'
const master=JSON.parse(readFileSync(dir+'master.json'))
const brushes=JSON.parse(readFileSync('dev/particle_brushes.json'))
const {regions}=JSON.parse(readFileSync(dir+master.reference))
const [left,right,top,bottom]=master.rails
const [above,below]=master.clearBand
const {abs,min,max,sin,cos,round}=Math
const clamp=x=>max(0,min(1,x))
const art=regions.find(r=>r.id===master.anchor).pixelRange
const scale=art.width/master.ui[0]
for(const id of ['primaryTitle','primaryToggle']) {
    const rect=regions.find(r=>r.id===id).pixelRange
    assert((rect.top-art.top)/scale>above && (rect.bottom-art.top)/scale<below)
}
const {exportMaterial,source,files,save}=winterCompiler({
    dir,out,fit:process.argv.includes('--fit'),master,points,fitPlanes
})
function points(image,spec,visit) {
    const [x0,y0,w,h]=spec.box
    pixels(image,(i,j,k)=>{
        const x=x0+(i+.5)*w/image.width,y=y0+(j+.5)*h/image.height
        const border=!i||!j||i===image.width-1||j===image.height-1
        const blocked=x<left||x>right||(spec.bottom ? bottom+y<below||bottom+y>=master.stop : top+y>above)
        visit(x,y,k,0,blocked,border)
    })
}
const needles=fringe(()=>0,master.banks,master.tips,{deep:true})
const powder=railSnow(source)
function fitPlanes(id,spec) {
    const full=raster(spec.size),mask=raster(spec.size),random=randomStream(6281)
    points(full,spec,(x,y,k,_,blocked,border)=>{
        if(blocked||border) return
        const grain=random(),end=clamp(min(x-left,right-x)/3)
        const drift=.53+.22*sin(.087*x)+.16*cos(.22*x)+.095*sin(.81*x)
        const joint=clamp(drift+.46*clamp(1-min(x-left,right-x)/20))
        let delay=1
        function pigment(u,v,alpha,start) {
            // Unwrap each socket across the painting without restarting
            // the brush in the middle of the right-hand cluster.
            const sample=v<640 ? 128+994*(x-left)/(right-left) : u
            const j=4*(round(sample)+source.width*round(v))
            const a=end*clamp(alpha)*source.bytes[j+3]/255
            if(a<.024) return
            over(full.bytes,k,source.bytes[j],source.bytes[j+1],source.bytes[j+2],a)
            delay=min(delay,start)
        }
        if(spec.class==='icefringe') needles(x,y,pigment)
        else if(spec.class==='snow') {
            // Mass on the upper trim follows the very same joints that
            // feed the lower icicle roots. Keep the centre lightly dusted.
            let bank=0
            for(const [center,radius,peak] of master.banks) {
                const t=(x-center)/radius
                bank=max(bank,peak*max(0,1-t*t)**1.56)
            }
            const height=(2.25+6.85*bank+8*cornice(x+13))*end**.52
            const d=.9+.26*sin(.57*x)+.12*sin(1.47*x)-y
            const ridge=clamp(d/max(height,.01))
            const shape=clamp((height-d)*1.9+.45)*clamp(d*1.6+.25)*end
            powder(full.bytes,k,x+13,ridge,shape,grain)
            delay=.04+.69*ridge+.15*(1-bank)+.065*grain+.05*sin(.32*x)
        } else {
            const dist=abs(y+.28*cos(.4*x)+.15*sin(1.47*x))
            if(spec.class==='ice') {
                const shade=rimFrost(x,y,dist*1.25,joint,grain)
                shade[3]*=end
                over(full.bytes,k,...shade)
            } else {
                const shine=clamp(1.3-abs(y+.42+.29*cos(.5*x))*2)
                over(full.bytes,k,41+187*shine,94+144*shine,150+105*shine,
                    end*clamp(1.46-dist)*joint*(.42+.45*grain))
            }
            delay=.035+.28*dist+.25*(1-joint)
        }
        if(full.bytes[k+3]) mask.bytes.set([235*clamp(delay),235*clamp(delay+.09*grain),255*grain,full.bytes[k+3]],k)
    })
    balanceSnow(mask)
    return {full,mask}
}
function movie(spec) {
    const [w,h]=spec.cell
    const sheet=raster([w*2,h*16])
    const draw=particles(spec,brushes,spec.seconds)
    for(let i=0;i<32;i++) {
        const cell=raster(spec.cell)
        draw(cell,spec.seconds*i/32)
        pasteCell(sheet,cell,2,i)
    }
    save('Rail'+spec.id,featherMotion(sheet,2,16,spec.class==='meltwater'?'fall':'particle'))
}
const rows=master.layers.map(spec=>{
    const [x,y,w,h]=spec.box
    assert(x===left && x+w===right)
    assert(spec.bottom ? bottom+y>=below && bottom+y+h<master.stop : top+y+h<above)
    const fields=['id="Rail'+spec.id+'"','class="'+spec.class+'"','x='+x,'y='+(-y),'width='+w,'height='+h]
    if(spec.bottom) fields.push('bottom=true')
    if(spec.minEffect) fields.push('minEffect='+spec.minEffect)
    if(spec.stages) {
        const thaw=spec.thaw && 'Rail'+spec.thaw
        exportMaterial('Rail'+spec.id,{...spec,thaw})
        fields.push('stages='+spec.stages)
        if(thaw) fields.push('thaw="'+thaw+'"')
    } else {
        movie(spec)
        fields.push('loop={columns=2,rows=16,frames=32,seconds='+spec.seconds+'}')
    }
    return '        {'+fields.join(',')+'},'
})
writeFileSync('Skycoat_Palettes/TrackerWeatherData.lua',[
    '-- Generated by dev/export_tracker_weather.mjs. V01, primary objective header.',
    'local _, palette = ...','palette.trackerWeather = {',
    '    width='+master.ui[0]+',height='+master.ui[1]+',top='+top+',bottom='+bottom+',',
    '    layers={',...rows,'    },','}',''
].join('\n'))
console.log(files.size+' protected tracker textures')
