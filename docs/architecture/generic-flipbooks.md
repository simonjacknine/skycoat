# Shared FlipBook presets

[Architecture migration #73, Phases 4 and 6](https://github.com/simonjacknine/skycoat/issues/73) · [Integration API v1](integration-api-v1.md) · [Reference adapter](../../tests/addons/Skycoat_GenericTest/Adapter.lua)

A standard adapter declares `apiVersion=1`, `kind="generic"`, a surface ID, a preset name and a frame getter. Skycoat waits for the shared palette provider, chooses a size during layout and owns all weather regions. The [14-line example](../../tests/addons/Skycoat_GenericTest/Adapter.lua) targets a fictional rectangular player frame. It lives under `tests/addons` and is excluded from release archives.

Use `watch(host,"layout",callback)` in `bindInvalidation` to subscribe to size, show and hide events on an unprotected host. The helper uses native script hooks where available and falls back to secure method hooks. A protected host needs a safe external layout notification. The callback should only invalidate the affected ID. The normal layout queue handles event bursts and combat deferral.

## Available shapes

All three [presets](../../Skycoat_Palettes/Generic/Presets.lua) reuse painted growth and thaw stages, snowfall, rain, water film, runoff, storm, lightning, wind, dry and wet sand, airborne sand and fog. Ordinary class switches, material clocks and motion policies apply. Existing native and fitted surfaces keep their own profiles.

| Preset | Supported dimensions in host UI units | Contact and placement |
| --- | --- | --- |
| `rect_3slice_pixelborder` | Width 80–1,060 and height at least 12 | Snow endcaps and clipped center strips. Grid and XP supply wet, sandy and atmospheric layers |
| `grid_slot_square` | Square sides 32, 36, 40 or 45 | Top rim, immersive inner snow, square water and compact weather strips |
| `circle_ring_standard` | Diameters 36, 48, 96, 120 or 192 | Portrait ice, snow and sand, masked snowfall, round water and circular atmospheric layers |

Dimensions come from the anchor after insets. At scale 1, each reference UI unit corresponds to one pixel. Square and circular presets allow less than 0.01 units of rounding error on each axis. A valid host with unsupported dimensions stays idle until its next layout notification. Return `nil` from the getter when the adapter wants to yield ownership instead.

A layout invalidation during combat hides stale generic artwork until the next safe layout pass. This includes host resize notifications, UI scale changes, display changes and Edit Mode layouts. No geometry reads occur during lockdown. Unrelated visibility events cannot restore a suspended binding.

## Rectangular layout

The endcaps are always 30.6 × 8.4 units. Only the left static cap reverses its U coordinates. A mouse-transparent child between the caps clips the full-size center layers. Its left and right insets are both 21 units. A feathered mask overlaps the caps at both ends. The native FlipBook controls the moving texture's UVs.

| Maximum width | Example width | Visible center | Authored snowfall canvas | Source |
| ---: | ---: | ---: | ---: | --- |
| 192 | 120 | 78 | 152 × 12 | Minimap header |
| 308 | 240 | 198 | 269 × 26 | Tracker rail |
| 460 | 420 | 378 | 419 × 24 | Chat sill |
| 600 | 560 | 518 | 562 × 44 | Action bar |
| 1,060 | 900 | 858 | 1,020 × 38 | XP bar |

[GenericRig.lua](../../Skycoat/Engine/GenericRig.lua) selects the first fitting bucket. The provider constructs a requested family once, and each surface caches a private copy of each selected bucket. Width changes within a bucket keep the same source dimensions. The two widest buckets use existing wide canvases, so they need no repeated tiles.

When a mask is cold the affected layers remain idle. Once the mask is ready the existing scheduler repaints those layers. An expired mask leaves the affected rows hidden until a rebind. A binding change cancels pending mask work and detaches the mask from both material buffers, including wet sand. Center and outer textures stay on their original frames when reused.

## Verification

- Run `python tests/run.py --suite contracts` for absent, early and late loading, combat, error isolation, teardown and scheduling.
- Run `python tests/run.py` for the full Lua suite. [Placement and lifecycle](../../tests/engine/generic_rig.lua) covers dimensions, isolation, clipping, mirroring, mask expiry, failed attachment and switching shapes. [Weather coverage](../../tests/engine/generic_weather.lua) exercises six weather scenarios through public registration. [Combat resizing](../../tests/integrations/generic_lockdown.lua) verifies suspension and rebinding. [Frame deadlines](../../tests/engine/frame_deadline.lua) compares a single active snowfall FlipBook with the native player at 30 and 144 Hz. It checks work counts and preserves the 1.5 ms and 0.8 ms scheduler limits.
- Run `python tests/generic_flipbooks.py` to inspect the mask lanes and all 160 snowfall cells at the five example widths and check lightning visibility across seven clipped widths. Run `python dev/pipeline/audit_weather_assets.py` to verify paths against the shipped TOCs.
- In WoW Forever, check scale 0.75 and 1.00, seams during growth and thaw, clipping during resize, click-through and protected actions. Use an in-game profiler for CPU measurements. Offline checks cover anchors, assets and scheduler behavior, leaving visual and live performance approval to the client.
