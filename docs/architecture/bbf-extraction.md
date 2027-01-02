# Phase 2 · BetterBlizzFrames extraction

[Master issue #73](https://github.com/simonjacknine/skycoat/issues/73) · [Integration API v1](integration-api-v1.md) · [Phase 0 audit](bbf-decoupling-audit.md)

**Historical snapshot · 29 December 2026** · [Phase 2](https://github.com/simonjacknine/skycoat/commit/b25a8bbf9f3b5cb25ac28b2e9d4c91408a0608fc) predates the separate preview module. The measurements and checklist below describe that build.

[PR #75](https://github.com/simonjacknine/skycoat/pull/75) shipped in [Skycoat 1.0.4](https://github.com/simonjacknine/skycoat/releases/tag/v1.0.4) on 30 December 2026. That ZIP contained `Skycoat`, `Skycoat_Palettes`, `Skycoat_Preview` and `Skycoat_BetterBlizzFrames`. See the [current installation instructions](../../README.md#installation) for the additional FlareUI folder in 1.0.6.

The maintainer confirmed weather on the player frame, target frame and Classic minimap after login and reload with the corrected build. No separate Addon Profiler measurements were reported.

## Who loads what

| Folder | When it runs | Responsibility |
| --- | --- | --- |
| [Skycoat](../../Skycoat/Skycoat.toc) | Normal startup | Native layouts, weather state, playback, integration API and `SkycoatDB` |
| [Skycoat_Palettes](../../Skycoat_Palettes/Skycoat_Palettes.toc) | After Skycoat | Native and shared palettes, including [32 circular gamepad and portrait stages](../../Skycoat_Palettes/Blizzard/PortraitArc.lua) |
| [Skycoat_BetterBlizzFrames](../../Skycoat_BetterBlizzFrames/Skycoat_BetterBlizzFrames.toc) | On demand with BetterBlizzFrames | Player, target, Classic minimap and title detection, fitted palettes, observers and `/skycoat bbf` |

The [sibling manifest](../../Skycoat_BetterBlizzFrames/Skycoat_BetterBlizzFrames.toc) declares both `LoadWith: BetterBlizzFrames` and `X-Skycoat-Host: BetterBlizzFrames`. The latter enables [login recovery](integration-api-v1.md#on-demand-packages) when the host is active and the client leaves the sibling unloaded. When the host loads first, the [bootstrap](../../Skycoat_BetterBlizzFrames/Bootstrap.lua) queues the authored palette builders. The [last shared TOC entry](../../Skycoat_Palettes/PaletteTools.lua) publishes the completed inputs. When the host loads later, the same registration can initialize immediately. Activation during combat waits for `PLAYER_REGEN_ENABLED`. No frame polling or new animation loop is involved.

The sibling owns its private namespace. The engine copies shared inputs at activation and caches each requested native layout by source identity on first fit. A failed fit cannot overwrite the original profile. Explicit overrides retain priority. An unclaimed layout delegates to native validation. Unverified replacement artwork and restricted anchors stay clear. Removing an integration releases its observers, fitted caches and panels.

The native packages have no BBF runtime branches or BBF TOC entries. The remaining textual references in these folders are installation and usage guidance in `Skycoat/README.md` and the published history in `Skycoat/GazetteProvider.lua`. The latter, both changelogs and the Gazette ledger are unchanged.

## Measurements

The same Lua 5.1 fixture ran against [Phase 1](https://github.com/simonjacknine/skycoat/commit/667b00bcb82115e50b633ec37b14537617efd46a) and the extraction. In each fresh VM, wrap `loadfile` to count the source files and their byte lengths, run `dofile("tests/player_winter_fixture.lua")(863,true,true)` (now [in fixtures](../../tests/fixtures/player_winter_fixture.lua)) and advance the client by 0.75 seconds. For the late-load case, send `ADDON_LOADED` for BetterBlizzFrames before advancing. The fixture reads manifest metadata separately from executing files.

| Offline observation | Phase 1 | Phase 2 |
| --- | ---: | ---: |
| Host absent, BBF-specific Lua files executed | 13 | 0 |
| Host absent, BBF folder queries | 1 | 0 |
| Host absent, all Lua files executed | 81 | 71 |
| Host absent, loaded Lua source bytes | 761,751 | 659,929 |
| Late host, all Lua files executed | 81 | 87 |
| Late host, loaded Lua source bytes | 761,751 | 771,489 |
| All installed add-on directories, uncompressed bytes | 336,612,341 | 336,622,630 |

With BBF absent the fixture reads 101,822 fewer Lua source bytes (13.4%). With BBF present the package boundary adds 9,738 source bytes. The folder totals include packaged guides and manifests and exclude the repository license that BigWigs adds during packaging. These measurements do not estimate frame time, Lua heap size or GPU residency.

All 5,309 media files matched their Phase 1 Git blob IDs after mapping the moved paths. The original 698 BBF-named files split into **666 private files** (6,493,487 bytes) and **32 shared files** (329,496 bytes). The shared bank holds the ice, dry sand, wet sand and snow stages. Native controls keep their original radius and dimensions. Dedicated rain rows live in the [sibling bank](../../Skycoat_BetterBlizzFrames/Palettes/BBFRainData.lua). Regenerating the BBF and rain sources reproduced the moved artwork.

## Motion parity

The initial extraction changed the random sequences for BBF rain, water film, runoff and storms. The first texture path had contributed to the seed. [Stable motion identities](integration-api-v1.md#stable-motion-identities) now keep timing and motif selection independent of the installed path. The historical keys cover the shared artwork and the BBF-specific banks, including the Big Healthbar interior.

An offline replay used seed 3007, Immersive, 100% simulation speed and 100% animation speed. Native, Classic, Classic Elite and Classic Rare each ran for 300 seconds. All 3,001 weather snapshots and 9,000 sampled layer poses per layout matched Phase 1 after accounting for relocated files. The [BBF tests](../../tests/integrations/bbf/profile_bbf_rain.lua) also check fixed Phase 1 stream values for the private banks.

The 124-second comparison selected the same 12 excerpts at 30 fps before and after the fix. Each side used its own animation trace and decoded media. The comparison counted frames with any RGB difference in the two effect panels before adding labels or encoding the MP4. The number fell from 1,537 of 3,720 to zero. This offline replay uses an emulated animation clock. Client verification remains open.

## Verification and handoff

- [Absent host](../../tests/integrations/integration_optional.lua) traps accidental BBF source execution and checks native fallback and command help.
- [Package lifecycle](../../tests/integrations/integration_package.lua) covers early and late hosts, delayed palettes, duplicate notifications, disabled integration, activation during combat, removal and reuse of existing saved variables. The sibling declares no saved variables.
- [Isolation](../../tests/integrations/integration_isolation.lua) checks nested palette mutations, failed fitting and restricted anchors. [Lifecycle](../../tests/integrations/integration_lifecycle.lua) includes cancellation during a delayed binding.
- The Phase 2 [asset audit](../../dev/pipeline/audit_weather_assets.py) counted 20 core, 4,623 shared and 666 optional media paths. All 87 Lua files appeared in their respective manifests. See the [1.0.4 inventory](../Effektbestand.md#medien-und-geladene-dateien) for the later figures.
- The [release workflow](../../.github/workflows/provider-generate.yml) checked the four folders listed above for 1.0.4. [Release checks](../Release.md#local-checks-without-credentials) cover matching interfaces and versions, lossless ZIP compression, the Gazette provider and exact archive contents.

### Offline results

The final run passed 161 Lua 5.1 programs, 225 Node tests with zero skipped and 16 packaging and release tests. The Phase 0 baseline was 151, 223 and 14 respectively. TGA validation checked 3,760 files without repacking. Five snow palettes and 18 packaged guide links passed. The first run exposed two stale hand-built API fixtures in the storm and winter harmony tests. Both now validate the provider registration and retain their original texture counts.

A separate full-source BigWigs smoke build in a temporary repository passed Gazette verification and a byte comparison of all 5,402 archive files, including the license. The subsequent lifecycle fix for self-cancellation was covered by the final suite, including its smaller BigWigs fixture. The Phase 2 smoke build stayed local.

### WoW Forever sign-off checklist

This checklist records the original Phase 2 test plan at UI scales 0.75 and 1.00. For new tests, record client build, BBF version, settings, observations and any errors in the active issue.

- [ ] Start without BBF. Confirm the sibling stays unloaded and native player, target, minimap, title and gamepad controls retain their effects.
- [ ] Enable BBF and reload. Check Classic, HD, compact and mirrored frames, Big Debuffs, elite ornaments and changes of target type.
- [ ] Check the Classic minimap, rotating map and moved title. Confirm the overlay always passes clicks through.
- [ ] Enter combat without a target, acquire one and change targets. Check protected actions and refresh after combat.
- [ ] Disable the sibling, reload and confirm native fallback and saved settings. Compare live CPU and memory in Addon Profiler with identical weather, seed and visible HUD.
