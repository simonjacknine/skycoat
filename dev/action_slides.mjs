import {featherMotion} from './motion_edges.mjs'
import {release} from './motion_art.mjs'
// Only the exporter evaluates release paths. Each density adds events to
// the same timeline; the visible clump keeps its position across a change.
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {raster,pasteCell} from './pipeline/atlas.mjs'
import {particles} from './particles.mjs'

const master=JSON.parse(readFileSync('docs/art/ActionBar-Schneerutschen/master.json'))
const {levels,period}=master

function atlas(id,spec,brushes,save) {
    const {book:[cols,rows,n],cell,seconds}=spec
    // Independent streams keep the second release on its original path and
    // timeline when the first release gains extra clumps at higher density.
    const draws=spec.class==='snowslide'
        ? spec.emitters.map((e,i)=>particles({...spec,seed:spec.seed+i*1009,emitters:[e]},brushes,seconds))
        : [particles(spec,brushes,seconds)]
    const sheet=raster([cols*cell[0],rows*cell[1]])
    for(let i=0;i<n;i++) {
        const tile=raster(cell)
        for(const draw of draws) draw(tile,seconds*i/n)
        // Keep the entire footprint clear of the gryphon beaks, including
        // the scattered grains and their antialiased edges.
        if(spec.fadeY) {
            const [start,end]=spec.fadeY
            for(let j=0;j<tile.height;j++) {
                const y=spec.top+(j+.5)*spec.box[3]/tile.height
                if(y<=start) continue
                const a=Math.max(0,(end-y)/(end-start))
                for(let x=0;x<tile.width;x++) tile.bytes[4*(j*tile.width+x)+3]*=a
            }
        }
        pasteCell(sheet,tile,cols,i)
    }
    save(id,featherMotion(sheet,cols,rows))
}

function book([cols,rows,n],seconds,density) {
    return '{columns='+cols+',rows='+rows+',frames='+n+',seconds='+seconds+(density?',byAmount=true':'')+'}'
}

export function exportActionMovie(id,movie,brushes,save) {
    const slide=movie.class==='snowslide'
    if(slide) {
        // Keep the measured arcs, original seed and full plume count.
        levels.forEach((suffix,i)=>{
            const emitters=movie.emitters.map(e=>({...e,count:Math.ceil(e.count*(i+1)/levels.length),
                split:master.endCapSplit}))
            atlas(id+suffix,{...movie,emitters},brushes,save)
        })
    } else atlas(id,movie,brushes,save)
    return book(movie.book,movie.seconds,slide)
}

export function exportFlanks(id,bar,brushes,save,variant) {
    const track=master.tracks[id]
    if(!track) return
    const {height,top,left,right,seed,phase}=track
    const vertical=height>track.width
    const sheet=vertical?master.vertical:master.horizontal
    if(!vertical) assert.deepEqual(bar.ui,[track.width,height])
    for(const [i,side] of ['Left','Right'].entries()) {
        const depth=i===0?left:right
        if(vertical) assert.equal(depth,bar[side].depth)
        const x=d=>depth*(i===0?1-d:d)
        const path=track.path.map((v,k)=>k%2?v:x(v))
        const emitters=[]
        levels.forEach((suffix,index)=>{
            const at=(phase[i]+index/levels.length)*period
            emitters.push({...master.clump,at,path})
            // Secondary releases lift a smaller tuft part-way down the
            // same rim, then another from a painted pocket on long bars.
            const loose=master.loose
            const y=path[1]+(path[7]-path[1])*.32
            emitters.push({...loose,at:at+loose.at,path:[x(.25),y,x(.42),y+3,x(.36),y+6,x(.47),y+10]})
            if(vertical) {
                const center=bar[side].banks[sheet.pockets[index]][0]-top
                emitters.push({...master.clump,at:at+.58,
                    path:[x(.23),center,x(.65),center+5,x(.3),center+15,x(.49),center+21]})
            }
            const spec={...sheet,box:[0,0,depth,height-top],top,fadeY:track.fadeY,
                seconds:period,seed:seed+1009*i,emitters}
            atlas(id+side+'S04Slide'+suffix,variant?release(spec,variant,period):spec,brushes,save)
        })
    }
    return '{left='+left+',right='+right+',loop='+book(sheet.book,period,true)+'}'
}
