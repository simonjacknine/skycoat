import {raster, writeTGA} from './pipeline/atlas.mjs'

// One alpha ramp for all generic air strips. Only the long vertical
// trails reach the lower fade. Do not bake weather or animation into it.
const mask = raster([128, 64])
mask.bytes.fill(255)
function smooth(t) {
    t = Math.min(1, t)
    return t * t * (3 - 2 * t)
}
for (let y = 0; y < mask.height; ++y) {
    const foot = smooth((mask.height - 1 - y) / 6)
    for (let x = 0; x < mask.width; ++x) {
        const edge = smooth(Math.min(x, mask.width - 1 - x) / 13)
        mask.bytes[4 * (y * mask.width + x) + 3] = Math.round(255 * edge * foot)
    }
}
writeTGA('Skycoat_Palettes/Media', 'GenericAir', mask)
