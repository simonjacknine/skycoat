import {mkdirSync,writeFileSync} from 'node:fs'

const addon='Skycoat_BetterBlizzFrames'
export const bbfMedia=addon+'/Media/'

// The sibling can load before the shared artwork provider. Install its
// generated data only when the shared palette functions are available.
export function writeBBFPalette(name,[header,...body]){
    const dir=addon+'/Palettes'
    mkdirSync(dir,{recursive:true})
    const lua=[header,'local addon,palette=...','palette.onPalettes(function()',
        ...body,'end)']
    writeFileSync(dir+'/'+name+'.lua',lua.join('\n')+'\n')
}
