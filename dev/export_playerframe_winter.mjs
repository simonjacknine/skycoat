// Run from the repository root with Node 20+ and ImageMagick 7.
// --fit rebuilds editable planes from the painted source and measured contacts.
// The normal export reads the artist's saved planes and packs WoW textures.
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs'
import { execFileSync } from 'node:child_process'
import {randomStream, raster, writeTGA as save, over, pasteCell} from './pipeline/atlas.mjs'
import {readTGA} from './pipeline/tga.mjs'
import {particles} from './particles.mjs'
import {playerFlurries} from './player_flurries.mjs'
import {featherMotion} from './motion_edges.mjs'
import {rime} from './winter_rime.mjs'
import {connectSnow,fringe,lowerRim,rimFrost} from './ice_contact.mjs'
import {balanceSnow} from './winter_layers.mjs'
import {crownContact,seatPocket,snowGrain,snowStep,iceStep} from './unit_snow.mjs'
import {endBevel,fringeEnd} from './unit_ice.mjs'

const art = 'docs/art/PlayerFrame-Winter'
const out = 'Skycoat_Palettes/Media/PlayerFrame/Winter'
const writeTGA = (name, image) => save(out,name,image)
const master = JSON.parse(readFileSync(art + '/master.json'))
const { layers, protected: zones } = master
const {contact}=JSON.parse(readFileSync(art+'/../PlayerFrame-Surface/master.json'))
const outerRail={end:contact.end,top:contact.contacts[0],bottom:contact.contacts.at(-1)}
const edgeIce=fringe(lowerRim(...master.contacts.lowerRim),master.contacts.iceBanks,master.contacts.ice,{deep:true})
const brushes = JSON.parse(readFileSync('dev/particle_brushes.json'))
const emitters = JSON.parse(readFileSync(art + '/particles.json'))
const clamp = x => Math.max(0, Math.min(1, x))
const lerp = (a, b, t) => a + (b - a) * t
const { sin, cos, exp, hypot } = Math

function readPNG(file, size) {
    const bytes = execFileSync('magick', [art + '/' + file, '-depth', '8', 'rgba:-'], {maxBuffer: 8 << 20})
    return raster(size, bytes)
}

function writePNG(file, image) {
    const size = image.width + 'x' + image.height
    execFileSync('magick', ['-size', size, '-depth', '8', 'rgba:-', '-strip', 'PNG32:' + art + '/' + file],
        { input: image.bytes })
}

function protectedPixel(x, y) {
    for (const [cx, cy, radius] of [zones.portrait, zones.level]) {
        if (hypot(x - cx, y - cy) < radius) return true
    }
    for (const [left, top, right, bottom] of [zones.name, zones.health, zones.resource]) {
        if (x >= left && x <= right && y >= top && y <= bottom) return true
    }
    return false
}

function pixels(image, box, paint) {
    const [left, top, width, height] = box
    for (let y = 0; y < image.height; y++) {
        for (let x = 0; x < image.width; x++) {
            paint(left + (x + .5) * width / image.width, top + (y + .5) * height / image.height,
                (y * image.width + x) * 4)
        }
    }
}

// Place the two painted banks along the ring and rails. Positive depth faces
// the outside of the frame. The lower banks turn up at the portrait joint.
function bank(sample, x, y, deposit) {
    const [style, u0, u1, x0, y0, x1, y1, depth, delay, edgeType] = sample
    const dx = x1 - x0, dy = y1 - y0
    const distance = hypot(dx, dy)
    const t = ((x - x0) * dx + (y - y0) * dy) / (distance * distance)
    if (t <= 0 || t >= 1) return
    let across = ((y - y0) * dx - (x - x0) * dy) / distance
    if (edgeType === 'leftArc' || edgeType === 'lowerArc') {
        if (edgeType === 'leftArc' ? x > 23 : y < 49) return
        across = 32 - hypot(x - 36, y - 35)
    }
    if (edgeType === 'level') {
        if (y > 56) return
        across = 14.5 - hypot(x - 15, y - 59)
    }
    if (edgeType === 'lower') across *= -1
    const v = .70 + across / depth
    if (v < 0 || v > 1) return
    const edge = clamp(Math.min(t, 1 - t) * 8)
    const sy = style === 'powder' ? lerp(87, 264, v) : lerp(343, 582, v)
    deposit(lerp(u0, u1, t), sy, edge, delay + Math.abs(v - .7) * 1.06 + (1 - edge) * .15)
}

