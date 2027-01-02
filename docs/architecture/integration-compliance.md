# Integration checks

[Architecture migration #73, Phase 3](https://github.com/simonjacknine/skycoat/issues/73) · [Integration API v1](integration-api-v1.md) · [Shared test](../../tests/contracts/integration_compliance.lua)

Run `python tests/run.py --suite contracts` from the repository root with Python 3.12 and Lupa 2.x. Each package and load order gets a fresh Lua 5.1 runtime. The [checks workflow](../../.github/workflows/checks.yml) runs the contracts before the rest of the Lua suite. The default `python tests/run.py` runs both.

## Test surfaces

| Package | Startup and late activation | Change exercised |
| --- | --- | --- |
| [Skycoat_BetterBlizzFrames](../../tests/contracts/Skycoat_BetterBlizzFrames_fixture.lua) | The mock client delivers the BetterBlizzFrames event before Skycoat or after login. Automatic loading gets a single chance on the host event. An early host exercises login recovery. | Switch the target from mirrored atlas art to the reduced large health bar and back through the host's setters. |
| [Skycoat_FractureTest](../../tests/contracts/Skycoat_FractureTest_fixture.lua) | Load the development TOC after the shared palettes, either before login or after native playback starts. It replaces the native player profile through `RegisterProfile`. | Reduce three layers to the snow lip, restore the original profile and verify the source of the displayed texture. |
| [Skycoat_FlareUI](../../tests/contracts/Skycoat_FlareUI_fixture.lua) | Development only. Skip automatic loading and recover an early or late host through the main package discovery path. Check host callbacks and session cleanup in the [tracker tests](../../tests/integrations/flare_live.lua). | Change the tracker width from 260 to 500 UI units and back. Verify both rails, the minimized title, standalone plus, reopening and texture retirement. |
| [Skycoat_GenericTest](../../tests/contracts/Skycoat_GenericTest_fixture.lua) | The mock UI replaces the native player frame before login or after native playback starts. | Resize the [generic three-slice preset](generic-flipbooks.md) between 120 and 420 UI units through the host observer. |

Each package also has an absence case. Native snow must appear without loading the optional package. The BBF case additionally checks that Skycoat skips the load-state query for an absent host. The [recovery tests](../../tests/integrations/integration_recovery.lua) suppress automatic `LoadWith` handling to check the real startup path for enabled but unloaded siblings. The [Classic minimap test](../../tests/integrations/bbf/profile_minimap_bbf.lua) verifies the ring and both supported title anchors.

The [FlareUI replay](../art/FlareUI/README.md#repeat-the-offline-measurements) requires a pinned host source tree and runs separately from the contracts. It exercises units, minimap controls, action bars, end caps, XP and chat in addition to the tracker. Use the [FlareUI weather matrix](flareui-weather-matrix.md) for expected placement and manual checks.

See [runtime reliability](runtime-reliability.md) for the visibility matrix and installation checks.

## What fails the build

- **Loading.** The expected surface must bind and show weather. Loading an add-on without acquiring the expected artwork fails the check.
- **Lockdown.** Host changes and a burst of 30 public invalidations run in separate combat windows. Each must produce zero layout resolutions in combat and one after it. The [frame guard](../../tests/helpers/foreign_frames.lua) detects direct writes to foreign frames and regions, including existing fields. Combat geometry reads fail even if the integration catches the error.
- **Cleanup.** The test holds replacement textures cold, checks that old playback stopped, then publishes the replacement. It disables the module during a second load after a retry. The already queued timer must drain once. No shown weather textures, playing or paused groups, loop callbacks, subscriptions or further timer work may remain. The test re-enables the module and removes the registration twice.
- **Scheduling.** The [budget checks](../../tests/helpers/integration_budget.lua) queue the real surface alongside four probes. At most three bindings may start per frame. A simulated 0.75 ms per binding permits two. Weather events and updates at the same timestamp share a 1.5 ms deadline outside combat and 0.8 ms in combat. Remaining work must finish on later frames.
- **Failure isolation.** A higher-priority candidate on the same surface exercises the public API. A missing getter fails registration. A getter returning `nil` yields to the working surface. A thrown error retires and diagnoses the faulty candidate exactly once while the original surface stays active.

The simulated clock checks scheduling decisions. Measure CPU cost with a profiler in WoW Forever. The guard checks mock fields and geometry methods. Client taint, secure actions, appearance at both UI scales and click-through still need in-game verification.

## Adding an integration

1. Add a `tests/contracts/*_fixture.lua` descriptor for every registered ID. Set `package` to the TOC folder and `integration` to the literal ID passed directly to `RegisterIntegration`. Use a separate descriptor for each ID in the same package. For an embedded adapter that remains loaded in the absence case set `shared=true`. A separate profile-only package uses `profileOnly=true` without `integration`. The runner checks Lua files listed by the core, sibling and test TOCs. It rejects missing, duplicate and unmatched descriptors and indirect registration names. Run `python tests/test_integration_inventory.py` to check discovery.
2. Select one supported surface as `key`. Implement `open(order, options)` returning the test client, Skycoat namespace, captured animation groups and optional host context. Pass through the isolated settings and material readiness table. Build the native frame tree and call `options.beforeLoad(client)` before any Skycoat Lua runs.
3. Implement `load` for late activation, `absent` for the native baseline and `active` for the expected binding. Check actual artwork when the fourth argument to `active` is true. Keep assertions read-only so they cannot trigger a new layout resolution.
4. Implement `switch(client, guard, context, alternate)` with a real reversible layout or profile change. Use `guard.host` only around simulated host edits. Implement `remove(client)` using the integration's unregister handle or the profile API. Run the contracts and the full suite.
