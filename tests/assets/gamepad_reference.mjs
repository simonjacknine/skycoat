import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {test} from 'node:test'

const ref = JSON.parse(readFileSync(new URL('../../docs/art/ActionBar-Gamepad/reference.json', import.meta.url)))

test('Native gamepad references identify the four captures and visible action bars', () => {
    assert.equal(ref.profileId, 'actions.gamepad')
    assert.equal(ref.nativeFrame, 'GamepadMainActionBarFrame')
    assert.equal(ref.atlas, 'gamepad-actionbar-squareslot-border-normal')
    assert.equal(ref.texture, 'Left.ActionButton{1..4}.NormalTexture')
    assert.equal(ref.circleAtlas, 'gamepad-actionbar-circleslot-border-normal')
    assert.equal(ref.circleTexture, 'Right.ActionButton{1..4}.NormalTexture')
    assert.deepEqual(ref.screenshots.map(s => s.background), ['gray', 'black', 'white', 'green'])
    const hashes = [ref.studioExportSha256, ...ref.screenshots.map(s => s.sha256)]
    for (const hash of hashes) assert.match(hash, /^[a-f0-9]{64}$/)
    assert.equal(new Set(hashes).size, 5)
    for (const {file} of ref.screenshots) assert.match(file, /^WoWScrnShot_122726_185\d{3}\.jpg$/)
    assert.deepEqual(ref.groups.filter(g => g.kind === 'page').map(g => g.path).sort(),
        ['BottomCenteredAnchor.Bar', 'LeftCenteredAnchor.Bar', 'TopCenteredAnchor.Bar'])
    assert.equal(ref.groups.length, 4)
    assert.match(ref.groups.find(g => g.kind === 'stance').path, /^RightCenteredAnchor\..*StanceBar$/)
})

test('The 16 square and 16 circular button frames register at their measured screenshot positions', () => {
    const scale = ref.baseUnitToPixels * ref.effectiveScale * ref.previewScale
    const pixels = (x, y) => [x, y].map(v => Math.round(v * 10) / 10)
    const [left, top] = ref.nativeFrameTopLeftPx
    assert.deepEqual(ref.buttonOrder, ['left', 'top', 'right', 'bottom'])
    for (const group of ref.groups) {
        const {widthUI, heightUI, buttons, circleButtons} = ref.layouts[group.layout]
        const focused = group.path === 'TopCenteredAnchor.Bar'
        assert.deepEqual([widthUI, heightUI], focused ? [266, 86] : [208, 68])
        const [cx, cy] = group.centerPx
        assert.deepEqual(pixels(left + group.centerUI[0] * scale, top + group.centerUI[1] * scale), [cx, cy])
        for (const [slots, positions, size] of [
            [buttons, group.topLeftPx, focused ? 40 : 32],
            [circleButtons, group.circleTopLeftPx, focused ? 38 : 30],
        ]) {
            assert.equal(slots.length, 4)
            assert.deepEqual(slots.map(b => {
                assert.deepEqual([b.widthUI, b.heightUI], [size, size])
                return pixels(cx + (b.dxUI - size / 2) * scale, cy - (b.dyUI + size / 2) * scale)
            }), positions, group.path)
        }
    }
})