function fit(id, source) {
    const {size, box} = layers[id]
    const full = raster(size), mask = raster(size)
    const random = randomStream(1491)
    const pocket=id==='S03'
    const contact=pocket && JSON.parse(readFileSync(art+'/'+master.crown.contact)).profiles.player.contact
    const crown=pocket && crownContact('player',contact,contact.variants)
    pixels(full, box, (x, y, i) => {
        if (id !== 'I03Tip' && protectedPixel(x, y)) return
        const grain = pocket ? snowGrain(x,y) : random()
        const wave = .5 + .25 * sin(x * .68 + y * .3) + .25 * cos(y * .91 - x * .49)
        let threshold = 1
        function deposit(u, v, alpha, start) {
            const j = (Math.floor(v) * source.width + Math.floor(u)) * 4
            const a = clamp(alpha) * source.bytes[j + 3] / 255
            if (a < .05) return
            over(full.bytes, i, source.bytes[j], source.bytes[j+1], source.bytes[j+2], a)
            threshold = Math.min(threshold, start)
        }
        const ring = hypot(x - 36, y - 35)
        const rim = Math.abs(ring - 31.7)
        const level = Math.abs(hypot(x - 15, y - 59) - 14.6)
        const rail = Math.min(Math.abs(y - 12), Math.abs(y - 30), Math.abs(y - 58.6))
        const bend=endBevel(outerRail,x,y)
        const corner = Math.max(exp(-(((x - 71)/13)**2)), exp(-(((x - 193)/11)**2)))
        if (id === 'S03') {
            for (const sample of master.contacts.snow) bank(sample, x, y, deposit)
            // Carry the S02 crown into the inner seam, leaving the detachable
            // left lip of all five snow covers free.
            const {span,radius,depth,source:crop} = master.crown
            const t = (x-span[0])/(span[1]-span[0])
            const v = .72 + (radius-ring)/depth
            if (t>0 && t<1 && v>0 && v<1 && y<19) {
                deposit(lerp(...crop,t),lerp(87,264,v),clamp(Math.min(t,1-t)*5),.09+.84*Math.abs(v-.72))
            }
            // Only the ice fringe owns the small needles. Keep the matching
            // snow soft and rounded where it rolls onto the inside bevel.
            if(y<19 && x>=span[0]) seatPocket(full.bytes,i,y,crown(x),grain)
            full.bytes[i+3]=Math.round(full.bytes[i+3]*fringeEnd(bend))
        } else if (id === 'I01') {
            const edge = bend.blend ? Math.abs(bend.distance) : Math.min(rim, level, x > 60 ? rail : 100)
            const feather = clamp(1 - edge / (1.7 + 4 * corner + 2 * wave))
            const shoulder = clamp(1 - Math.abs(x-37)/27)
            over(full.bytes, i, ...rimFrost(x,y,edge,Math.max(corner,.62*shoulder),grain))
            threshold = .08 + .48 * (1 - feather) + .18 * (1 - corner)
        } else if (id === 'I03') {
            edgeIce(x,y,deposit)
            full.bytes[i+3]=Math.round(full.bytes[i+3]*fringeEnd(bend))
        } else {
            // Fixed origin for the hanging, cracked and detached I03 needle.
            deposit(624 + 14 * x, 680 + 8.2 * y, clamp((7.5 - Math.abs(x)) / 3), y / 31)
        }
        const a = full.bytes[i + 3]
        if (a === 0) return
        const noise = (grain + wave - 1) * (id.startsWith("I03") ? .025 : .12)
        const growth = clamp(threshold + noise)
        const thaw = clamp(growth + .22 * (wave - .45) + .05)
        mask.bytes.set([Math.round(235 * growth), Math.round(235 * thaw), pocket?Math.round(grain*255):0, a], i)
    })
    if(pocket) {
        balanceSnow(mask)
        connectSnow(mask)
    }
    writePNG(id + '.png', full)
    writePNG(id + 'Mask.png', mask)
}

function stageImage(full, mask, progress, thaw, pocket) {
    const image = raster([full.width, full.height], Buffer.from(full.bytes))
    if(pocket) snowStep(image,mask,progress,thaw)
    else iceStep(image,mask,progress,thaw,true)
    return image
}

