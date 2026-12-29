import test from 'node:test'
import assert from 'node:assert/strict'
import {execFileSync, spawnSync} from 'node:child_process'
import {copyFileSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {readTGA} from '../../dev/pipeline/tga.mjs'

const python = process.env.PYTHON || 'python'
const exporter = 'dev/export_playerframe_snow.py'
const art = 'docs/art/PlayerFrame-S02'
const media = 'Skycoat_Palettes/Media/PlayerFrame'

test('all snow masters reproduce the published static textures, source layers and Lua', () => {
    execFileSync(python, [exporter, '--check'])
})

test('portable S04 bake works without existing game files and rejects stale clips', t => {
    const repo = mkdtempSync(join(tmpdir(), 'skycoat snow '))
    t.after(() => rmSync(repo, {recursive: true, force: true}))
    const dir = join(repo, art)
    mkdirSync(dir, {recursive: true})
    const master = JSON.parse(readFileSync(join(art, 'master.json')))
    const branch = master.breaks[0]
    branch.eligibleGrowthPhases = [10]
    const manifest = join(dir, 'master.json')
    writeFileSync(manifest, JSON.stringify(master))
    for (const file of [master.material, master.growth.mask, master.thaw.mask])
        copyFileSync(join(art, file), join(dir, file))

    const args = [exporter, '--repository', repo]
    execFileSync(python, args)
    const name = 'PlayerFrameS04V01P1Stage10Motion.tga'
    const target = join(repo, media, name)
    const baked = readTGA(target)
    const published = readTGA(join(media, name))
    const {columns, rows, cellPx, frames, crackHoldFrames} = branch.motion
    const width = columns * cellPx
    assert.equal(baked.readUInt16LE(12), width)
    assert.equal(baked.readUInt16LE(14), rows * cellPx)
    for (let frame = 0; frame < frames; frame++) {
        const left = frame % columns * cellPx, top = Math.floor(frame / columns) * cellPx
        let visible = 0, mass = 0, difference = 0
        for (let y = 0; y < cellPx; y++) {
            const start = 18 + 4 * (width * (top + y) + left)
            const end = start + 4 * cellPx
            if (frame < crackHoldFrames)
                assert(baked.subarray(start, end).equals(published.subarray(start, end)))
            for (let i = start + 3; i < end; i += 4) {
                mass += published[i]
                difference += Math.abs(baked[i] - published[i])
                if (baked[i] >= 16) {
                    visible++
                    assert(i > start + 3 && i < end - 1 && y > 0 && y < cellPx - 1)
                }
            }
        }
        assert(visible, 'empty motion cell ' + frame)
        // The bicubic kernels differ. Bound the total alpha error per pose,
        // which also catches pivot drift during the rotation.
        assert(difference < mass * .05, 'changed motion at frame ' + frame)
    }
    execFileSync(python, [...args, '--check'])
    copyFileSync(join(media, name), target)
    branch.motion.keyframes.at(-1).xUI += 1
    writeFileSync(manifest, JSON.stringify(master))
    const check = spawnSync(python, [...args, '--check'], {encoding: 'utf8'})
    assert.equal(check.status, 1)
    assert(check.stderr.includes(name))
    assert(readTGA(target).equals(published), 'check modified the input')
})
