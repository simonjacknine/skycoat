// Run from the repo root with the Animationen directory from Skycoat-Onboarding.zip:
// node dev/export_onboarding.mjs path/to/Animationen
// Requires ffmpeg, ffprobe and ImageMagick 7 with the DXT1 writer.
import assert from 'node:assert/strict'
import {execFileSync} from 'node:child_process'
import {mkdirSync,writeFileSync} from 'node:fs'
import {join} from 'node:path'
import {encodeBLP} from './onboarding_blp.mjs'

const source=process.argv[2]
if (!source) throw Error('Expected the Animationen directory from Skycoat-Onboarding.zip')
const out='Skycoat/Media/Onboarding'
const width=2048, height=1024

// Keep every other sample of the 15 fps, 7.2 s prototype, including both
// posters (42 -> 21 and 86 -> 43). Play only the first 54 cells in row order.
// The UI displays each 256 x 128 cell at the original 236:128 aspect ratio.
function sheet(file) {
    const [video]=JSON.parse(execFileSync('ffprobe',['-v','error','-of','json',
        '-show_entries','stream=width,height,duration,nb_frames',file])).streams
    assert.deepEqual([video.width,video.height,+video.duration,+video.nb_frames],[472,256,7.2,108],file)
    const filter="select='not(mod(n,2))',scale=256:128:flags=lanczos,tile=8x8:nb_frames=54"
    const pixels=execFileSync('ffmpeg',['-v','error','-xerror','-i',file,'-vf',filter,
        '-f','rawvideo','-pix_fmt','rgb24','-'],{maxBuffer:8<<20})
    assert.equal(pixels.length,width*height*3,file)
    return pixels
}

mkdirSync(out,{recursive:true})
for (const [i,tier] of ['Dezent','Ausgewogen','Immersiv'].entries()) {
    for (const [mode,rate] of Object.entries({Show:null,Slow:'025',Normal:'100',Fast:'150'})) {
        const gif=rate ? 'Tempo-'+tier+'/'+rate+'-Prozent.gif' : '0'+(i+1)+'-'+tier+'.gif'
        const file=join(out,'Preview'+(i+1)+mode+'.blp')
        writeFileSync(file,encodeBLP(sheet(join(source,gif)),width,height,false))
        console.log(file)
    }
}