function motionCell(layer, t, draw) {
    const image = raster(layer.size)
    draw(image,t*layer.loop[3])
    pixels(image, layer.box, (x, y, i) => {
        const ix=i/4%image.width, iy=Math.floor(i/4/image.width)
        // Transparent gutter for bilinear filtering between native cells.
        if (protectedPixel(x,y) || ix===0 || iy===0 || ix===image.width-1 || iy===image.height-1)
            image.bytes[i+3] = 0
    })
    return image
}

function breakAtlas() {
    const { splitPx, frames, columns, rows, cell, fallPx, driftPx } = master.break
    const burst = particles(emitters.burst, brushes)
    const tip = readPNG('I03Tip.png', layers.I03Tip.size)
    const rest = raster(layers.I03Tip.size, Buffer.from(tip.bytes))
    const part = raster(layers.I03Tip.size, Buffer.from(tip.bytes))
    for (let i=0; i<tip.width*tip.height; i++) {
        const seam = splitPx + Math.round(1.3 * sin(i % tip.width))
        const y = Math.floor(i/tip.width)
        if (y === seam) {
            for (const plane of [tip,part]) {
                plane.bytes[i*4] *= .55
                plane.bytes[i*4+1] *= .68
            }
        }
        const clear = y < seam ? part : rest
        clear.bytes.fill(0, i*4, i*4+4)
    }
    writePNG('I04Crack.png',tip)
    writePNG('I04Rest.png',rest)
    writePNG('I04Fragment.png',part)
    writeTGA('I04Rest',rest)
    // The first attached growth pose is also the starting point after release.
    writeTGA('I03TipGrow1',rest)
    const atlas = raster([cell[0]*columns,cell[1]*rows])
    for (let f=0; f<frames; f++) {
        const tile = raster(cell)
        const time = Math.max(0,(f-2)/(frames-3))
        const left = Math.round(driftPx*time)
        const top = Math.round(fallPx*time*time)
        for (let y=0; y<part.height; y++) {
            for (let x=0; x<part.width; x++) {
                const pixel = (y*part.width+x)*4
                if (!part.bytes[pixel+3]) continue
                if (y+top>=tile.height || x+left>=tile.width) throw Error('Clipped I04 fragment')
                part.bytes.copy(tile.bytes,((y+top)*tile.width+x+left)*4,pixel,pixel+4)
            }
        }
        // A one-shot burst shares the real fracture and its seeded socket.
        // Cell zero must still reconstruct the original crack exactly.
        burst(tile,f*master.break.seconds/frames)
        pasteCell(atlas,tile,columns,f)
    }
    writeTGA('I04Fall',atlas)
}

function writeLoop(id,layer,draw,fadeEdges=false) {
    const [columns,rows,frames] = layer.loop
    const atlas = raster([layer.size[0]*columns,layer.size[1]*rows])
    for (let frame=0; frame<frames; frame++) {
        pasteCell(atlas,motionCell(layer,frame/frames,draw),columns,frame)
    }
    if (fadeEdges) featherMotion(atlas,columns,rows)
    writeTGA(id,atlas)
    verifyCells(id,layer.box,columns,rows)
}

mkdirSync(out, {recursive:true})
// The original S01 remains the full-density master. Its four nested
// subsets can be exported independently of the static winter materials.
for (let density=1; density<5; density++) {
    const draw=playerFlurries(layers.S01,emitters.sheets.S01,brushes.flake,density)
    writeLoop('S01D'+density,layers.S01,draw,true)
}
if (process.argv.includes('--snowfall-only')) process.exit(0)
const source = process.argv.includes('--fit') ? readPNG(master.source,[1254,1254]) : null
for (const [id,layer] of Object.entries(layers)) {
    if (layer.loop) {
        const recipe = emitters.sheets[id]
        const draw = id==='S01' ? playerFlurries(layer,recipe,brushes.flake)
            : particles({...layer,emitters:recipe},brushes,layer.loop[3])
        writeLoop(id,layer,draw)
    } else {
        if (source) fit(id,source)
        const full = readPNG(id + '.png',layer.size)
        const mask = readPNG(id + 'Mask.png',layer.size)
        if(id==='I01') rime(full,mask,layer.box)
        writeTGA(id+'Full',full)
        for (let n=1; n<layer.stages; n++) {
            for (const thaw of [false,true]) {
                const stage = stageImage(full,mask,n/layer.stages,thaw,id==='S03')
                writeTGA(id+(thaw ? 'Thaw' : 'Grow')+n,stage)
            }
        }
    }
}
breakAtlas()

