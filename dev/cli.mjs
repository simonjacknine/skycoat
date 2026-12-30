// Compile an integration's prepared FlipBooks and materials without modifying the input artwork.
import {mkdirSync, writeFileSync} from 'node:fs'
import {join} from 'node:path'
import {execFileSync} from 'node:child_process'
import {compileManifest} from './exporters/flipbook.mjs'
import {writeTGA} from './pipeline/atlas.mjs'

function main([command, manifest, output, ...rest]) {
    if (!manifest || !['check','preview','export'].includes(command) || rest.length ||
        (command === 'check' ? output !== undefined : !output)) {
        throw Error('Usage: node dev/cli.mjs check MANIFEST | preview MANIFEST NEW_DIR | export MANIFEST NEW_DIR')
    }
    const {profile,images,lua} = compileManifest(manifest)
    if (command === 'export') {
        mkdirSync(output)
        const media = join(output,'Media')
        mkdirSync(media)
        for (const {id,sheet} of images) writeTGA(media,id,sheet)
        writeFileSync(join(output,profile+'.lua'),lua)
    } else if (command === 'preview') {
        mkdirSync(output)
        for (const {id,sheet} of images) {
            const png = execFileSync('magick',['-size',sheet.width+'x'+sheet.height,
                '-depth','8','rgba:-','-strip','png32:-'],{input:sheet.bytes,maxBuffer:sheet.bytes.length*2+4096})
            writeFileSync(join(output,id+'.png'),png)
        }
    }
    console.log(profile+' · '+images.map(layer => layer.id).join(', '))
}

try {
    main(process.argv.slice(2))
} catch (error) {
    console.error(error.message)
    process.exitCode = 1
}
