# Shared FlipBook presets

[Architecture migration #73, Phases 4, 6 and 7](https://github.com/simonjacknine/skycoat/issues/73) · [Integration API v1](integration-api-v1.md) · [Reference adapter](../../tests/addons/Skycoat_GenericTest/Adapter.lua)

A standard adapter declares `apiVersion=1`, `kind="generic"`, a surface ID, a preset name and a frame getter. Skycoat waits for the shared palette provider, chooses a size during layout and owns all weather regions. The [14-line example](../../tests/addons/Skycoat_GenericTest/Adapter.lua) targets a fictional rectangular player frame. It lives under `tests/addons` and is excluded from release archives.

Use `watch(host,"layout",callback)` in `bindInvalidation` to subscribe to size, show and hide events on an unprotected host. The helper uses native script hooks where available and falls back to secure method hooks. A protected host needs a safe external layout notification. The callback should only invalidate the affected ID. The normal layout queue handles event bursts and combat deferral.

## Available shapes

All five [presets](../../Skycoat_Palettes/Generic/Presets.lua) reuse painted growth and thaw stages, snowfall, rain, water film, runoff, storm, lightning, wind, dry and wet sand, airborne sand and fog. Ordinary class switches, material clocks and motion policies apply. Existing native and fitted surfaces keep their own profiles.

| Preset | Supported dimensions in host UI units | Contact and placement |
| --- | --- | --- |
| `rect_3slice_pixelborder` | Width 80–1,060 and height at least 12 | Clipped center strips and paired snow, rain and sand ends |
| `rect_3slice_rounded` | Same as pixel border | Rounded upper deposits with open outlets for slides and runoff |
| `grid_slot_square` | Side 21–108 | Top rim, immersive inner snow, square water and a short lower fringe |
| `circle_ring_standard` | Diameter 28–288 | Portrait banks, masked snowfall, circular slides, ice fringe and drainage |
| `rail_vertical` | Width 32–64, height 80–562 | Adjustable head, clipped deposits and side trails that fade below the foot |

Dimensions come from the anchor after insets. At scale 1, each reference UI unit corresponds to one pixel. Square and circular presets accept a difference of less than 0.01 units between the two axes. A valid host with unsupported dimensions stays idle until its next layout notification. Return `nil` from the getter when the adapter wants to yield ownership instead.

A layout invalidation during combat hides stale generic artwork until the next safe layout pass. This includes host resize notifications, UI scale changes, display changes and Edit Mode layouts. No geometry reads occur during lockdown. Unrelated visibility events cannot restore a suspended binding.

## Weather placement

[Presets.lua](../../Skycoat_Palettes/Generic/Presets.lua) assigns each layer a placement band before binding. Keep the class and motion key stable when changing its placement. The same class can serve different purposes, as airborne sand and loose grains demonstrate.

| Band | Examples | Placement |
| --- | --- | --- |
| `surface` | Snow banks, ice, sand deposits and water film | Keep the painted contact, three-slice ends or fitted contour. Animated film remains attached. |
| `atmosphere` | Wind, fog, precipitation, lightning and airborne sand | Use the full painted width and a soft overhang. Flakes inside a circular face retain its portrait mask. |
| `gravity` | Runoff, snow slides, falling icicles and sand books with `loop.support="sand"` | Follow the source socket. Keep the fall clear of the upper contact mask. Rail trails fade below the foot. |

New looping rows default to atmosphere. Check the band selector when adding a supported emitter or a moving film. The preset's `air.overhang` defaults to 0.10 per side. The [mask exporter](../../dev/export_generic_air.mjs) bakes the horizontal and lower fades into one small texture. Run `node dev/export_generic_air.mjs` to rebuild it.

Each active generic surface reuses one air mask on the outer frame. Both buffers sample the same mask through a transition. The air and contact masks load independently and detach when the binding ends. Only the safe layout pass sizes and positions them. Native FlipBooks and ProfileMotion continue to drive animation.

### Uniform scaling

The layout pass selects the closest eligible reference by width, preferring the smaller one on a tie. The maximum difference is 12.5% of the reference. For example, a 38-unit square uses the 36-unit template. The renderer scales offsets and sizes together once at bind time. Tiny deviations below 0.01 units keep the original artwork.

- Square references are 24, 28, 32, 36, 40, 45, 48, 56, 64, 72, 80 and 96.
- Circle references are 32, 36, 40, 48, 56, 64, 80, 96, 120, 128, 144, 160, 192, 224 and 256.

Squares reuse the minimap header fringe and drainage at their original relative offsets. Rings use the 207.6-unit painted diameter for the two curved snow paths, fringe, meltwater and weather. Both shapes use a short fringe to keep falling tips away from adjacent controls.

### Vertical bars

The reference is the 45 × 562 action bar. Its head extends two units left and four right. Unsupported sand falls down the sides and only the head holds a deposit. A mouse-transparent child clips solid side banks at the actual bar height. Moving trails use a 562-unit canvas, with eight extra units above the rim for slides. They extend only when the host and lower fade need more height. The mask fades the trails out by 110% of the host height.

## Rectangular layout

Both top ends are 30.6 units wide. The snow, water film and sand canvases are 8.4, 5 and 16.8 units high. Left passive layers reverse their U coordinates. Runoff and falling grains use separate native books. A mouse-transparent child between the caps clips the center deposits and water film. Its left and right insets are both 21 units. A feathered mask overlaps the caps at both ends.

For a 320-unit bar the center contact spans 278 units while the atmospheric window spans 384 units, from −32 to 352. A wider source sheet keeps its native pitch behind the mask. Shorter sheets expand to fill the window, preserving the relative lightning socket. The native FlipBook controls the moving texture's UVs.

| Maximum width | Example width | Contact center | Authored snowfall canvas | Source |
| ---: | ---: | ---: | ---: | --- |
| 192 | 120 | 78 | 152 × 12 | Minimap header |
| 308 | 240 | 198 | 269 × 26 | Tracker rail |
| 460 | 420 | 378 | 419 × 24 | Chat sill |
| 600 | 560 | 518 | 562 × 44 | Action bar |
| 1,060 | 900 | 858 | 1,020 × 38 | XP bar |

Rounded rectangles sample the first lane of `ActionSnowEnds.tga` on six upper layers. This softens the painted shoulders. The host frame, the gravity paths and the lower corners retain their geometry. Choose fitted artwork for a custom contour.

Both rectangles and vertical bars support a ten-stage icicle on the lower right. The 16 × 32 tip and its 16 × 64 release book share a top anchor. Slides require sufficient exposed snow. Use [capabilities](integration-api-v1.md) such as `icicles=false`, `allowSlides=false` and `rainDrips=false` when the host lacks clearance.

[GenericRig.lua](../../Skycoat/Engine/GenericRig.lua) selects the first fitting horizontal bucket. The provider constructs a requested family once, and each surface caches a private copy of each selected bucket. Width changes within a bucket reuse the same source files. The two widest buckets use existing wide canvases, so they need no repeated tiles.

When a mask is cold the affected layers remain idle. On rounded bars this includes slides, falling grains and runoff that depend on the missing contact. Their paths stay unmasked. Once the mask is ready the existing scheduler repaints those layers. An expired mask leaves the affected rows hidden until a rebind. A binding change cancels pending mask work and detaches the mask from both material buffers, including wet sand. Center and outer textures stay on their original frames when reused.

## Verification

- Run `python tests/run.py --suite contracts` for absent, early and late loading, combat, error isolation, teardown and scheduling.
- Run `python tests/run.py` for the full Lua suite. [Placement and lifecycle](../../tests/engine/generic_rig.lua) covers dimensions, isolation, clipping, mirroring, mask expiry, failed attachment and switching shapes. [The size matrix](../../tests/engine/generic_matrix.lua) sweeps both rectangle widths and every integer rail size, plus square and circle sizes in quarter-unit steps. [Weather coverage](../../tests/engine/generic_weather.lua) exercises six weather scenarios on 38 references through public registration and checks material support, class switches, pause, recovery and release. [Combat resizing](../../tests/integrations/generic_lockdown.lua) verifies suspension and rebinding. [Frame deadlines](../../tests/engine/frame_deadline.lua) compares a single active snowfall FlipBook with the native player at 30 and 144 Hz. It checks work counts and preserves the 1.5 ms and 0.8 ms scheduler limits.
- Run `python tests/generic_flipbooks.py` to check the six rounded shoulders, contact and atmospheric fades, 512 snowfall samples and lightning visibility at 16 widths. Run `python dev/pipeline/audit_weather_assets.py` to verify paths against the shipped TOCs.
- In WoW Forever, check scale 0.75 and 1.00, seams during growth and thaw, clipping during resize, click-through and protected actions. Use an in-game profiler for CPU measurements. Offline checks cover anchors, assets and scheduler behavior, leaving visual and live performance approval to the client.