// Keep the binding geometry, atlas grid and timing in sync with the artwork.
const layerData = Object.entries(layers).map(([id, layer]) => {
    const [x,y,w,h] = layer.box
    const values = [`class="${layer.class}"`, `x=${x}`, `y=${-y}`, `width=${w}`, `height=${h}`]
    if (layer.tier) values.push('minEffect=' + layer.tier)
    if (layer.loop) {
        const [columns,rows,frames,seconds] = layer.loop
        values.push(`loop={columns=${columns},rows=${rows},frames=${frames},seconds=${seconds}}`)
    } else values.push('stages=' + layer.stages)
    return `    ${id}={${values.join(', ')}},`
})
const b = master.break
const tip = layers.I03Tip
const sockets = tip.sockets.map(([x,y]) => '{'+x+','+y+'}').join(', ')
const data = `-- Generated by dev/export_playerframe_winter.mjs. Offsets in WoW UI units.
local _, palette = ...
palette.winter = {
    snowTint={${master.snowTint.join(",")}},
${layerData.join('\n')}
    sockets={${sockets}},
    fracture={x=0, y=0, seconds=${b.seconds}, fadeSeconds=${b.fadeSeconds},
        flipbook={columns=${b.columns}, rows=${b.rows}, frames=${b.frames}, offsetX=0, offsetY=0,
            width=${b.cell[0]*tip.box[2]/tip.size[0]}, height=${b.cell[1]*tip.box[3]/tip.size[1]}}},
}
`
writeFileSync('Skycoat_Palettes/Blizzard/PlayerFrameWinterData.lua', data)

// Validate the actual BGRA files, including every individual atlas cell.
function exported(name) {
    const data = readTGA(out + '/' + name + '.tga')
    const width=data.readUInt16LE(12), height=data.readUInt16LE(14)
    return raster([width,height],data.subarray(18))
}

function verifyCells(name, box, columns=1, rows=1) {
    const {width,height,bytes}=exported(name)
    const [left,top,w,h]=box
    const cw=width/columns, ch=height/rows
    const masses = new Array(columns*rows).fill(0)
    for (let i=0; i<width*height; i++) {
        const a=bytes[i*4+3]
        if (!a) continue
        const x=i%width, y=Math.floor(i/width)
        const u=left+(x%cw+.5)*w/cw, v=top+(y%ch+.5)*h/ch
        if (protectedPixel(u,v)) throw Error(`${name} overlaps UI at ${u}, ${v}`)
        masses[Math.floor(y/ch)*columns+Math.floor(x/cw)]+=a
    }
    if (masses.includes(0)) throw Error('Empty frame: '+name)
    return masses[0]
}

for (const [id,layer] of Object.entries(layers)) {
    if (layer.loop) continue
    for (const [x,y] of layer.sockets || [[0,0]]) {
        const [u,v,w,h]=layer.box
        const box=[x+u,y+v,w,h]
        for (const action of ['Grow','Thaw']) {
            let previous=0
            for (let n=1;n<=layer.stages;n++) {
                const name=id+(n===layer.stages ? 'Full' : action+n)
                const mass=verifyCells(name,box)
                if (mass<=previous) throw Error('Non-increasing coverage: '+name)
                previous=mass
            }
        }
        if (layer.sockets) {
            verifyCells('I04Rest',box)
            verifyCells('I04Fall',[x+u,y+v,w,b.cell[1]*h/layer.size[1]],b.columns,b.rows)
        }
    }
}

const crack=readPNG('I04Crack.png',tip.size)
const rest=exported('I04Rest'), flight=exported('I04Fall')
if (!rest.bytes.equals(exported('I03TipGrow1').bytes)) throw Error('Disconnected rebuild')
for (let i=0;i<rest.width*rest.height;i++) {
    const j=4*(Math.floor(i/rest.width)*flight.width+i%rest.width)
    const a=rest.bytes[i*4+3]/255, f=flight.bytes[j+3]/255
    const expected=crack.bytes[i*4+3]/255
    if (a+f!==expected || a*f!==0) throw Error('I04 seam alpha mismatch')
    for (const background of [12,242]) {
        for (let k=0;k<3;k++) {
            const attached=background*(1-a)+rest.bytes[i*4+k]*a
            const result=attached*(1-f)+flight.bytes[j+k]*f
            const target=background*(1-expected)+crack.bytes[i*4+2-k]*expected
            if (Math.abs(result-target)>1e-6) throw Error('I04 compositing mismatch')
        }
    }
}
console.log('Winter: monotonic coverage, protected pixels, 3 sockets and light/dark I04 seam verified.')
