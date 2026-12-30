# Weather palette production

## 1. Confirm scope

Check the [matrix](../Skycoat-Wetterpaletten-Matrix.md) and link the work to an active issue. [Issue #5](https://github.com/simonjacknine/skycoat/issues/5) records the original scope. Work on **one approved layout and effect family** per iteration. Get the maintainer’s in-game approval for one visible variant before producing more.

Keep rain and meltwater. Heat, tropical humidity beads and standalone lighting are out of scope. Leave minimap buttons clickable and exclude them from masks and obstacle calculations.

For a missing capability, include a reproduction and code reference in the active issue. Historical background is available in [#7 for rendering or adapters](https://github.com/simonjacknine/skycoat/issues/7) or [#12 for fracture or regrowth](https://github.com/simonjacknine/skycoat/issues/12). Avoid per-asset workarounds.

## 2. Verify the reference

1. Check the [reference inventory](README.md) and actual adapter for target key, layout ID, painted anchor, dimensions and class. Different layouts need separate profiles.
2. In WoW Forever outside combat, open `/foreverui`, select the full native state and correct layout, then remeasure at 100% preview scale. Use the unskinned default HUD for native profiles. For custom layouts record the host, version and layout.
3. Save an uncropped, unscaled Studio screenshot on a solid contrasting background without guides. Keep the same view, position and scale. Enable pixel measurements, select the supporting artwork where possible, capture with the WoW screenshot key and copy the Studio JSON. Record build, resolution and effective UI scale.
4. Convert `previewPx` and `normalized` from the Studio reference box to the renderer anchor. Keep pixels separate from UI units. Positive X points right and positive Y points up. For example, [PlayerFrame](../../Skycoat/Profiles/Blizzard/ProfilePlayer.lua) uses `player` and `UI-HUD-UnitFrame-Player-PortraitOn` with a 198 × 71 painted region inside a 232 × 100 parent. Vehicle and replacement frames are separate.

Keep original captures outside the checkout. Before publishing a reference, review names, guild, realm, chat, tooltips, paths and metadata. Use a neutral filename. Document source, owner and permission for third-party imagery separately from the code license. If the Studio card, anchor, source files, tools or approval are missing, retain available evidence, report the blocker and label any planning template. Never invent measurements, game scenes or UI. AI-generated artwork is limited to effects.

Store one layout per folder in `docs/art/`. Mark private measurements with `"storage": "local-only"`. Retain the source digest privately or in the record. Public captures need their file and SHA-256. Link the captures in [reference.json](../../dev/schemas/reference.schema.json) and run `python dev/validate_references.py` before export.

## 3. Build the master

Use one editable transparent master per layout, family and variant. Supply a layered file or versioned stack of equal-sized RGBA layers plus `master.json`.

| Record | Required details |
| --- | --- |
| Brief | Source and measurement JSON, layout, variant, weather, phases, anchor, reference size, canvas origin, contact edges, allowed overhang and protected areas |
| Layers | Stable IDs, draw order, shared canvas, origin and anchor. Derive growth and thaw from masks or key states in this master. Never crop, recenter or generate phases independently. |
| State grid | One row per layer and column per state. Record asset or mask, visibility and pixel offset per cell. Record source, destination, trigger and driver per transition. |

Preserve names, resources, icons and clicks. Keep silhouettes distinct and visually consistent across variants. Material amount drives growth, regrowth and thaw. Elapsed time drives detachment.

### Breakable layers only

Mark fracture as `N/A` otherwise. Follow the [fracture contract](../effect-architecture.md#bruchpaletten-für-i04-i05-und-s04) and [fixture](../../tests/addons/Skycoat_FractureTest/Palette.lua). Use `layer.fracture` with I04 `icicle`, I05 `iceplate` or S04 `snowlip`.

- Allow only authored cuts at unsupported outer edges with downward clearance, such as a portrait arc. A supported bar center cannot break. A seed may select only approved cuts.
- Record fragment ID, trigger, resting pose, direction, path, duration and next phase. Keep intact art, crack mask, fragment and anchored remnant in the same variant. Export pixel paths in UI units. Reuse the fragment texture unless its shape changes.
- At zero offset, the remnant and fragment in draw order must reproduce the last cracked frame on light and dark backgrounds. Check the entire falling silhouette against protected areas.
- Prove both thaw to empty and regrowth to full from the exact same remnant without jumps or repeat breaks on weather changes. The `after` mass sequence alone cannot prove continuity. Cover [fracture](../../tests/engine/profile_fractures.lua) and [lifecycle](../../tests/engine/profile_fracture_lifecycle.lua).

## 4. Export and register

Use [the sheet exporter](../../dev/cli.mjs) or [PlayerFrame S02/S04 exporter](../../dev/export_playerframe_snow.py). Export reproducible transparent textures and registration data. Preserve alignment through padding. Use stable `Interface\AddOns\…` paths identifying profile, effect, variant and phase. Check package contents, TOC order and provider dependency on `Skycoat`. Keep masters, previews and test imagery out of runtime assets.

- For native art, follow the [PlayerFrame registration](../../Skycoat_Palettes/Blizzard/PlayerFrameWinter.lua) and [palette helpers](../../Skycoat_Palettes/Blizzard/Motion.lua). The public API is `SkycoatWeatherProfiles.RegisterProfile(key, layoutID, profile)`. Supply `width` and `height` in UI units, shared `layers` or complete alternative `variants`. Use dense arrays without metadata. Selection stays deterministic per target and seed. Missing profiles render nothing.
- Set `class`, `point`, `relativePoint`, `x`, `y`, `width`, `height` and `phases`. Optional `minEffect` ranges from 1 to 3. Reuse [classes](../../Skycoat/Profiles/Blizzard/ProfileClasses.lua) such as `snowfall` for S01, `snow` for S02 and `rainfilm` for rain film. Use `RegisterActionBarPalette(layoutID, strips)` with `top` and, for vertical bars, `left` and `right`.
- Order deposits and optional `thaw` by increasing remaining mass. Zero hides the layer. Without `thaw`, growth reverses. `frameSeconds` uses the effect clock. For falling icicles use `fall` with `x`, `y`, `seconds`, `fadeSeconds` and optional `texture`. Require `0 < fadeSeconds <= seconds`.

## 5. Check motion and loading

Follow the [motion guide](Motion/README.md) and [texture lifecycle](../effect-architecture.md#texturwechsel-ohne-ladelücken).

- Use shared presets or set `motion` directly on a layer or strip. Set the base duration in `loop.seconds`. Keep one-shots event-driven. Avoid local randomness, timers and toggles. Loose particles need visible support and a safe path.
- Compose continuous surfaces before [feathering](../../dev/motion_edges.mjs) free edges per cell, then compress. Preserve contacts and anchors. Match alternate sheets in grid, frame count and duration. Pause at transparent boundaries or crossfade. Use transparent endpoints for `loop.gust`.
- Show related textures together once all are ready. Never call `SetTexture` directly on visible weather regions. Discard delayed events after weather or profile changes. Stable deposits must incur no repeat texture writes or readiness checks.
- Add tests for each new profile. Extend [residency](../../tests/engine/profile_palette_residency.lua) and [texture lifecycle](../../tests/engine/profile_texture_lifecycle.lua) for new layer shapes. Test cold, warm and slow loads, missing files, fast target changes, disabling and rebinding.
- Verify [motion policies](../../tests/engine/profile_motion_contract.lua) and [event sequences](../../tests/engine/profile_motion_sequences.lua). The same seed and inputs must reproduce the same sequence. Check different seeds, adjacent sides, disabled classes, varied rates and each speed at zero.

## 6. Review and record

**Offline** — Run the [development checks](../../README.md#development), including `node --test tests/assets/*.mjs`. Verify dimensions, paths, alpha, phase order and registration. Supply a contact sheet and overlay on the original. Check readability, transitions and artifacts on light and dark backgrounds. Show motion once for detachment and loop only cyclic effects.

**In game** — The reviewer checks the same layout at two scales such as 0.75 and 1.00. Test buildup, idle, thaw, fracture where applicable, class toggles, layout changes, clicks and reload. For S02 use `/skycoat test night snow heavy`, switch to clear warmer conditions, then restore `/skycoat live`.

**In the active issue or linked PR** — Record profile and layout, effect and class, variant and phases, fracture or N/A, build and scales, asset path and commit, offline results, client evidence or pending status, and next step. Track open → reference verified → produced → client tested → approved. Approval requires the maintainer’s in-game review and does not authorize a release.
