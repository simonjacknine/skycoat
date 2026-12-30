# Adding a UI integration

[Integration API v1](integration-api-v1.md) · [Preset sizes](generic-flipbooks.md) · [Contract tests](integration-compliance.md) · [Request form](../../.github/ISSUE_TEMPLATE/ui-integration.yml)

## Capture the host

1. Outside combat, type `/skycoat inspect` in chat, position the cursor over the element, then press Enter. Press Ctrl+C to copy the selected JSON and Esc to dismiss. Skycoat reads mouse focus once. A child button can be the first hit. The parent list starts with its immediate parent and stops at 12 entries.
2. Check the names before pasting into the [integration request](https://github.com/simonjacknine/skycoat/issues/new?template=ui-integration.yml). The command neither sends the report nor saves it to the account. A restricted value can appear as `null`. If the frame is inaccessible, try a visible, mouse-enabled child outside combat.
3. Include the add-on version, WoW build, layout, enabled modules and UI scale. A fictional example follows.

```json
{"frame":"MyUI_Player","parents":["MyUI_HUD","UIParent"],"truncated":false,"width":198.5,"height":71,"effectiveScale":0.75,"strata":"LOW","level":12}
```

Dimensions are UI units. For fitted artwork, identify the actual painted region with Forever UI Studio at 100% preview scale. Record the clean original, measurements, anchor, protected areas and allowed overhang. Keep originals outside the checkout and follow the [capture privacy checklist](../art/palette-production.md#2-verify-the-reference). The inspector alone cannot establish pixel contacts.

## Choose a binding

| Host | Starting point | Artwork |
| --- | --- | --- |
| Straight or rounded bar, vertical rail, square slot or circular button | [14-line test adapter](../../tests/addons/Skycoat_GenericTest/Adapter.lua) | Reuse the shared weather presets. Check supported dimensions. |
| Complex contour with private art | [BBF bootstrap](../../Skycoat_BetterBlizzFrames/Bootstrap.lua) and [package contract](integration-api-v1.md#on-demand-packages) | Keep private data in `Skycoat_HostFolder`. Declare the host in both `LoadWith` and `X-Skycoat-Host`. |
| Independently distributed integration | [Public API example](integration-api-v1.md#minimal-adapter) | Own the package, its art and its tests. |

Use the host's actual folder name and a stable integration ID. Return `nil` from the getter to yield the surface or `false` to suppress an unsafe replacement. The explicit target override has priority. Use a layout notification for size changes. Do not write to the host, poll its geometry or alter protected anchors. Use the registration's teardown function when replacing or disabling the integration.

## Validate references

Install the [development dependencies](../../README.md#development). Store one layout per folder under `docs/art` and link captures from `reference.json`. Validate before exporting.

```sh
python dev/validate_references.py docs/art/ChatFrame1-RightRail
python dev/validate_references.py
python tests/reference_schemas.py
```

The [reference schema](../../dev/schemas/reference.schema.json) covers native surfaces, composite bars, gamepad captures and add-on variants. The [Studio schema](../../dev/schemas/studio-export.schema.json) covers measurements. The validator checks linked files, region IDs, protected areas, rectangle sizes, build, profile, variant and supplied digests. Normalized overhang may extend beyond the reference box. An explicit `local-only` measurement or gamepad screenshot holds an unverified source digest. Public captures require matching bytes. Declared identical originals share a verified canonical file. The gamepad capture currently has only an external Studio digest, so its original export cannot be independently checked.

## Bake custom motion and material stages

A standard preset needs no export. For custom motion, prepare transparent PNG sheets offline, one per layer. Start from the [minimap header manifest](../art/WinterHarmony/header.flipbook.json). The example reproduces the existing 32-cell snowfall texture from its source sheet. Running it leaves the shipped profile untouched.

```sh
node dev/cli.mjs check docs/art/WinterHarmony/header.flipbook.json
node dev/cli.mjs preview docs/art/WinterHarmony/header.flipbook.json header-preview
node dev/cli.mjs export docs/art/WinterHarmony/header.flipbook.json header-export
```

Use a new output directory for each preview or export. The preview writes feathered motion sheets and unchanged material poses as RGBA images. Export writes a profile Lua file and `Media/<id>.tga` files. Include that Lua file in the sibling TOC before the adapter. The file sets `adapter[profile]` in the private add-on namespace. Return a preset map from the adapter's `palettes` factory. The surface must request the same key. Verify the placement against the original capture before accepting the art.

```lua
local addon, adapter = ...
local remove = assert(SkycoatWeatherProfiles.RegisterIntegration("ExampleHeader", {
    apiVersion = 1, kind = "hero", package = addon,
    palettes = function() return {minimapHeader = adapter.minimapHeader} end,
    resolveSurfaces = function()
        return {{id = "exampleHeader", preset = "minimapHeader",
            getFrame = function() return _G.ExampleUI_Header end}}
    end,
}))
adapter.unregisterHeader = remove
```

| Manifest field | Meaning |
| --- | --- |
| `version`, `profile`, `size` | Version 1, private profile name and [width, height] of the measured anchor in UI units |
| `layers[].id` | Unique layer name. For motion this also names a PNG beside the manifest, excluding the extension. IDs and profile names start with a letter and use ASCII letters, digits and underscores. |
| Motion `class` | One of `snowfall`, `snowdrift`, `rain`, `storm`, `wind`, `fog` or `sandstorm`. Native playback uses the shared motion policies. |
| `box` | [x, y, width, height] in UI units from TOPLEFT, positive Y up |
| Motion `book` | [columns, rows, playable frames, duration in seconds]. Frames run left to right, then top to bottom. Use power-of-two sheet dimensions up to 4096 px, with equal cells at least 8 px across each axis. |
| `motionKey` | Optional stable identity for seeded motion. Defaults to the layer ID. |
| Material `class` | `snow`, `ice`, `glaze`, `rainfilm` or `sand` |
| Material `phases` | Nonempty list of PNG names without extensions, ordered from least to most material |
| Material `thaw` | Optional second bank in the same order and of the same length. For sand it supplies wet poses. |

For example, append this layer to the header manifest after preparing `Dust.png`, `Cap.png` and `Soft.png` on identical power-of-two canvases. The full pose is exported once. File names must be distinct across layers, including on case-insensitive file systems.

```json
{"id":"Ledge","class":"snow","box":[0,8,152,12],"phases":["Dust","Cap"],"thaw":["Soft","Cap"]}
```

Fractures, rotation and fitted multi-density artwork retain their production recipes. For PlayerFrame S02/S04, `python dev/export_playerframe_snow.py --check` verifies the tracked output. Run without `--check` to bake changed sources. A matching source, motion, canvas and packed texture preserve an approved legacy rotation. A missing or changed clip uses Pillow. Use `--rebake-motion` only in a separate review checkout to compare fresh rotations. Follow the [surface export](../art/PlayerFrame-S02/README.md) for connected thaw and repair states.

## Test and review

Add a descriptor under `tests/contracts` for each integration ID, including any embedded in the same package. Run the [contract suite](integration-compliance.md), then the [full checks](../../README.md#development). Verify the layout with the host absent, loaded early and loaded late. Include a cold texture, combat changes and teardown. Check the shipped TOCs and package contents after any move.

In WoW Forever, review growth, thaw, clipping, reload, click-through and protected actions at UI scales 0.75 and 1.00. Record client measurements separately from offline checks. Obtain visual approval before replacing any shipped artwork.
