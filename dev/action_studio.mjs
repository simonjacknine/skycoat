import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {createHash} from 'node:crypto'

export const dir='docs/art/ActionBar-Winter/'
export const media='Skycoat_Palettes/Media/ActionBar'
export const read=file=>JSON.parse(readFileSync(file))
export const master=read(dir+'master.json')
export const motifs=[master,...master.alternatives.map(file=>read(dir+file))]
export const wyvern=read(dir+master.wyvernReference)

// The Horde capture has no XP strip. Both caps have independent Studio
// anchors and disjoint ledges, so never mirror a wing or span its openings.
for(const spec of Object.values(master.surfaces)) {
    if(!spec.wyvern) continue
    const cap=wyvern.endCaps[spec.wyvern]
    const {tail,crown,outerWing,innerWing}=cap.contactGuidesUI
    Object.assign(spec,{
        target:cap.target,layout:cap.layoutID,anchor:cap.rendererAnchor,
        ui:[cap.widthUI,cap.heightUI],protectedUI:cap.protectedUI,
        contacts:[tail,crown,outerWing,innerWing,spec.nape]
    })
}

// Keep preview pixels separate from the native anchoring contract. In
// particular, the Studio composition stretches the whole XP frame.
export function reference(name) {
    const root='docs/art/'+name+'/'
    const ref=read(root+'reference.json')
    const studio=read(root+ref.studioExport)
    const shot=root+ref.capture.original.filename
    const regions=Object.fromEntries(studio.regions.map(r=>[r.id,r]))
    const {Grid,Main,Left,Right,XP}=master.surfaces
    assert.equal(createHash('sha256').update(readFileSync(shot)).digest('hex'),ref.capture.original.sha256)
    assert.equal(studio.profileId,ref.studioProfileID)
    assert.equal(ref.client.build,master.build)
    assert.equal(ref.capture.previewScale,1)
    assert.equal(ref.studioExport,master.measurement)
    const near=(a,b)=>assert(Math.abs(a-b)<.001,[name,a,b])
    const main=regions.mainFrame
    const px=(main.previewPx.right-main.previewPx.left)/Main.ui[0]
    const anchors={}
    function check(id,surface,data) {
        const r=regions[id]
        assert.equal(surface.layout,data.layoutID)
        const box=r.localUI
        near(box.right-box.left,surface.ui[0])
        near(box.bottom-box.top,surface.ui[1])
        anchors[surface.target||'actionbar']=r.previewPx
    }
    check('mainFrame',Main,ref.mainActionBar)
    check('leftGryphon',Left,ref.endCaps.left)
    check('rightGryphon',Right,ref.endCaps.right)
    near(regions.mainSlot1.localUI.top-main.localUI.top,6)
    near(regions.xpTrack.localUI.bottom,main.localUI.top)
    const atlas=studio.resources[XP.layout], frame=regions.xpFrame.previewPx
    assert.deepEqual([atlas.width,atlas.height],XP.ui)
    assert.equal(ref.xpBar.baseLayoutID,XP.layout)
    anchors.xp={left:(frame.left+frame.right-px*atlas.width)/2,top:(frame.top+frame.bottom-px*atlas.height)/2}
    near(anchors.xp.top-regions.xpTrack.previewPx.top,px)
    const bars=ref.additionalActionBars ? Object.values(ref.additionalActionBars) :
        ref.additionalActionBar ? [ref.additionalActionBar] : []
    for (const bar of bars) {
        const first=regions[bar.studioModule+'Slot1']
        assert.equal(bar.layoutID,Grid.layout)
        assert.deepEqual([bar.grid.widthUI,bar.grid.heightUI],Grid.ui)
        for(let i=1;i<=12;i++) {
            const r=regions[bar.studioModule+'Slot'+i].localUI
            near(r.left-first.localUI.left,(i-1)*47)
            near(r.top,first.localUI.top)
            near(r.bottom-r.top,45)
            near(r.right-r.left,45)
        }
        anchors[bar.target]=first.previewPx
    }
    return {shot,px,anchors,regions,ref}
}
