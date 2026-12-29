import {raster, writeTGA} from './pipeline/atlas.mjs'

// Each 16-pixel strip holds twelve action slots, first slot in the low bit.
// Repeat each end twice so overhanging weather follows the outermost slot.
const mask = raster([256, 256])
const vertical = raster([256, 256])
// At 50% icon scale a 596-unit XP half can span up to 26 pitches.
// Outside the configured buttons the XP surface remains exposed.
const xp = raster([1024, 256])
xp.bytes.fill(255)
for (let bits = 0; bits < 4096; bits++) {
    for (let i=0; i<12; i++) {
        const offset = 4 * (bits * 64 + 26 + i)
        if (!(bits & (1 << i))) xp.bytes.fill(0, offset, offset + 4)
    }
    for (let x = 0; x < 16; x++) {
        const slot = Math.max(0, Math.min(11, x - 2))
        if (bits & (1 << slot)) {
            const index = bits * 16 + x
            const offset = 4 * index
            mask.bytes.fill(255, offset, offset + 4)
            // Select a column by moving the mask, without rotating its UVs.
            const transposed = 4 * ((index % 256) * 256 + Math.floor(index / 256))
            vertical.bytes.fill(255, transposed, transposed + 4)
        }
    }
}
writeTGA('Skycoat/Media', 'ActionSlots', mask)
writeTGA('Skycoat/Media', 'ActionSlotsVertical', vertical)
writeTGA('Skycoat/Media', 'ActionSlotsXP', xp)

// Each lane spans a complete snow bank. Varying the span keeps the taper
// about 14 UI units wide on both isolated buttons and long runs.
const ends = raster([512, 512])
ends.bytes.fill(255)
const wet = raster([512, 32])
wet.bytes.fill(255)
function smoothstep(value) {
    const t = Math.max(0, Math.min(1, value))
    return t * t * (3 - 2 * t)
}
for (let lane = 0; lane < 16; lane++) {
    const span = (lane + 1) * 47
    for (let x = 0; x < ends.width; x++) {
        const distance = Math.min(x, ends.width - 1 - x) * span / ends.width
        // Water keeps its full animation height. Duplicate each lane for
        // linear filtering and soften just the four outer UI units.
        const water = Math.round(255 * smoothstep(distance / 4))
        const offset = 4 * (2 * lane * wet.width + x) + 3
        wet.bytes[offset] = wet.bytes[offset + 4 * wet.width] = water
        for (let y = 0; y < 32; y++) {
            // Repeat two edge texels above and below the 28-texel sample.
            const height = (29.5 - Math.max(2, Math.min(29, y))) / 28
            // Round the shoulder toward the crest. The narrow, firmer
            // contact at the base keeps even a thin dusting grounded.
            const edge = 1.45 + 12 * height ** 1.22
            const feather = 2.85 + Math.min(.6, height) * 3.2
            const alpha = smoothstep((distance - edge) / feather + .5) * smoothstep(distance / 1.2)
            ends.bytes[4 * ((32 * lane + y) * ends.width + x) + 3] = Math.round(255 * alpha)
        }
    }
}
writeTGA('Skycoat/Media', 'ActionSnowEnds', ends)
writeTGA('Skycoat/Media', 'ActionWetEnds', wet)
