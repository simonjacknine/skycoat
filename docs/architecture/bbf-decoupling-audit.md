# Phase 0 · BetterBlizzFrames coupling audit

[Master issue #73](https://github.com/simonjacknine/skycoat/issues/73) · [Skycoat 1.0.3 at `8abc15f0`](https://github.com/simonjacknine/skycoat/tree/8abc15f0f151f34910792cca039d4cc5c2b20e77) · WoW Forever 16001

**Proceed with the Phase 1 contract. Defer file moves.** Native gamepad palettes need shared portrait artwork. The public target resolver loses combat state. The BBF command assumes an always-loaded module. Resolve these three dependencies before switching the integration to on-demand loading.

## What breaks on extraction

I used fresh Lua 5.1 runtimes with `tests/client.lua`, simulated BBF absence and intercepted `loadfile` in memory. The probe left the shipped files and tests intact.

| Probe | Observed result | Required change |
| --- | --- | --- |
| Load both shipping TOCs with `IsAddOnLoaded` returning false | All five BBF core files and five BBF palette files execute. `A.bbf` exists while `A.profileArtwork.bbf` is inactive. | Gate the entire payload. Measure module execution and texture residency separately. |
| Omit the ten files, or just `Skycoat_Palettes/BBFPortrait.lua` | `Gamepad.lua:101` indexes a nil portrait at palette initialization. Traversing native gamepad registrations found 32 distinct BBF paths. | Keep radius 96 and the shared arc stages in a neutral preset. Test both 32 and 40 unit layouts with BBF absent. |
| Omit only the five core files and invoke `/skycoat bbf` | `Skycoat.lua:1203` indexes nil. | Register optional diagnostics and guard dispatch as well as help. |
| Return the same nine values from a built-in resolver and a separate `RegisterTarget` wrapper for a registered test layout | Only the built-in path retains `blocked`, `dormant` and `alternate`. An explicit resolver returning nil leaves the surface idle. Clearing it restores the built-in. A derived layout available only via the fitted profile loses the binding entirely through the wrapper. | Introduce a richer internal result and preserve the public override contract. |

## Runtime ownership

Paths below are relative to `Skycoat/`. The two TOCs supply different private Lua namespaces through `...`. A new sibling receives a third one.

| File | Current responsibility and dependency |
| --- | --- |
| `Skycoat.toc:22–26`, `BetterBlizzFrames.lua:1–4,343–385,440–477` | Creates `A.bbf` before the other modules. Upon BBF load, installs shared artwork fields `bbf`, `rimChanges`, `rimTolerance`, `portraitParent`, `playerSkin` and `targetSkin`. Hooks layout changes and refreshes units. Scope these hooks to the selected adapter. |
| `BBFClassic.lua`, `BBFCompact.lua`, `BBFRetail.lua` | Classic/HD tracks texture assignments before ordinary observers and handles elite contours. Compact identifies portrait-off and Pixel Border frames. Retail verifies sheets, masks, flips and prepatch variants. Preserve Classic → Compact → Retail ordering, with nil delegating and false rejecting an unsafe fallback. |
| `BBFProfiles.lua:44–474` | Fits native player and C60 target layers on cache misses. Caches by source identity and geometry in player, target and target-dragon slots. Fitted `bbfSpec` can retain live regions. Evict on owner, anchor or palette replacement. Move fixed contour work offline. |
| `ProfilePlayer.lua:10–26,96–144` | Checks the BBF layout prefix, visibility, pixel rounding, Big Debuffs, custom rims and dragons, including an ornament over a native layout ID. |
| `ProfileTarget.lua:54–76,96–236` | Mirrored player art, self-elite and hidden dragons, dormant first target, player-derived alternate and lower-edge masks for cast bar, target-of-target and auras. Keep verified alternatives ready before lockdown. |
| `ProfileMinimap.lua:14–21,94–165`, `ProfileMinimapHeader.lua:7–9,43–81,110–116` | The header captures `art.classicMinimap` at file load. BBF supplies `classicMinimapTextures[1]`, `classicMinimapHeader` and the `ClassicMinimap` hook. Preserve ring → upper title → controls order. A lower title stays idle. Controls require the native header. |
| `ProfileBindings.lua:12–79,419–426,529–562` | Resolver identity gates native behavior. A fitted dragon can override the registered profile under the same ID. External resolvers receive only the key and supply five values. |
| `Skycoat.lua:621–657,769–782,1056,1203` | Invalidation, public API, BBF command and help. Blocked-action reporting recognizes only the two existing packages. Include registered package names in diagnostics. |

**Settings.** No BBF-specific key or options cycle was found in `Options.lua`, `Model.lua`, `ProfileClasses.lua` or `Skycoat.lua:679–707`. Preserve account-wide `SkycoatDB` switches, minimap aliases, `effekt`, both speeds, fractures and class overrides. `BBFClassic.lua:87–125` reads six foreign `BetterBlizzFramesDB` flags for elite, HD and hidden mana. Before Phase 2 test disabled and unknown settings through absence, late load and reload, with the foreign DB unchanged. Preserve published `GazetteProvider.lua` entries and historical guide text when checking for executable BBF references.

## Phase 1 service inventory

Extend the existing `SkycoatWeatherProfiles` facade in `Skycoat.lua:652–657`. Keep `WhenAddonLoaded`, `RegisterTarget`, `RegisterProfile`, `RegisterParticleClass`, `RegisterActionBarPalette`, `RegisterClass` and `Invalidate` compatible. Expose a versioned registration entry point with detection, palettes, surface resolution, capabilities, invalidation and teardown. Keep the following private operations behind a scoped context.

| Need | Existing providers and constraints |
| --- | --- |
| Load and observe | `AddonModules.lua` supplies `whenAddonLoaded` and `addonModuleLoaded`. Reuse `watchWeatherMethods`, `watchWeatherRegion`, `weatherProfileChanged`, `hasWeatherProfile` and owner-aware equivalents of `builtinWeatherTargetActive`. Shared hook dispatch in `ProfileBindings.lua:91–108` calls listeners directly. Isolate each callback, provide teardown and disable stale secure-hook listeners. |
| Verify artwork | `Live.lua` and `ProfileGeometry.lua` supply `finite`, `readableProfileValue`, `availableWeatherRegion`, `edgeVisible`, `weatherRegionPainted`, `edgeAtlas`, `originalEdgeUV`. `ProfileArtwork.lua` supplies `observer`, `textureChanges`, `near`, `rect`, `point`, `anchored`, `unitRim`, `original`, `unmasked`. Preserve weak-key tracking and restrict rounding tolerance to verified rims. |
| Bind and recheck | `resolveWeatherProfile`, `profileVisibilityChecks`, renderer `boundLayout`, `matchesAnchor`, `setClassMask`. `ProfileDriver.lua:111–118,223–257,274–335` checks prepared panels and switches contours. `ProfilePlayback.lua` relies on stable target keys, variants, `unitFace`, `mirrorX`, `onlyContours`, snow continuity and cover salt. Preserve these across ownership changes. |

Run all adapter callbacks behind individual error boundaries. Today initialization uses `pcall`, while failed resolution and visibility checks can silently become idle. Record the adapter, surface and reason for `/skycoat status`.

Use [#61](https://github.com/simonjacknine/skycoat/issues/61) for one selector per surface, ordered by priority then stable ID. Keep explicit overrides authoritative. Return a verified binding, delegate, or suppress the surface. Reuse the dirty queue in `Skycoat.lua:383–407,621–649,809–820` and its limit of three binds per timestamp. During lockdown only recheck or retire prepared work. Resume deferred layout changes after combat. Keep weather simulation independent of adapters.

## Palette and distribution dependencies

- `Skycoat_Palettes/Motion.lua:90–112` attaches a mutable `unitShapes` table to `PlayerFrameWinter.lua` and `TargetWinter.lua` profiles. `BBFClassic.lua`, `BBFElite.lua` and `BBFPortrait.lua` populate it early. `Immersive.lua`, `TrackerWeather.lua`, `BBFSlides.lua` and `BBFRain.lua` add interiors, rails, sand flanks, ledges, releases and motion. Wait for both the adapter and its base presets before fitting, then invalidate affected keys once. A dependency on Skycoat alone does not guarantee that its palette sibling is ready. `MinimapWinter.lua:30–59` separately registers Classic ring and header on BBF load.
- Keep shared dependencies addressable by their owning package. `Gamepad.lua:74,101–106,123` needs tracker rails and Arc I01 ×6, D02 ×8, D03 ×8 and S02 ×10. Slides use Grid, Ring and Target assets. Rain uses player outlets and 11 BBF groups in `RainData.lua`. The current factories use `configureRows`, `winterLayer`, `winterLayers`, `emitter` and `addRain`. A moved file derives a different media root from its add-on name.
- A case-insensitive path scan of `Skycoat_Palettes/Media` found 698 BBF-named files (605 TGA, 93 BLP, 6,822,983 bytes on disk). This count includes shared art. Review all six `dev/export_bbf_*.mjs` exporters plus `docs/art/Rain/master.json`, `dev/export_rain.mjs` and `dev/motion_art.mjs` before allocating assets.
- Update `.pkgmeta` move/plain-copy rules, `.github/workflows/provider-generate.yml` required folders, `dev/release/curseforge.py` exact file and interface checks, `compress_weather.py` and `package_links.py` together. Extend the two-root assumptions in asset auditing, TGA validation, previews, replay and CPU call counting. `dev/pipeline/audit_weather_assets.py:69–83` calls `A.bbf.fit` directly.
- `tests/client.lua:235–244` skips nested TOC paths and does not model LoadWith. `tests/run.py` discovers top-level Lua only. Extend discovery before relying on nested contract tests. Update `addon_modules.lua`, `bbf_fixture.lua`, `profile_gamepad.lua`, residency, runtime entrypoint and packaging fixtures. `tests/addons/Skycoat_FractureTest` depends on Skycoat and registers a replacement player profile. Exercise that legacy path alongside a v1 adapter.

## Offline baseline

Python 3.12.14, Lupa 2.8 (Lua 5.1), Node 24.22.3. Installed the hash-pinned `deflate` wheel from `dev/pipeline/compression-requirements.txt` before rerunning packaging.

| Check | Result |
| --- | --- |
| `python tests/run.py` | 151/151 passed, including 17 unit-frame BBF programs, Classic minimap, add-on loading, late textures, action lockdown, frame deadline, residency and texture lifecycle |
| `node --test tests/*.mjs` | 223/223 passed, zero skipped |
| `python tests/bigwigs_workflow.py` | 1/1 executed with `SKYCOAT_PACKAGER_DIR` at `01e8631a` and `SKYCOAT_GAZETTE_ACTION_DIR` at `b569b31f` |
| `tests/weather_zip.py`, `tests/curseforge_workflow.py`, `tests/gazette_workflow.py` | 4/4, 6/6 and 3/3 passed with `SKYCOAT_GAZETTE_DIR` at `f592def4` |
| TGA, weather asset, snow proof and package link checks | 3,760 TGAs checked, zero unregistered media, five palettes verified, 18 links checked |

`frame_deadline.lua` uses simulated costs for the 1.5 ms normal and 0.8 ms combat deadlines. Live CPU, memory, load order, taint, click-through and visual parity still require WoW Forever verification.
