import {writeFileSync} from 'node:fs'
import {packTGA} from './tga.mjs'

export function randomStream(seed) {
    return () => (seed = seed * 48271 % 2147483647) / 2147483647
}

export function raster([width, height], bytes = Buffer.alloc(width * height * 4)) {
    if (bytes.length !== width * height * 4) throw Error('Unexpected image dimensions')
    return { width, height, bytes }
}

// Straight alpha, BGRA, top-left origin, matching the existing palette pack.
export function writeTGA(out, name, {width, height, bytes}, {rle=true} = {}) {
    const file = Buffer.alloc(18 + bytes.length)
    file[2] = 2
    file.writeUInt16LE(width, 12)
    file.writeUInt16LE(height, 14)
    file[16] = 32
    file[17] = 40
    for (let i = 0; i < bytes.length; i += 4) {
        file[i + 18] = bytes[i + 2]
        file[i + 19] = bytes[i + 1]
        file[i + 20] = bytes[i]
        file[i + 21] = bytes[i + 3]
    }
    writeFileSync(out + '/' + name + '.tga', rle ? packTGA(file) : file)
}

export function over(bytes, i, r, g, b, a) {
    if (a <= 0) return
    const under = (1 - a) * bytes[i + 3] / 255
    const opacity = a + under
    bytes[i] = Math.round((r * a + bytes[i] * under) / opacity)
    bytes[i + 1] = Math.round((g * a + bytes[i + 1] * under) / opacity)
    bytes[i + 2] = Math.round((b * a + bytes[i + 2] * under) / opacity)
    bytes[i + 3] = Math.round(255 * opacity)
}

export function pasteCell(atlas, tile, columns, frame) {
    const left = frame % columns * tile.width
    const top = Math.floor(frame / columns) * tile.height
    for (let y = 0; y < tile.height; y++) {
        const source = y * tile.width * 4
        tile.bytes.copy(atlas.bytes, ((top+y)*atlas.width+left)*4, source, source+tile.width*4)
    }
}


export function copy(image) { return raster([image.width,image.height],Buffer.from(image.bytes)) }
export function pixels({width,height},fn) {
    for(let y=0;y<height;y++) for(let x=0;x<width;x++) fn(x,y,4*(x+y*width))
}
