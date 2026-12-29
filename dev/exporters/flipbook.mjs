// Bake authored moving sheets and staged materials. Only data crosses from the manifest into Lua.
import assert from 'node:assert/strict'
import {execFileSync} from 'node:child_process'
import {readFileSync, realpathSync} from 'node:fs'
import {dirname, join} from 'node:path'
import {raster} from '../pipeline/atlas.mjs'
import {featherMotion} from '../motion_edges.mjs'

const edges = new Map([
    ['snowfall','particle'], ['snowdrift','air'], ['rain','particle'],
    ['storm','particle'], ['wind','air'], ['fog','air'], ['sandstorm','air'],
])
const positive = n => Number.isFinite(n) && n > 0
const name = value => typeof value === 'string' && /^[A-Za-z][A-Za-z0-9_]{0,62}$/.test(value)
const tuple = (values, size) => Array.isArray(values) && values.length === size && values.every(Number.isFinite)
function fields(data, keys) {
    assert(data && typeof data === 'object' && !Array.isArray(data), 'Expected a manifest object')
    for (const key of Object.keys(data)) assert(keys.includes(key), 'Unknown key: '+key)
}

const materials = new Set(['snow','ice','glaze','rainfilm','sand'])

function readSheet(dir, id) {
    // Use stdin for ImageMagick. No user-controlled filename becomes an option.
    const path = realpathSync(join(dir,id+'.png'))
    assert.equal(dirname(path),dir,'PNG must be local to the manifest')
    const png = readFileSync(path)
    assert(png.subarray(0,8).equals(Buffer.from('89504e470d0a1a0a','hex')), id+': expected a PNG sheet')
    const width = png.readUInt32BE(16), height = png.readUInt32BE(20)
    assert([width,height].every(n => n >= 8 && n <= 4096 && (n & (n-1)) === 0), id+': invalid sheet dimensions')
    const bytes = execFileSync('magick',['png:-','-depth','8','rgba:-'],
        {input:png, maxBuffer:width*height*4 + 1024})
    return raster([width,height],bytes)
}

function materialBanks(dir, layer, images) {
    const {id,phases,thaw} = layer
    assert(Array.isArray(phases) && phases.length, id+': missing material stages')
    assert(thaw === undefined || Array.isArray(thaw) && thaw.length === phases.length,
        id+': second bank must match the stage count')
    // A thaw bank may share its full pose with growth. Reuse that file,
    // leaving the exact authored silhouette untouched by motion feathering.
    const stages = new Set()
    let first
    function asset(key) {
        assert(name(key), id+': invalid stage name')
        if (!stages.has(key)) {
            const file = key.toLowerCase()
            assert(!images.has(file), id+': duplicate output '+key)
            const sheet = readSheet(dir,key)
            first ??= sheet
            assert(sheet.width === first.width && sheet.height === first.height, id+': inconsistent canvas')
            assert(sheet.bytes.some((v,i) => i%4===3 && v), key+': empty stage')
            stages.add(key)
            images.set(file,{id:key,sheet})
        }
        return 'media.."'+key+'.tga"'
    }
    const bank = names => '{'+names.map(asset).join(',')+'}'
    return 'phases='+bank(phases)+(thaw ? ',thaw='+bank(thaw) : '')
}

function compileLayer(dir, layer, ids, images) {
    const material = materials.has(layer?.class)
    fields(layer, material ? ['id','class','box','phases','thaw'] : ['id','class','box','book','motionKey'])
    const {id, box, book, motionKey} = layer
    assert(name(id) && !ids.has(id.toLowerCase()), 'Invalid or duplicate layer ID')
    ids.add(id.toLowerCase())
    assert(tuple(box,4) && positive(box[2]) && positive(box[3]), id+': invalid UI box')
    const [x,y,w,h] = box
    const base = '    {class="'+layer.class+'",point="TOPLEFT",relativePoint="TOPLEFT",'+
        'x='+x+',y='+y+',width='+w+',height='+h+','
    if (material) return base+materialBanks(dir,layer,images)+'},'

    assert(edges.has(layer.class), 'Unsupported moving class: '+layer.class)
    assert(!images.has(id.toLowerCase()), id+': duplicate output')
    assert(tuple(book,4), id+': expected [columns, rows, frames, seconds]')
    const [columns,rows,frames,seconds] = book
    assert([columns,rows,frames].every(n => Number.isSafeInteger(n) && n > 0)
        && frames <= columns*rows && positive(seconds), id+': invalid FlipBook grid or duration')
    const key = motionKey ?? id
    assert(typeof key === 'string' && /^[A-Za-z0-9_][A-Za-z0-9_.-]*$/.test(key), 'Invalid motion key')
    const sheet = featherMotion(readSheet(dir,id),columns,rows,edges.get(layer.class))
    const {width,height,bytes} = sheet
    // A clip may contain intentional pauses or unused cells in the last row.
    const cellW = width/columns, cellH = height/rows
    const visible = bytes.some((alpha, i) => {
        if (i%4 !== 3 || !alpha) return false
        const pixel = (i-3)/4
        return Math.floor(pixel/(width*cellH))*columns + Math.floor(pixel%width/cellW) < frames
    })
    assert(visible, id+': empty playback range')
    images.set(id.toLowerCase(),{id,sheet})
    const fall = layer.class === 'snowfall' ? ',fallHeight='+h : ''
    return base+'motionKey="'+key+'",\n'+
        '     phases={media.."'+id+'.tga"},loop={columns='+columns+',rows='+rows+
        ',frames='+frames+',seconds='+seconds+fall+'}},'
}

export function compileManifest(file) {
    const dir = dirname(realpathSync(file))
    const data = JSON.parse(readFileSync(file,'utf8'))
    fields(data, ['version','profile','size','layers'])
    const {profile,size,layers} = data
    assert(data.version === 1 && name(profile), 'Expected version 1 and a profile identifier')
    assert(tuple(size,2) && size.every(positive), 'Invalid profile size')
    assert(Array.isArray(layers) && layers.length, 'Expected one or more layers')
    const ids = new Set(), images = new Map()
    const result = layers.map(layer => compileLayer(dir,layer,ids,images))
    const lua = [
        '-- Generated by dev/cli.mjs. Load before the integration registers.',
        'local addon,adapter=...',
        'local media="Interface\\\\AddOns\\\\"..addon.."\\\\Media\\\\"',
        'adapter["'+profile+'"]={width='+size[0]+',height='+size[1]+',layers={',
        ...result,
        '}}', '',
    ].join('\n')
    return {profile, images:[...images.values()], lua}
}
