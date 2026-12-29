import test from 'node:test'
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'

const directory = new URL('../../docs/art/ActionBar-Horde-Wyvern/', import.meta.url)
const read = name => readFileSync(new URL(name, directory))
const digest = name => createHash('sha256').update(read(name)).digest('hex')
const ref = JSON.parse(read('reference.json'))
const studio = JSON.parse(read(ref.studioExport))
const { capture, endCaps } = ref

test('Horde templates retain the original capture, measurement and Studio data', () => {
  assert.equal(digest(ref.studioExport), ref.studioExportSHA256)
  assert.equal(studio.nativeFrame, ref.nativeFrame)
  assert.equal(studio.profileId, ref.studioProfileID)
  assert.equal(studio.variant, ref.studioVariant)
  assert.deepEqual(studio.previewOriginPx, capture.previewOriginPx)
  assert.deepEqual(studio.screenResolution, capture.screenResolutionPx)
  assert.equal(studio.previewScale, capture.previewScale)
  assert.equal(studio.effectiveScale, capture.effectiveUIScale)
  assert.ok(Math.abs(studio.baseUnitToPixels * studio.effectiveScale - capture.pixelsPerUI) < .001)
  assert.deepEqual(studio.alphaContour, ref.verification.studioAlphaContour)
  assert.equal(capture.measurement.studioRegion, endCaps.left.studioRegion)
  for (const image of [capture.original, capture.measurement]) {
    assert.equal(digest(image.filename), image.sha256)
    assert.deepEqual(image.resolutionPx, studio.screenResolution)
  }
  const png = read(capture.measurement.filename)
  assert.equal(png.readUInt32BE(16), studio.screenResolution.width)
  assert.equal(png.readUInt32BE(20), studio.screenResolution.height)
  const jpeg = read(capture.original.filename)
  const start = jpeg.indexOf(Buffer.from([0xff, 0xc0]))
  assert.ok(start > 0, 'expected a baseline JPEG')
  assert.equal(jpeg.readUInt16BE(start + 5), studio.screenResolution.height)
  assert.equal(jpeg.readUInt16BE(start + 7), studio.screenResolution.width)
})

// Studio reports distances from the preview, not the top left of the screenshot.
function locate(part) {
  const region = studio.regions.find(entry => entry.id === part.studioRegion)
  assert.ok(region, part.studioRegion)
  assert.equal(region.resource, part.resource)
  assert.equal(region.anchor.point, 'TOPLEFT')
  assert.deepEqual(region.pixelRange, part.studioPixelRange)
  const bounds = region.localUI
  assert.ok(Math.abs(bounds.right - bounds.left - part.widthUI) < .001)
  assert.ok(Math.abs(bounds.bottom - bounds.top - part.heightUI) < .001)
  const { x, y } = studio.previewOriginPx
  const p = region.previewPx
  const left = Math.floor(p.left + x), right = Math.ceil(p.right + x)
  const top = Math.floor(p.top + y), bottom = Math.ceil(p.bottom + y)
  assert.deepEqual(part.screenPixelRange, {
    left, top, right, bottom, width: right - left, height: bottom - top,
  })
  return [p.left + x, p.top + y, p.right - p.left, p.bottom - p.top]
}

test('Horde main bar uses the measured frame and leaves the right end cap independent', () => {
  locate(ref.mainActionBar.frame)
  assert.ok(endCaps.left.screenPixelRange.right > ref.mainActionBar.frame.screenPixelRange.left)
  assert.ok(endCaps.right.screenPixelRange.left > ref.mainActionBar.frame.screenPixelRange.right)
})

for (const side of ['Left', 'Right']) {
  test(`Horde ${side} template uses its own texture, crop and contact guides`, () => {
    const cap = endCaps[side.toLowerCase()]
    assert.equal(cap.studioRegion, `MainActionBar.EndCaps.${side}EndCap.Texture`)
    assert.equal(cap.rendererAnchor, cap.studioRegion)
    assert.equal(cap.target, 'actioncap' + side.toLowerCase())
    assert.equal(cap.layoutID, `UI-HUD-ActionBar-Wyvern-${side}-C60`)
    assert.equal(studio.resources[cap.resource].fileID, cap.atlasFileID)
    assert.deepEqual(cap.screenBoxPx, locate(cap).map(n => +n.toFixed(6)))
    const svg = read(cap.template).toString()
    assert.ok(svg.includes(`viewBox="0 0 ${cap.widthUI} ${cap.heightUI}"`))
    const crop = `viewBox="${cap.screenBoxPx.join(' ')}"`
    assert.equal(svg.split(crop).length - 1, 2)
    for (const image of [capture.original, capture.measurement]) {
      assert.ok(svg.includes(`xlink:href="${image.filename}"`))
    }
    for (const id of ['reference', 'measurement', 'weather', 'protected', 'contact']) {
      assert.ok(svg.includes(`<g id="${id}" inkscape:groupmode="layer"`), id)
    }
    for (const [id, [x, y, right, bottom]] of Object.entries(cap.protectedUI)) {
      assert.ok(svg.includes(`<rect id="${id}" x="${x}" y="${y}" width="${right-x}" height="${bottom-y}"`), id)
    }
    for (const id of ['crown', 'outerWing', 'innerWing', 'tail']) {
      const points = cap.contactGuidesUI[id]
      assert.ok(svg.includes(`<polyline id="${id}" points="${points.join(' ')}"`), id)
      for (const [x, y] of points) {
        assert.ok(x >= 0 && x < cap.widthUI && y >= 0 && y < cap.heightUI)
        for (const [l, t, r, b] of Object.values(cap.protectedUI)) {
          assert.ok(x < l || x >= r || y < t || y >= b, `${id} touches a protected region`)
        }
      }
    }
  })
}
