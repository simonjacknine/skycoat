import assert from 'node:assert/strict'
import {test} from 'node:test'
import {readTexture} from '../helpers/winter.mjs'

test('Snow tapers at both free ends while preserving the crown and linear filter guards', () => {
    const {width, height, bytes} = readTexture('ActionSnowEnds', 'Skycoat/Media/')
    assert.deepEqual([width, height], [512, 512])
    for (let lane = 0; lane < 16; lane++) {
        const alpha = (x, y) => bytes[4 * ((32 * lane + y) * width + x) + 3]
        const span = (lane + 1) * 47
        let soft = 0
        for (let x = 0; x < width / 2; x++) {
            for (let y = 0; y < 32; y++) {
                const a = alpha(x, y)
                assert.equal(a, alpha(width - 1 - x, y))
                assert.equal(a, alpha(x, Math.max(2, Math.min(29, y))))
                if (x === 0) assert.equal(a, 0)
                if (x * span / width >= 16) assert.equal(a, 255)
                if (x) assert.ok(a >= alpha(x - 1, y))
                if (y) assert.ok(a >= alpha(x, y - 1))
                if (a > 0 && a < 255) soft++
            }
        }
        assert.ok(soft > 12, 'the curve needs intermediate alpha values')
        const shoulder = Math.round(7 * width / span)
        assert.equal(alpha(shoulder, 3), 0)
        assert.equal(alpha(shoulder, 28), 255)
    }
})

test('Wet edges fade over four UI units without cutting across the animation height', () => {
    const {width, height, bytes} = readTexture('ActionWetEnds', 'Skycoat/Media/')
    assert.deepEqual([width, height], [512, 32])
    for (let lane = 0; lane < 16; lane++) {
        const row = 2 * lane * width
        const alpha = x => bytes[4 * (row + x) + 3]
        const span = (lane + 1) * 47
        assert.equal(alpha(0), 0)
        const halfway = alpha(Math.round(2 * width / span))
        assert.ok(halfway > 50 && halfway < 205)
        for (let x = 0; x < width; x++) {
            const pixel = bytes.readUInt32LE(4 * (row + x))
            assert.equal(pixel & 0xffffff, 0xffffff)
            assert.equal(pixel, bytes.readUInt32LE(4 * (row + width + x)))
            assert.equal(alpha(x), alpha(width - 1 - x))
            if (x > 0 && x < width / 2) {
                assert.ok(alpha(x) >= alpha(x - 1))
                if (x * span / width >= 4) assert.equal(alpha(x), 255)
            }
        }
    }
})

test('XP masks leave both margins exposed around every button pattern', () => {
    const {width, height, bytes} = readTexture('ActionSlotsXP', 'Skycoat/Media/')
    assert.deepEqual([width, height], [1024, 256])
    for (let bits = 0; bits < 4096; bits++) {
        for (let i = 0; i < 64; i++) {
            const alpha = bytes[4 * (bits * 64 + i) + 3]
            assert.equal(alpha, i < 26 || i >= 38 || (bits & (1 << (i - 26))) ? 255 : 0)
        }
    }
})

test('Action slot mask covers every 12-bit layout and extends only occupied ends', () => {
    const {width, height, bytes} = readTexture('ActionSlots', 'Skycoat/Media/')
    assert.deepEqual([width, height], [256, 256])
    for (let bits = 0; bits < 4096; bits++) {
        const x = 16 * (bits % 16), y = Math.floor(bits / 16)
        const pixel = i => bytes.readUInt32LE(4 * (y * width + x + i))
        for (let slot = 0; slot < 12; slot++) {
            assert.equal(pixel(slot + 2), bits & (1 << slot) ? 0xffffffff : 0,
                `layout ${bits}, slot ${slot + 1}`)
        }
        assert.equal(pixel(0), pixel(2))
        assert.equal(pixel(1), pixel(2))
        assert.equal(pixel(14), pixel(13))
        assert.equal(pixel(15), pixel(13))
    }
})

test('Vertical slot mask transposes every layout including both outer margins', () => {
    const horizontal = readTexture('ActionSlots', 'Skycoat/Media/')
    const {width, height, bytes} = readTexture('ActionSlotsVertical', 'Skycoat/Media/')
    assert.deepEqual([width, height], [horizontal.height, horizontal.width])
    for (let bits = 0; bits < 4096; bits++) {
        const x = Math.floor(bits / 16), y = 16 * (bits % 16)
        for (let i = 0; i < 16; i++) {
            assert.equal(bytes.readUInt32LE(4 * ((y + i) * width + x)),
                horizontal.bytes.readUInt32LE(4 * (x * horizontal.width + y + i)),
                `layout ${bits}, pixel ${i}`)
        }
    }
})
