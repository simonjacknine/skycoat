// Run from the repository root, optionally selecting one family.
import {execFileSync} from 'node:child_process'
import {readFileSync} from 'node:fs'
import {master as action} from './action_studio.mjs'
import {exportFlanks,exportActionMovie} from './action_slides.mjs'
import {saveMotion,release} from './motion_art.mjs'
const read=file=>JSON.parse(readFileSync(file))
const brushes=read('dev/particle_brushes.json')
const selected=process.argv[2]
function run(exporter,family){
    execFileSync(process.execPath,['dev/export_'+exporter+'.mjs','--motion',family],{stdio:'inherit'})
}
function snow(){
    run('particles','snowslide')
    run('target_winter','snowslide')
    run('chat_winter','snowslide')
    const vertical=read('docs/art/ActionBar-Vertikal/master.json')
    for(let v=2;v<=6;v++){
        const save=(id,image)=>saveMotion('ActionBar',id,v,image)
        for(const [id,movie] of Object.entries(action.movies))
            if(movie.class==='snowslide') exportActionMovie(id,release(movie,v,movie.seconds),brushes,save)
        for(const [id,bar] of Object.entries(action.surfaces)) exportFlanks(id,bar,brushes,save,v)
        for(const bar of vertical.bars) exportFlanks(bar.id,bar,brushes,
            (id,image)=>saveMotion('ActionBarVertical',id,v,image),v)
    }
}
const jobs={snow,ice(){run('particles','icechips');run('target_winter','icechips')},sand(){run('sand','sand')},
    rain(){run('rain','rain');run('rain','storm')},
    runoff(){run('rain','runoff')},
    wind(){run('rain','wind')},
    fog(){run('fog','fog')},
}
if(selected&&!Object.hasOwn(jobs,selected)) throw Error('Unknown family '+selected)
for(const [family,job] of Object.entries(jobs)) if(!selected||family===selected){
    console.log('Preparing '+family)
    job()
    console.log('Finished '+family)
}
