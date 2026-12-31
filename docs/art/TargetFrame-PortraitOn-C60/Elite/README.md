# Native elite and rare target contacts

[Issue #56](https://github.com/simonjacknine/skycoat/issues/56) · [Master](master.json) · [Native base](../reference.json) · [Measured atlas paths](../../BetterBlizzFrames/Elite/contacts.json)

The [exporter](../../../../dev/export_target_elite.mjs) combines the native rails with contact measurements from the Forever `UIUnitFrameBossC60` sheet (8244544). The measurements were originally collected for BetterBlizzFrames. The native textures ship in Skycoat Weather Palettes and need no integration add-on.

The 194 × 68 reference starts at (19, 16) inside the 232 × 100 container. The centered 192 × 67 rare base (4631591 or 4642466) starts at (1, 0.5) on that reference. Forever's `Camelot/TargetFrameUtils.lua` selects the ornament and its `TOPRIGHT` offset. The [target adapter](../../../../Skycoat/Profiles/Blizzard/ProfileTarget.lua) checks the artwork and geometry. Master coordinates run right and down from the reference.

| Ornament suffix | Atlas size in UI units | Native offset, Y up | Local top left, Y down |
| --- | --- | --- | --- |
| `-Boss-Gold` | 100 × 100 | (0, 1) | (113, −17) |
| `-Boss-Gold-Winged` | 110 × 90 | (11, −4) | (114, −12) |
| `-Boss-Rare-Silver-Winged` | 110 × 89 | (8, −7) | (111, −9) |

All four banks use a 512 × 256 pixel canvas at 2×, anchored in Lua at `TOPLEFT` (−12, 32). The `gold` and `winged` banks follow the C60 rails at y = 8.4 and 55.2. The upper contact ends at x = 118 before the dragon's snout.

The `silver` and `rareWinged` banks share the [192 × 67 target ledges](../../../../Skycoat_BetterBlizzFrames/BBFProfiles.lua) translated onto the common grid, with x = 2.5, upper y = 9.5 and lower y = 57. Their upper contact stops at x = 117 above the name. A rare boss retains the gold wing at its original position while the lower rail sits 1.8 UI units below the C60 rail. All lower contacts stop at x = 134. Only water and ice coat the side and bottom. The low tail crosses the protected lower rows, so the exporter omits it.

**Silver is a projected outline pending direct verification.** The [Forever atlas metadata for build 70938](https://github.com/Ketho/BlizzardInterfaceResources/blob/e230342a476eb4ef484ba7b34adc0da6ecc6acc1/Resources/AtlasInfo.lua) places the silver winged region at (113, 103), size 110 × 89 on 8244541, and (223, 203), size 218 × 177 pixels on 8244544. These bounds establish the atlas footprint only. The exporter maps the measured 110 × 90 gold wing to the nominal 110 × 89 silver bounds, keeping the columns and scaling local heights by 89/90. The separately measured 100 × 100 BBF silver ornament has no wing. A native silver-winged alpha trace or Studio capture is needed to verify the individual contacts.

Each V01 set contains four rain film, six ice, eight dry sand, eight wet sand and ten snow stages. The wet and dry sand shapes match at each stage. All stages follow remaining mass on the same contacts. These layers have no fracture sequence.

```sh
node dev/export_target_elite.mjs
node --test tests/assets/target_elite.mjs
```

The test reproduces all 144 files, compares the rare boss ledges and wing pixel by pixel with their respective sources and checks protected areas against the [native winter master](../Winter/master.json). Direct native elite and rare Studio captures and in-game review are pending. Check each shape at 0.75 and 1.00 UI scale with a filled portrait, auras, cast bar and target of target. Switch between normal, elite, rare and boss targets in combat and verify that no previous contour remains.

## BetterBlizzFrames replacement rims

The [BBF adapter](../../../../Skycoat_BetterBlizzFrames/BBFUnits.lua) distinguishes the host's self-target marker from Blizzard's NPC atlas. A mirrored Forever, Retail or Prepatch rim retains its own ledges. Only the ornament uses the [separate dragon contacts](../../BetterBlizzFrames/Elite/README.md). The winged silver NPC uses the same 89/90 projection as the native rim. The unwinged silver self-target uses the measured 100 × 100 spine. Rain and sliding snow follow the active placement. Prepatch uses the Retail crop for rare targets in BBF 2.2.6b.

Classic can bake the dragon into its frame texture. The separate Classic HD overlay instead follows the 62-unit portrait, even when BBF creates it for the first time in combat. The adapter prepares both placements before lockdown. Rare uses a 97.5 × 102 silver spine, elite a gold spine of that size, and rare elite and world boss a 107 × 92 wing. See the [acceptance steps](../../../architecture/runtime-reliability.md#elite-portrait-acceptance-for-56).
