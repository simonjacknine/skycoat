// Skycoat weather textures use top-left, straight-alpha BGRA with no color map.
// Only the disk encoding changes. Exporters and probes work on type 2 bytes.
import {readFileSync, readdirSync, writeFileSync} from 'node:fs'
import {join} from 'node:path'
import {pathToFileURL} from 'node:url'

const HEADER = 18

function dimensions(file) {
    if (file.length < HEADER || file.readUInt16LE(0) !== 0 ||
        file[16] !== 32 || file[17] !== 40) throw Error('Expected a 32-bit top-left TGA')
    const width = file.readUInt16LE(12), height = file.readUInt16LE(14)
    if (!width || !height) throw Error('Empty TGA canvas')
    return {width, height, size: HEADER + width * height * 4}
}

export function decodeTGA(file) {
    const {width, height, size} = dimensions(file)
    if (file[2] === 2 && file.length === size) return file
    if (file[2] !== 10 || file.length < HEADER + 5 * Math.ceil(width / 128) * height)
        throw Error('Unexpected TGA type or length')

    const raw = Buffer.allocUnsafe(size)
    file.copy(raw, 0, 0, HEADER)
    raw[2] = 2
    let src = HEADER, dst = HEADER
    for (let y = 0; y < height; y++) {
        const end = dst + 4 * width
        while (dst < end) {
            if (src >= file.length) throw Error('Missing TGA packet')
            const tag = file[src++], bytes = ((tag & 127) + 1) * 4
            const stored = tag & 128 ? 4 : bytes
            if (dst + bytes > end || src + stored > file.length) throw Error('Invalid TGA packet')
            if (tag & 128) raw.fill(file.subarray(src, src + 4), dst, dst + bytes)
            else file.copy(raw, dst, src, src + bytes)
            dst += bytes
            src += stored
        }
    }
    if (src !== file.length) throw Error('Unexpected data after TGA pixels')
    return raw
}

export function readTGA(path) {
    return decodeTGA(readFileSync(path))
}

export function packTGA(raw) {
    const {width, size} = dimensions(raw)
    if (raw[2] !== 2 || raw.length !== size) throw Error('Expected raw TGA pixels')
    const packed = Buffer.allocUnsafe(size)
    raw.copy(packed, 0, 0, HEADER)
    packed[2] = 10
    let src = HEADER, dst = HEADER
    // Both run and literal packets are limited to 128 pixels and a single row.
    while (src < size) {
        const end = src + 4 * width
        while (src < end) {
            const start = src, limit = Math.min(end, start + 128 * 4)
            const pixel = raw.readUInt32LE(src)
            src += 4
            while (src < limit && raw.readUInt32LE(src) === pixel) src += 4
            const run = src > start + 4
            if (!run) {
                while (src < limit) {
                    if (src + 4 < end && raw.readUInt32LE(src) === raw.readUInt32LE(src + 4)) break
                    src += 4
                }
            }
            const bytes = run ? 4 : src - start
            if (dst + 1 + bytes >= size) return raw
            packed[dst++] = (run ? 128 : 0) | ((src - start) / 4 - 1)
            raw.copy(packed, dst, start, start + bytes)
            dst += bytes
        }
    }
    return packed.subarray(0, dst)
}

// Repack existing exports, including the PlayerFrame artwork from Pillow.
export function main() {
    const [mode, ...files] = process.argv.slice(2)
    if (mode !== '--write' && mode !== '--check') throw Error('Use --check or --write [files...]')
    if (!files.length) {
        for (const root of ['Skycoat_Palettes/Media', 'Skycoat_BetterBlizzFrames/Media']) {
            for (const name of readdirSync(root, {recursive: true})) {
                if (name.endsWith('.tga')) files.push(join(root, name))
            }
        }
    }
    let saved = 0, changed = 0
    for (const file of files) {
        const source = readFileSync(file)
        const raw = decodeTGA(source), packed = packTGA(raw)
        if (!decodeTGA(packed).equals(raw)) throw Error('TGA pixel mismatch: ' + file)
        if (source.equals(packed)) continue
        if (mode === '--check') throw Error('Run node dev/pipeline/tga.mjs --write for ' + file)
        writeFileSync(file, packed)
        saved += source.length - packed.length
        changed++
    }
    console.log(`Checked ${files.length} TGAs, repacked ${changed}, saved ${saved} bytes.`)
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) main()
