# Skycoat integration API v1

[Architecture migration #73](https://github.com/simonjacknine/skycoat/issues/73) · Phase 1 · [Surface ownership #61](https://github.com/simonjacknine/skycoat/issues/61)

An integration chooses where a prepared palette can safely appear. Skycoat owns the weather, clocks, layout queue, animation, texture loading and panel lifetime. Registration works on either side of `PLAYER_LOGIN`. An external adapter needs a TOC dependency on `Skycoat` and uses the public `SkycoatWeatherProfiles` table.

## Minimal adapter

This example assumes a fictional `ExampleUI` with a stable `ApplyLayout` method and a verified player rim. The adapter's own namespace supplies the authored `playerRim` profile. The profile uses the same dimensions, layers and variants as `RegisterProfile`.

```lua
local packageName, adapter = ...
local api = SkycoatWeatherProfiles
local remove, reason = api.RegisterIntegration("ExamplePlayer", {
    apiVersion = 1,
    package = packageName,
    addon = "ExampleUI",
    priority = 10,
    detect = function()
        return type(ExampleUI) == "table"
    end,
    palettes = function()
        return { playerRim = adapter.playerRim }
    end,
    resolveSurfaces = function(ctx)
        return {{
            id = "player",
            preset = "playerRim",
            getFrame = function()
                local host = ExampleUI.Player
                if not host then return nil end
                if host.layout ~= "Classic" or not host.Rim then return false end
                return host, host.Rim
            end,
            capabilities = { portraitFrost = false, densityScale = 0.5 },
        }}
    end,
    bindInvalidation = function(invalidate, watch)
        watch(ExampleUI, {"ApplyLayout"}, function()
            invalidate("player")
        end)
    end,
})
if remove then adapter.unregister = remove else print(reason) end
```

Use a stable, unique ID. Successful registration returns an idempotent removal function, including when activation must wait. A rejected registration or synchronous initialization failure returns `nil, reason`. An asynchronous failure appears in `/skycoat status`. Call the removal function before replacing a declaration.

## Activation and ownership

1. Optional `addon` gates activation on the shared, cached folder check or its `ADDON_LOADED` event. Optional `detect(ctx)` may decline activation. Skycoat retries a declined detection at login and, when there is no folder gate, on an add-on event matching the integration ID. No polling is involved.
2. Optional `palettes(ctx)` returns a private map of preset names to profiles. A missing local preset can use a published `RegisterProfile(surfaceId, preset, profile)` layout. Loading or replacing that public profile already invalidates its surface. Integrations can reuse the same local name independently.
3. `resolveSurfaces(ctx)` runs once per activation. Return a nonempty array with one declaration per unique surface ID. A public declaration supplies `id`, `preset` and `getFrame()`. Use existing IDs to share the corresponding settings. A new ID joins the same layout queue. Each integration gets its own `ctx.id`, `ctx.apiVersion`, `ctx.invalidate` and weak-key `ctx.frames` table.
4. For each surface, an explicit `RegisterTarget` wins, including a resolver returning nil. Only `RegisterTarget(key, nil)` releases it. Otherwise Skycoat tries candidates by descending integer priority (default 0), then ascending case-sensitive ID. The native resolver runs last and must independently validate its artwork. One surface can never have two active owners.

| Result of `getFrame()` | Outcome |
| --- | --- |
| `parent, anchor` or `parent` | Use the verified region, defaulting to the parent. Dimensions come from the anchor in the host's UI units. |
| `nil` | Delegate to the next candidate. Use this when the integration does not own the current layout. |
| `false` | Suppress the surface. Use this for replacement artwork that the adapter cannot safely identify. |
| Hidden, restricted or invalid region, missing preset or failed visibility check | Retire the previous overlay and wait for invalidation. |
| Callback throws | Disable the failing integration for all its keys, release its listeners and allow eligible alternatives to resolve. |

The optional `visible(parent, anchor, preset, profile)` predicate runs at selection and may recheck a prepared panel during combat. Keep it read-only and free of geometry queries. The bundled adapter can also pass a fitted profile, class mask, dormant state, alternate panel and contour through the private resolver. The public five-value `RegisterTarget` contract remains unchanged.

## Placement and capabilities

Optional `anchors = {top=0, left=0, right=0, bottom=0}` values are signed offsets in host units. Positive values inset the corresponding edge. Skycoat validates the resulting size and applies the offset once to its own panel.

Set `capabilities` on the integration or an individual surface. A surface value takes precedence. Omitted values retain authored behavior. Filtering happens during binding, before allocating texture regions and subscribing to classes. Shared profiles remain unchanged.

| Setting | Effect |
| --- | --- |
| `snowCap = false` | Skip settled snow, lips, snow slides and drifting snow. |
| `icicles = false` | Skip icicles, frozen fringes and ice chips. |
| `portraitFrost = false` | Skip layers marked `glass`. |
| `rainDrips = false` | Skip runoff and retain the water film. |
| `allowSlides = false` | Skip snow slides and sand streams supported by deposits. Airborne sand remains available. |
| `densityScale = 0..1` | Keep a deterministic fraction of eligible emitters per registered particle class and snowfall, rounded up. Paired rain lanes remain together. |

## Invalidation and failure handling

- `bindInvalidation(invalidate, watch)` may return one teardown function for resources the adapter owns. `watch(object, methods, callback)` subscribes to supported unprotected methods. Skycoat detaches the listener on retirement. The underlying secure hook can remain installed until reload. Use ordinary layout events for protected hosts.
- Invalidate only the affected key. A lower-ranked candidate cannot disturb a higher-ranked bound owner. A higher-ranked candidate can announce a newly available frame. The existing dirty queue coalesces bursts and retains its three-bind limit per timestamp and frame deadline.
- During lockdown, visibility checks can hide or restore prepared panels. Frame discovery, resizing, reparenting, activation and adapter teardown wait for `PLAYER_REGEN_ENABLED` or a safe world entry. Retirement makes stale invalidators inert immediately.
- Never add fields to another add-on's frames. Store side data in `ctx.frames[frame]` and keep references to the key out of its value, including captured references in closures. Released panels forget their host and anchor. The BBF fit cache uses weak values.
- `/skycoat status` reports owner and layout or an idle reason for registered surfaces, and names failed integrations and stages. Use `package` for the adapter's own add-on folder in restricted-action diagnostics. The optional `command`, `help` and `report(say)` fields support adapter diagnostics. Built-in commands take precedence.

## Phase boundary and verification

[The Phase 0 audit](bbf-decoupling-audit.md) records the baseline. Phase 1 routes BBF player, target, minimap and title behavior through [BBFIntegration.lua](../../Skycoat/BBFIntegration.lua). Native artwork policies remain local. The shared gamepad arcs, palette sources, assets and two-folder package stay in place until Phase 2.

With BBF absent, the Lua client fixture observed one folder query and no active BBF owner. Both shipping TOCs still execute eight BBF runtime files and five BBF palette files. Omitting the runtime files in [the optional adapter test](../../tests/integration_optional.lua) also leaves native player, target, map and title bindings usable. The uncompressed `Skycoat` directory grew by 27,208 bytes against `04509e41`. `Skycoat_Palettes` remained at 321,692,634 bytes. These measurements describe source loading and packaged files. Live texture residency and CPU cost require the game client.

Run `python tests/run.py` for the ownership, lifecycle, observer, capability, cleanup and failure regressions in `tests/integration_*.lua`, the Classic cache regression in `tests/profile_bbf_lifecycle.lua` and all existing playback checks. Before extraction sign-off, check native and BBF layouts in WoW Forever at UI scales 0.75 and 1.00, including reload, Big Debuffs, first combat target, minimap rotation, protected actions and click-through.

### Offline results

| Check | Phase 0 | Phase 1 |
| --- | --- | --- |
| Lua 5.1 programs | 151/151 | 159/159 |
| Node tests | 223/223 | 223/223, zero skipped |
| BigWigs, Gazette, ZIP and CurseForge | 14/14 | 14/14, including the offline BigWigs packaging test |
| TGA validation | 3,760 | 3,760, zero repacked |
| Registered media | 20 core and 5,289 palette paths | All 5,309 accounted for |
| Snow proof and packaged guides | 5 palettes and 18 links | 5 palettes and 18 links |

The Lua suite passed the existing frame deadline, late load, action lockdown, palette residency and texture lifecycle tests. The new ownership regression reproduced an inactive adapter removing the active target panel during combat. After the fix, removing that adapter leaves the selected panel visible. A separate Lua 5.1 run exercised the example above with a simulated host and a layout change.
