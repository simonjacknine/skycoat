import assert from 'node:assert/strict'
import {execFileSync} from 'node:child_process'

// WoW and DDS use the same BC blocks. One level avoids bleeding across
// adjacent sprites and FlipBook frames when lower mip levels are sampled.
export function encodeBLP(pixels, width, height, alpha) {
    const format = alpha ? 'dxt5' : 'dxt1'
    const size = width * height
    assert.equal(pixels.length, size * (alpha ? 4 : 3))
    const dds = execFileSync('magick', [
        '-limit', 'thread', '1', '-size', width + 'x' + height, '-depth', '8',
        alpha ? 'rgba:-' : 'rgb:-', '-define', 'dds:mipmaps=0',
        '-define', 'dds:cluster-fit=true', format + ':-',
    ], {input:pixels, maxBuffer:size + 128})
    assert.equal(dds.toString('ascii',84,88), format.toUpperCase())
    const blocks = dds.subarray(128)
    assert.equal(blocks.length, alpha ? size : size / 2)
    const header = Buffer.alloc(148 + 256 * 4) // BLP2 header and reserved palette
    header.write('BLP2')
    header.writeUInt32LE(1,4)
    header[8] = 2 // DirectX compression
    header[9] = alpha ? 8 : 0
    header[10] = alpha ? 7 : 0 // BC3 or BC1
    header.writeUInt32LE(width,12)
    header.writeUInt32LE(height,16)
    header.writeUInt32LE(header.length,20)
    header.writeUInt32LE(blocks.length,84)
    return Buffer.concat([header,blocks])
}
