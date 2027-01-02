# Working on Skycoat

Start with the requested behavior and its owning module. Use the relevant row below and follow the [add-on load order](Skycoat/Skycoat.toc) when tracing dependencies.

| Task | Start here | Tests |
| --- | --- | --- |
| Weather input, zones, simulation | [Core](Skycoat/Core/) for live data, model and startup, [Climate](Skycoat/Climate/) for daylight and zones | [Climate](tests/climate/) |
| Demos and manual weather | [Preview loader](Skycoat/Core/Preview.lua) and [on-demand scenarios](Skycoat_Preview/Skycoat_Preview.toc) | [Loading](tests/climate/preview_loading.lua) and [scenes](tests/climate/scenes.lua) |
| Binding, playback, motion, scheduling | [Engine](Skycoat/Engine/) | [Engine](tests/engine/) |
| Native frame anchors, masks, classes | [Blizzard profiles](Skycoat/Profiles/Blizzard/) | [Profiles](tests/profiles/) |
| Options, onboarding, inspector, minimap button | [UI](Skycoat/UI/) | [UI](tests/ui/) |
| Artwork, variants, transitions | Follow the [palette production checklist](docs/art/palette-production.md) and [palette load order](Skycoat_Palettes/Skycoat_Palettes.toc) | [Assets](tests/assets/) and [playback](tests/engine/profile_playback.lua) |
| External UI | Read the [integration guide](docs/architecture/ui-integration-guide.md) and [API v1](docs/architecture/integration-api-v1.md) before changing [integrations](Skycoat/Core/Integrations.lua) | [Integrations](tests/integrations/) and [contracts](docs/architecture/integration-compliance.md) |

## Runtime rules

- Bake geometry, paths, masks and particles in `dev/`. Use native FlipBooks, clipping and prepared coordinates. Keep frame ticks free of scans, polling, allocations, geometry calculations, `GetRect` and `SetPoint`.
- Route repeated motion through [ProfileMotion](Skycoat/Engine/ProfileMotion.lua) and texture swaps through [ProfilePlayback](Skycoat/Engine/ProfilePlayback.lua) and [ProfileTextures](Skycoat/Engine/ProfileTextures.lua). Preserve motion keys, `Media/` paths, independent simulation and animation speeds, category rates and class toggles.
- Keep overlays passive and click-through. Never add wiping, hit tests, gestures or simulated input. Never write to host frames. Use weak keys, isolate callbacks with `pcall`, coalesce invalidations and defer protected work until `PLAYER_REGEN_ENABLED`.

## Adding a host

Compare every external contact with its Blizzard equivalent under identical weather, tier, seed and speed. Inherit native class gates, masks, motion, coverage and occupied-button behavior through the [shared layout tools](docs/architecture/integration-api-v1.md#inheriting-native-weather). Record explicit exceptions in the host matrix. Test appearance, removal and reacquisition, including combat and scaled layouts.

Run `/skycoat inspect` outside combat and use the [request form](.github/ISSUE_TEMPLATE/ui-integration.yml). Prefer [shared presets](docs/architecture/generic-flipbooks.md). Keep custom adapters and exclusive art in [on-demand siblings](docs/architecture/integration-api-v1.md#on-demand-packages) like [BetterBlizzFrames](Skycoat_BetterBlizzFrames/Skycoat_BetterBlizzFrames.toc). Set both `LoadWith` and `X-Skycoat-Host` to the host folder. Test startup when automatic loading is skipped and ensure no sibling code or art loads without the host.

## Verification

- **Documentation only** — Check links and run `git diff --check`.
- **Runtime or assets** — Run the [full checks](README.md#development). Preserve [frame deadlines](tests/engine/frame_deadline.lua), residency, teardown, combat and archive checks.
- **Lua tests** — `python tests/run.py` runs Lua 5.1 units and contracts. Append `--suite contracts` for integration contracts alone. Keep support files in `tests/helpers/` and `tests/fixtures/`. Pair each registration with a `tests/contracts/` descriptor, including embedded integrations. Run `python tests/test_integration_inventory.py` when changing discovery.
- Extend the [visibility matrix](docs/architecture/runtime-reliability.md) when adding weather or surfaces. Exercise missed host loads and use `/skycoat doctor [surface]` for client reports. Require the candidate checklist before tagging.
- Report what passed, failed or was skipped. Separate offline results from in-game observations. Compare CPU with Addon Profiler under identical HUD, scene, seed, intensity and UI scale. Visual changes require explicit review.

## Releases

Before generating notes, packaging a release, tagging or publishing, apply the [Addon Gazette editorial guide](https://github.com/simonjacknine/addongazette/blob/main/docs/PATCH_NOTES_EDITOR.md). Compare against the last published version. Lead with required player actions, merge duplicates and include only confirmed player-visible changes.

Align `CHANGELOG.md` and `CHANGELOG.de.md`. Preserve published entries and release IDs. Review Gazette and CurseForge previews or their text fallback. Keep generated `GazetteProvider.lua` beside the main TOC. Follow the [release workflow](docs/Release.md) and [local package checks](docs/Release.md#local-checks-without-credentials).

## JackNine development workflow

Apply the versioned [JackNine Development Standard](docs/DEVELOPMENT_WORKFLOW.md) on every task, including when Superpowers is unavailable. Follow existing project-specific checks and release instructions. Default to **local iteration** on a scoped branch/worktree: implement, test, prepare local test artifacts and keep local checkpoints/commits as appropriate. Do not push, open a PR or request a remote review merely because a task or chat turn is finished. **GitHub delivery** begins only on explicit maintainer handover for the scoped work, including a task explicitly requested through PR/merge. Feedback or local acceptance alone is not handover. Audit the entire outgoing history and current diff before pushing. AI may merge only after authorized handover, authenticated Codex Code Review of the exact current PR head without unresolved blocking findings, all required checks passing, and no required in-game/manual test or other human approval outstanding. Recheck after changes; never bypass protections. Do not publish, tag or upload a release without explicit maintainer authorization. Keep private captures, credentials and unrelated local data out of Git and release artifacts.
