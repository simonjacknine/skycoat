import test from 'node:test'
import assert from 'node:assert/strict'
import {decodeTGA, packTGA} from '../../dev/pipeline/tga.mjs'

function header(width, height, type = 2) {
    const h = Buffer.alloc(18)
    h[2] = type
    h.writeUInt16LE(width, 12)
    h.writeUInt16LE(height, 14)
    h[16] = 32
    h[17] = 40
    return h
}

test('TGA packets retain color under zero alpha and all intermediate opacity values', () => {
    const a = Buffer.from([8, 193, 231, 0]), b = Buffer.from([7, 193, 231, 0])
    const c = Buffer.from([7, 193, 231, 1]), d = Buffer.from([7, 193, 231, 254])
    const raw = Buffer.concat([header(8, 1), a, a, a, b, c, d, d, d])
    const packed = Buffer.concat([header(8, 1, 10), Buffer.of(130), a, Buffer.of(1), b, c, Buffer.of(130), d])
    assert.deepEqual(packTGA(raw), packed)
    assert.deepEqual(decodeTGA(packed), raw)
})

test('TGA runs end at 128 pixels and never cross a scanline', () => {
    const raw = Buffer.concat([header(129, 2), Buffer.alloc(129 * 2 * 4)])
    const row = Buffer.of(255, 0, 0, 0, 0, 0, 0, 0, 0, 0)
    const packed = Buffer.concat([header(129, 2, 10), row, row])
    assert.deepEqual(packTGA(raw), packed)
    assert.deepEqual(decodeTGA(packed), raw)
})

test('Long literal spans, split runs and incompressible pixels round trip', () => {
    const pixels = Buffer.alloc(256 * 4)
    for (let i = 0; i < 256; i++) pixels[4 * i + 3] = i
    const raw = Buffer.concat([header(256, 1), pixels])
    assert.deepEqual(packTGA(raw), raw)
    const mixed = Buffer.concat([header(256, 2), pixels, Buffer.alloc(256 * 4, 17)])
    const packed = packTGA(mixed)
    assert.equal(packed[2], 10)
    assert.equal(packed[18], 127)
    assert.equal(packed[19 + 128 * 4], 127)
    assert.deepEqual(decodeTGA(packed), mixed)
})

test('Broken or oversized TGA packets cannot silently change the canvas', () => {
    const packed = packTGA(Buffer.concat([header(16, 2), Buffer.alloc(16 * 2 * 4)]))
    assert.throws(() => decodeTGA(packed.subarray(0, -1)))
    assert.throws(() => decodeTGA(Buffer.concat([packed, Buffer.of(0)])))
    packed[18]++ // Overrun the first row.
    assert.throws(() => decodeTGA(packed))
    packed[18] = 15 // Literal group without its pixel payload.
    assert.throws(() => decodeTGA(packed))
})
