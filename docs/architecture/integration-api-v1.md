# Skycoat integration API v1

[Architecture migration #73](https://github.com/simonjacknine/skycoat/issues/73) · [Phase 3 integration checks](integration-compliance.md) · [Surface ownership #61](https://github.com/simonjacknine/skycoat/issues/61)

An integration chooses where a prepared palette can safely appear. Skycoat owns the weather, clocks, layout queue, animation, texture loading and panel lifetime. Registration works on either side of `PLAYER_LOGIN`. An external adapter needs a TOC dependency on `Skycoat` and uses the public `SkycoatWeatherProfiles` table.

For a straight or rounded rectangular rim, vertical rail, square slot or circular button, use [shared FlipBook presets](generic-flipbooks.md). The generic adapter waits for the provider automatically and selects a prepared profile by size. Supply a preset name and omit the private `palettes` factory.

For inspection, references and custom exports, see the [UI integration guide](ui-integration-guide.md).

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

## On-demand packages

For a bundled integration with private artwork, name the folder `Skycoat_ExampleUI` and use the exact host folder name in its TOC.

```toc
## Dependencies: Skycoat
## LoadOnDemand: 1
## LoadWith: ExampleUI
## X-Skycoat-Host: ExampleUI
```

In WoW Forever an enabled sibling can remain unloaded after the host starts. At `PLAYER_LOGIN`, Skycoat reads the installed folder names once and checks custom metadata only for its own siblings. It reconciles pending host notifications and requests an unregistered sibling if its host is loaded. Later hosts wake their adapters through `ADDON_LOADED`. A disabled sibling stays disabled. Load requests during combat wait for the next safe resume. Failures appear in `/skycoat status`.

Use the [recovery test](../../tests/integrations/integration_recovery.lua) to exercise startup with automatic loading suppressed. Explicitly registered and independently distributed integrations can still use the API without discovery.

## Activation and ownership

Omit `kind` for an ordinary preset or specify `"generic"` for shared shapes or `"hero"` for fitted art. Unknown kinds fail registration. A surface's `id` controls its settings. Optional `role` only confirms that mapping. Use `unit_player` with `player` or `unit_target` with `target`. Omit it for other IDs.

1. Optional `addon` gates activation on the shared, cached folder check or its `ADDON_LOADED` event. Optional `detect(ctx)` may decline activation. Skycoat retries a declined detection at login and, when there is no folder gate, on an add-on event matching the integration ID. No polling is involved.
2. Optional `palettes(ctx)` returns a private map of preset names to profiles. Returning the bare exported profile fails activation. A missing local preset can use a published `RegisterProfile(surfaceId, preset, profile)` layout. Loading or replacing that public profile already invalidates its surface. Integrations can reuse the same local name independently.
3. `resolveSurfaces(ctx)` runs once per activation. Return a nonempty array with one declaration per unique surface ID. A public declaration supplies `id`, `preset` and `getFrame()`. Use existing IDs to share the corresponding settings. A new ID joins the same layout queue. Each integration gets its own `ctx.id`, `ctx.apiVersion`, `ctx.invalidate` and weak-key `ctx.frames` table.
4. For each surface, an explicit `RegisterTarget` wins, including a resolver returning nil. Only `RegisterTarget(key, nil)` releases it. Otherwise Skycoat tries candidates by descending integer priority (default 0), then ascending case-sensitive ID. The native resolver runs last and must independently validate its artwork. One surface can never have two active owners.

| Result of `getFrame()` | Outcome |
| --- | --- |
| `parent, anchor` or `parent` | Use the verified region, defaulting to the parent. Dimensions come from the anchor in the host's UI units. |
| `nil` | Delegate to the next candidate. Use this when the integration does not own the current layout. |
| `false` | Suppress the surface. Use this for replacement artwork that the adapter cannot safely identify. |
| Hidden, restricted or invalid region, missing preset or failed visibility check | Retire the previous overlay and wait for invalidation. |
| Callback throws | Disable the failing integration for all its keys, release its listeners and allow eligible alternatives to resolve. |

The optional `visible(parent, anchor, preset, profile)` predicate runs at selection and may recheck a prepared panel during combat. Keep it read-only and free of geometry queries. A fitted adapter can also supply a profile, class mask, dormant state, alternate panel and contour through its layout resolver. The public five-value `RegisterTarget` contract remains unchanged.

## Player preferences

Choose a stable surface ID. A provider taking over `target` inherits the player's
target choices. An independent ID gets its own entry under **Frames → Effects by
frame**. Skycoat derives the list from prepared or registered palettes, authored
variants, effect classes and capabilities. Hidden surfaces can use the declared
preset before their next binding. Fitted layouts use the resolved profile once
prepared. Opening settings never calls `getFrame` or fits a layout.

The frame profile follows the same ID across providers. Use `minEffect` on
layers and the profile's `immersive` list for optional artwork. Skycoat resolves
the frame override, the Action Bars group where applicable and finally the
global preset during binding. A profile change can reuse your registered
layout. No adapter-specific settings or weather clocks are needed.

The engine owns storage, global switches, per-surface exclusions and teardown.
Keep disabled layers in the shared palette so they can be restored without
touching the host. Register a replacement profile when its contents change.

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

- `SkycoatWeatherProfiles.GetIntegrationState(id)` reads the registration by integration ID without resolving frames. It returns `ACTIVE`, `WAITING`, `FAILED` or `STOPPED` for a valid ID. A second result can describe the wait or the failed stage. Invalid IDs return no result. Check this on demand because a successful registration can fail during a later bind, even before deferred teardown. An active owner may still have individual hidden or unsupported surfaces.
- `bindInvalidation(invalidate, watch)` may return one teardown function for resources the adapter owns. `watch(object, methods, callback)` subscribes to supported unprotected methods. Skycoat detaches the listener on retirement. The underlying secure hook can remain installed until reload. Use ordinary layout events for protected hosts.
- Invalidate only the affected key. A lower-ranked candidate cannot disturb a higher-ranked bound owner. A higher-ranked candidate can announce a newly available frame. The existing dirty queue coalesces bursts and retains its three-bind limit per timestamp and frame deadline.
- During lockdown, visibility checks can hide or restore prepared panels. Frame discovery, resizing, reparenting, activation and adapter teardown wait for `PLAYER_REGEN_ENABLED` or a safe world entry. Size and layout invalidations suspend generic panels through the next safe rebind. Retirement makes stale invalidators inert immediately.
- Never add fields to another add-on's frames. Store side data in `ctx.frames[frame]` and keep references to the key out of its value, including captured references in closures. Released panels forget their host and anchor. The BBF fit cache uses weak values.
- `/skycoat status` reports owner and layout or an idle reason for registered surfaces, and names failed integrations and stages. Use `package` for the adapter's own add-on folder in restricted-action diagnostics. The optional `command`, `help` and `report(say)` fields support adapter diagnostics. Built-in commands take precedence.

## External effect classes

`RegisterClass` protects the four runtime callbacks individually. Treat the weather model as read-only. Top-level writes use scratch fields private to the class and model. Never mutate nested weather data or retain the view.

- `sample` returns a finite amount, optionally followed by a thaw flag, serial, broken flag, mass and repair amount. Flags are booleans. Other values are finite numbers.
- `advance` may return a finite number or nothing.
- `steady` returns a boolean. `pulse` returns a boolean, a finite phase and a positive finite duration.

On an exception or an invalid result, Skycoat disables the class for the session, stops dependent playback and reports the failing stage in `/skycoat status`. Saved preferences remain unchanged.

## Fitted layouts in a sibling add-on

A custom adapter with measured artwork declares `kind = "hero"` and its own `package` folder. Each surface may use `resolve(key, lookup, prepare, ordered)` in place of the ordinary preset and getter. The first result is the layout ID, `nil` to delegate or `false` to suppress. The remaining results are the parent, anchor, width, height, blocked classes, fitted profile, dormant flag and optional alternate. Layout IDs, including any `alternate.layoutID`, must be readable, nonempty strings. A supplied class mask must be a table and a supplied dormant flag must be boolean. Invalid results retire the adapter. The normal restrictions on parent and anchor apply. The adapter can request the measured layout helpers with `GetLayoutTools(1)`. The five-value override API stays unchanged.

- `lookup(layout)` is scoped to the current surface. It returns an isolated copy on first use and reuses it on subsequent fits. Register a replacement table to publish an updated source profile. Weak keys allow replaced sources to expire.
- For `actionbar2` through `actionbar8`, a fitted adapter can also request `UI-HUD-ActionBar-Frame-Horizontal` or `UI-HUD-ActionBar-Frame-Vertical` when the host reuses main-bar artwork. A surface-specific profile takes priority. The fallback copies the main contour with the requesting bar's snow seed. Blizzard's native bar eligibility remains unchanged.
- Set `requiresPalettes = true` to wait for the shared palette package. Its last TOC entry registers a versioned factory through `RegisterPaletteProvider(1, factory)`. Only that package publishes the provider. The integration receives its own tools in `ctx.tools` during activation. The host gate, palette gate and combat restrictions all apply.
- Store fitted profiles and adapter-only presets in the sibling namespace. Return the preset map from `palettes(ctx)`. Skycoat resolves the fitted profile first, followed by a private preset and finally a registered layout for this surface.
- Request `ctx.tools.buttonWeather()` for native Immersive action-bar strips and individual button layers. Use `ctx.tools.chatVeil()` for the shallow, single-edge interior of a larger surface. Each call returns an isolated copy with native motion settings. Cache the result per adapter or layout.
- On a target with a busy lower edge, use `targetFoot.sand = "still"` to stop releases that require a sand deposit (`loop.support = "sand"`). Deposits stay visible and airborne gusts keep playing. Leave this entry unset for short side releases that clear the auras. Setting `sandstorm = "hide"` hides the entire class, including the gusts.

### Inheriting native weather

Start with the native equivalent of each contact. Keep its effects, tiers, motion and exclusions unless the integration has an explicit visual extension. Compare actual visibility against the same seed, weather and speed. The [FlareUI matrix](flareui-weather-matrix.md) records the additional framed contacts and the drawer exclusion.

Use the following helpers on `ctx.tools` during layout resolution. Cache the fitted profile until its geometry, artwork, icons or exposed slots change. Never sample host geometry on a weather tick.

| Helper | Input and result |
| --- | --- |
| `unitPlate(right)` | An isolated native I05 ice plate and break animation for the right (player) or left (target) edge |
| `unitSnowfall()` | A copy of the native airborne snow layer for the exposed unit frame and portrait span. Retain its intensity and motion settings. |
| `unitSnow(player)` | Fresh native inner snow and metal seam layers for the player (true) or a normal C60 target (false). Both include growth and thaw stages. |
| `targetRain()` | An isolated copy of the native target rain definitions. Pair with `playerRain` for the opposite edge. Fit the flow to the frame and keep falling drops at their original size. |
| `verticalStrips()` | A copy of the native column materials, drainage and motion definitions. Keep airborne layers above a thin trim and limit releases to their authored paths. |
| `actionContact(lower, upper, clearance)` | Each box has `x`, `top`, `width`, `height` and effective `scale`. Returns the horizontal intersection in lower-box units when the gap is within clearance. |
| `actionShadow(spans, lower, upper, clearance, upperSpec)` | Append supported intervals to a local list. Omit the spec for a continuous ledge. |
| `actionExposure(spec, spans)` | Return the exposed socket bits after projection. Use them as `spec.exposed`. |
| `actionGrid(key, spec)` | Fit the native button bank and masks. Return this same profile from the resolver. A covered grid retains only Immersive interiors. |
| `xpExposure(width, spans)` and `maskedXP(left, right, leftBits, rightBits)` | Project onto the two native 12-column windows. Pair equal-width XP profiles fitted in local units. Suppress both-zero results and use the ordinary XP profile when completely clear. |

The grid spec uses a 45-unit button, `count` from 1 to 12, `stride` along the fill direction, `padding`, and booleans `horizontal`, `right` and `bottom`. In each bit set, the least significant bit corresponds to the first host button. `support` includes visible placeholders. `icons` contains only actual visible faces. Supply `art={x=...,y=...,w=...,h=...}` in grid units for a visible frame, measured from its top left with Y increasing downward. Unknown or restricted slots must never disclose actions. See the [adapter](../../tests/addons/Skycoat_FlareUI/Bars.lua) and [coverage tests](../../tests/integrations/flare_bars.lua).

See [the BBF registration](../../Skycoat_BetterBlizzFrames/BBFIntegration.lua), [the shared provider](../../Skycoat_Palettes/PaletteTools.lua) and [the Phase 2 extraction report](bbf-extraction.md).

## Reflecting passive artwork

Set `mirrorX=true` or `mirrorY=true` on an authored passive layer to reverse its horizontal or vertical texture coordinates. Both flags together rotate the art 180 degrees. The same transform applies to growth, thaw, dry and wet buffers. The anchor stays fixed. Choose artwork whose contact and gravity still make sense after the transform.

When `ctx.tools.supportsSourceUV` is true, use `sourceUV={left,right,top,bottom}` to fit individual ledges from one passive sheet. Coordinates must increase on each axis within 0–1. A valid rectangle takes precedence over reflection. Invalid rectangles fall back to the usual mirror flags or the whole texture.

Native FlipBooks, timed sequences, falling pieces and fracture layers keep their own coordinates. Detached action bar strips retain their prepared crops. Rebinding clears unused reflections.

## Stable motion identities

Give every repeating FlipBook and every timed file strip a case-sensitive `motionKey`. Put the key on the layer itself or on each action bar strip (`top`, `left`, `right`). Use letters, digits, underscores, dots and hyphens, beginning with a letter, digit or underscore. For example, two outlets that share the same texture can use `player.rain.runoff.left` and `player.rain.runoff.right`. Keep that identity when fitting the contact to another profile, renaming the art or moving the package.

[ProfileMotion](../../Skycoat/Engine/ProfileMotion.lua) combines the target, effect class, key and duplicate ordinal at bind time. The scene seed initializes separate streams for timing and motif selection. A compatible rebind retains their positions. The current texture paths still select the actual variant banks. Static deposits, lightning and one-shot clips need no motion identity.

The `v1.` prefix is reserved for the shipped Phase 1 streams. Its fixed encoding preserves the old seed inputs across the package split. New lanes should use their own descriptive IDs. Older external layers without keys still play, but their timing now follows the order of anonymous layers within the class. Explicit IDs keep their sequence stable when other lanes move.

See the [relocation and rebind tests](../../tests/engine/profile_motion_sequences.lua) and the [BBF compatibility fixtures](../../tests/integrations/bbf/profile_bbf_rain.lua).

## Phase 1 baseline and verification

[The Phase 0 audit](bbf-decoupling-audit.md) records the baseline. Phase 1 routed BBF player, target, minimap and title behavior through one integration. At [the Phase 1 commit](https://github.com/simonjacknine/skycoat/commit/667b00bcb82115e50b633ec37b14537617efd46a), the two shipping TOCs still executed eight BBF runtime files and five BBF palette files even with the host absent. The fixture observed one folder query and no active BBF owner. The uncompressed `Skycoat` directory grew by 27,208 bytes against `8abc15f0`. `Skycoat_Palettes` remained at 321,692,634 bytes.

Run `python tests/run.py` for the ownership, lifecycle, observer, capability, cleanup and failure regressions in `tests/integrations/integration_*.lua`, the Classic cache regression in `tests/integrations/bbf/profile_bbf_lifecycle.lua` and all existing playback checks. Before extraction sign-off, check native and BBF layouts in WoW Forever at UI scales 0.75 and 1.00, including reload, Big Debuffs, first combat target, minimap rotation, protected actions and click-through.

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
