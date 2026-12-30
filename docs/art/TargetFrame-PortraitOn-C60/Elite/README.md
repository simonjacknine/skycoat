# Native C60 elite contacts

[Issue #56](https://github.com/simonjacknine/skycoat/issues/56) · [Master](master.json) · [Native base](../reference.json) · [Measured atlas paths](../../BetterBlizzFrames/Elite/contacts.json)

The [exporter](../../../../dev/export_target_elite.mjs) combines the native C60 rails with contact measurements from the Forever `UIUnitFrameBossC60` sheet (8244544). The measurements were originally collected for BetterBlizzFrames. The native textures ship in Skycoat Weather Palettes and need no integration add-on.

The 194 × 68 painted frame starts at (19, 16) inside the 232 × 100 container. Forever's `Camelot/TargetFrameUtils.lua` selects the ornament and its `TOPRIGHT` offset. The [target adapter](../../../../Skycoat/Profiles/Blizzard/ProfileTarget.lua) checks the artwork and geometry. Master coordinates run right and down from the painted frame.

| C60 layout suffix | Atlas size in UI units | Native offset, Y up | Local top left, Y down |
| --- | --- | --- | --- |
| `-Boss-Gold` | 100 × 100 | (0, 1) | (113, −17) |
| `-Boss-Gold-Winged` | 110 × 90 | (11, −4) | (114, −12) |

Both use a 512 × 256 pixel canvas at 2×, anchored in Lua at `TOPLEFT` (−12, 32). The upper rail ends at x = 118 before the dragon's snout. The lower rail reaches x = 134. Only water and ice coat the side and bottom. The low tail crosses the protected lower rows, so the exporter omits it. Silver and rare bases require separate measurements.

Each V01 set contains four rain film, six ice, eight dry sand, eight wet sand and ten snow stages. The wet and dry sand shapes match at each stage. All stages follow remaining mass on the same contacts. These layers have no fracture sequence.

```sh
node dev/export_target_elite.mjs
node --test tests/assets/target_elite.mjs
```

The test reproduces every file and checks the protected areas against the [native winter master](../Winter/master.json). Direct native elite Studio captures and in-game review are pending. Check each shape at 0.75 and 1.00 UI scale with a filled portrait, auras, cast bar and target of target. Switch between normal, elite and boss targets in combat and verify that no previous contour remains.
