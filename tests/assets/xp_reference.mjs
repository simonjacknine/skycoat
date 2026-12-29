import test from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { createHash } from 'node:crypto'

const root = new URL('../../docs/art/XP-Bar-Varianten/', import.meta.url)
const read = file => readFileSync(new URL(file, root))
const master = JSON.parse(read('master.json'))
const winter = JSON.parse(read(master.winterMaster)).surfaces.XP
const near = (a, b) => assert.ok(Math.abs(a - b) < 0.001, `${a} vs ${b}`)

test('XP templates use the existing atlas, anchor and winter raster', () => {
    assert.equal(master.layout, winter.layout)
    assert.equal(master.anchor, winter.anchor)
    assert.equal(master.target, winter.target)
    assert.deepEqual(master.nativeAtlasUI, winter.ui)
    assert.deepEqual(master.winterBandUI, winter.box)
    assert.deepEqual(master.winterRasterPx, winter.size)
    assert.deepEqual(winter.size, [1024,16])
    assert.equal(winter.size[0]*winter.size[1], 2048*8, 'keep the original texel budget')
    assert.deepEqual(Object.keys(master.variants).sort(), ['COVERED', 'FULL', 'LEFT', 'RIGHT'])
})

for (const [span, v] of Object.entries(master.variants)) {
    test(`XP ${span} · source images, measurement and weather placement`, () => {
        const svg = read(v.template).toString()
        const [left, top, width, height] = master.referenceCropPx
        assert.ok(svg.includes(`viewBox="0 0 ${width} ${height}"`))
        for (const [label, source] of Object.entries(v.sources)) {
            const bytes = read(source.file)
            assert.equal(createHash('sha256').update(bytes).digest('hex'), source.sha256)
            if (label === 'export') continue
            const [dx, dy] = label === 'measurement' ? v.studio.measurementOriginPx : [0, 0]
            const [w, h] = source.sizePx
            assert.ok(svg.includes(`x="${dx-left}" y="${dy-top}" width="${w}" height="${h}" xlink:href="${source.file}"`))
            if (label === 'measurement') {
                assert.deepEqual([bytes.readUInt32BE(16), bytes.readUInt32BE(20)], [w, h])
                assert.deepEqual([w+dx, h+dy], v.sources.green.sizePx)
            }
        }
        if (span === 'COVERED') {
            assert.deepEqual(v.bars, [2, 3])
            assert.equal(v.sources.export, undefined)
            assert.equal(v.layout, null)
            assert.equal(v.bandUI, null)
            assert.doesNotMatch(svg, /id="(free|weather|S02|I01|export-area)"/)
            return
        }

        const d = JSON.parse(read(v.sources.export.file))
        const find = id => d.regions.find(region => region.id === id)
        const frame = find('xpFrame'), track = find('xpTrack')
        assert.equal(d.profileId, 'actions.modular')
        assert.equal(d.client.build, v.studio.build)
        assert.deepEqual(v.bars, [2, 3].filter(id => d.sample.modules['bar'+id]))
        assert.equal(span, d.sample.modules.bar2 ? 'RIGHT' : d.sample.modules.bar3 ? 'LEFT' : 'FULL')
        assert.equal(frame.resource, master.layout)
        const atlas = d.resources[frame.resource]
        assert.deepEqual([atlas.width, atlas.height], winter.ui)
        assert.deepEqual(v.studio.xpFrame, frame.captureRange)
        assert.deepEqual(v.studio.xpTrack, track.captureRange)
        assert.deepEqual(v.studio.trackPreviewPx, track.pixelRange)
        assert.equal(d.regions.filter(r => /^xpDivider\d+$/.test(r.id)).length, v.projection.dividerCount)
        for (const [region, size] of [[frame, master.studioFrameUI], [track, master.studioTrackUI]]) {
            const r = region.localUI
            near(r.right - r.left, size[0])
            near(r.bottom - r.top, size[1])
            for (const [edge, value] of Object.entries(region.previewPx)) {
                const axis = ['left', 'right'].includes(edge) ? 'x' : 'y'
                const round = ['top', 'left'].includes(edge) ? Math.floor : Math.ceil
                assert.equal(round(d.previewOriginPx[axis] + value*d.simulation.fitScale), region.captureRange[edge])
            }
        }

        const scale = d.simulation.fitScale * d.effectiveScale * d.baseUnitToPixels
        const { atlasTopLeftPx: [x,y], pixelsPerUI } = v.projection
        near(pixelsPerUI, scale)
        const f = frame.previewPx
        near(x + atlas.width*scale/2, d.previewOriginPx.x + (f.left+f.right)*d.simulation.fitScale/2)
        near(y + atlas.height*scale/2, d.previewOriginPx.y + (f.top+f.bottom)*d.simulation.fitScale/2)
        assert.ok(svg.includes(`transform="translate(${+(x-left).toFixed(7)} ${+(y-top).toFixed(7)}) scale(${pixelsPerUI})"`))
        const start = span === 'RIGHT' ? atlas.width/2 : 0
        const length = span === 'FULL' ? atlas.width : atlas.width/2
        const [, bandY,, bandH] = winter.box
        assert.deepEqual(v.bandUI, [start, bandY, length, bandH])
        const [pixels, rows] = winter.size
        assert.deepEqual(v.cropPx, [span === 'RIGHT' ? pixels/2 : 0, 0, span === 'FULL' ? pixels : pixels/2, rows])
        assert.ok(svg.includes(`id="export-area" x="${start}" y="${bandY}" width="${length}" height="${bandH}"`))
        assert.ok(y+(bandY+bandH)*scale < d.previewOriginPx.y + track.previewPx.top*d.simulation.fitScale)
        for (const bar of v.bars) {
            for (let i=1; i<=12; i++) {
                const rim = find('bar'+bar+'Slot'+i+'Rim').captureRange
                assert.ok(rim.right <= x+start*scale || rim.left >= x+(start+length)*scale)
            }
        }
        for (const layer of ['S02','I01','weather']) {
            const group = svg.match(new RegExp(`<g id="${layer}"[^>]*>`))?.[0]
            assert.ok(group?.includes('clip-path="url(#active)"'), layer)
        }
    })
}
