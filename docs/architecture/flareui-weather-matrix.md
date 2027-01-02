# FlareUI weather matrix

[Issue #28](https://github.com/simonjacknine/skycoat/issues/28) · [Layout assessment](flareui-assessment.md) · [Measurement guide](../art/FlareUI/README.md) · [Native palettes](../../Skycoat_Palettes/Blizzard/)

Skycoat 1.0.6 includes the [on-demand integration](../../Skycoat_FlareUI/) for FlareUI 7.4.11 or later on WoW Forever 16001. [Install all five folders](../art/FlareUI/README.md#try-the-integration). Weather starts automatically when FlareUI and the palettes are ready outside combat. Use the [in-game checklist](#in-game-checklist) to review placement, readability and motion in the packaged build.

## Effect coverage

**Yes** means that the surface has that family. **I** marks an Immersive-only family. **Static** means that the skin keeps deposits while typing. A dash follows the native exclusions. The placement table below splits families into individual effects. Weather, motion pauses, material, clearance and player settings determine which layers appear at any given time.

| FlareUI contact | Snow | Slides | Frost | Glaze | Fringe | Icicle | Chips | Meltwater | Rain | Storm | Lightning | Sand | Sandstorm | Wind | Fog |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Tracker, title or plus | Yes | — | Yes | — | Yes | — | — | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Yes |
| Visible tracker foot, FlareUI or Modern | — | — | Yes | — | Yes | Yes | — | — | — | — | — | — | — | — | — |
| Player, plain target or focus | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Yes |
| Rare, Rare Elite, Elite or boss | Yes | — | Yes | — | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Yes |
| Round or square map | Yes | Yes | Yes | Yes | Yes | Yes | — | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Yes |
| Map title | Yes | — | Yes | — | Yes | — | — | Yes | Yes | Yes | Yes | Yes | Yes | — | Yes |
| Tracking and calendar | Yes | — | Yes | — | Yes | — | — | — | Yes | Yes | — | — | — | — | — |
| Add-on drawer, both map shapes | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — |
| Action bars 1–8 | Yes | Yes | Yes | — | — | — | — | I | Yes | Yes | Yes | Yes | Yes | Yes | Yes |
| Gryphons or wyverns | Yes | Yes | Yes | — | — | — | — | — | Yes | Yes | Yes | Yes | Yes | — | Yes |
| Exposed toolbar and bag strips | Yes | — | Yes | — | — | — | — | I | Yes | Yes | Yes | Yes | Yes | Yes | Yes |
| Data Bar micro menu | I | — | — | — | — | — | — | I | I | I | — | — | — | — | I |
| XP with free lower edge | Yes | — | Yes | — | Yes | Yes | — | I | Yes | Yes | Yes | Yes | Yes | Yes | Yes |
| XP above buttons | Yes | — | Yes | — | I | — | — | I | Yes | Yes | Yes | Yes | Yes | Yes | Yes |
| Chat windows 1–10 | Yes | Yes | Yes | — | Yes | — | — | Yes | Yes | Yes | Yes | Yes | Yes | Yes | Yes |
| Chat while typing | Static | — | Static | — | Static | — | — | — | Film | — | — | Static | — | — | — |

## Native weather classes

The **standard** set below applies to each main surface unless its row gives an exception. Extra classes in the matrix belong only to the listed contacts. The adapter reuses the native weather conditions and minimum tiers. Fitted contacts can use a different sheet from the same material family.

| Family | Standard classes | What to look for |
| --- | --- | --- |
| Snow and frost | `snow`, `snowfall`, `snowdrift`, `ice`, `icewind` | Snow accumulates on exposed ledges. Cold preserves deposits after snowfall stops. |
| Rain and storms | `rain`, `rainfilm`, `runoff`, `storm`, `lightning` | Rain wets the rim. Runoff leaves free edges. Lightning respects its own switch. |
| Sand | `sand`, `sandstorm` | Dry or wet deposits rest on top. Airborne gusts remain distinct from grains falling off an edge. |
| Air | `wind`, `fog` | Player and target use the native foreground gust across the full span, including the portrait, labels and bars. Fog follows the exposed trim. |

Subtle, Balanced and Immersive use the selected surface settings. Keep the native `minEffect` gates. Only Immersive adds the profile's interior layers. Reduced motion, disabled classes and natural pauses can leave a moving layer idle. Compare equivalent settings and wait through a complete motion cycle.

## Placement by surface

| FlareUI surface | Native reference and classes | Expected placement |
| --- | --- | --- |
| Quest tracker, open list or collapsed quests | Objective header, standard plus `icefringe` and `meltwater` | Snow, rain, sand and gusts above the title. Ice, water film, runoff and fog on both rails. Fringe and thaw below. An open FlareUI footer or visible Modern border also receives frost, fringe and a hanging tip. Blizzard and borderless Modern keep the title only. Keep quest rows clear. |
| Quest tracker, minimized header | Same objective header and tiers | Keep both rails on the visible title as the list disappears. Follow the header when it moves up or down. |
| Quest tracker, plus button only | Compact fit of the objective header | Fit weather to the visible button and keep the plus legible. Remove all weather from the hidden holder. |
| Player and normal target | Unit frame, standard plus `glaze`, `icefringe`, `icicle`, `icechips`, `meltwater` and `snowslide` | Spread native snowfall over the exposed span including the portrait. Fit moving water to the free edges, round rim or square portrait divider. Drops leave the lower contacts from Balanced onward. In Immersive, fit the native player or target snow and S03 highlights to the visible bars and separate Forever nameplate. Retain the native opacity and depth of each strip. Keep the frost, flakes and thaw inside the bars. Protect level, name and values. Omit hidden portrait contacts. |
| Normal focus | Target analogue. No separate native focus palette | Fit the visible focus geometry, including the mirrored side. Keep its ownership and visibility separate from the target. |
| Decorated target and focus | Decorated target, standard plus `icefringe`, `icicle`, `icechips` and `meltwater` | Follow visible Elite, Rare, Rare Elite or boss art. Use the ring or segmented trim as painted. A cast or aura at the foot stops lower runoff and falling grains. Keep the upper sandstorm. Omit ordinary portrait slides and glaze. |
| Round minimap | Map rim, standard plus `glaze`, `icefringe`, `icicle`, `meltwater` and `snowslide` | Follow the arc, slide down the sides and thaw below. Keep the rim fixed when terrain rotates. Switching compass mode transfers weather to the stationary ring. |
| Square minimap | Same map weather fitted to straight edges | Follow the bronze overhangs or the lit line of the thick and thin borders. Borderless mode follows the terrain. Retain frost, film and runoff on both sides. Short clumps and grains fall from the corners. Immersive adds snow and frost to all four inner edges and native moving flakes over the terrain. The player marker stays clear. |
| Minimap title | Header, standard except `wind`, plus `icefringe` and `meltwater` | Follow the visible upper or lower title. Check separate zone and clock visibility. |
| Tracking and calendar | Compact controls only. Snow and frost family plus `icefringe`, `rain`, `rainfilm`, `runoff` and `storm` | Fit the visible controls independently. Leave the drawer, sundial and parked add-on compartment clear on both map shapes. |
| Horizontal action bars 1–8 | Horizontal bar, standard plus `snowslide` | Fit continuous runs to the exposed tops, including stepped rows and sparse slots. Use full-depth weather above exposed frame art. A nearby row shelters only its projected columns. Occupied runs use native cropped crowns, tapered masks and narrow rain heads. Airborne gusts can cross gaps on a sparse row. Slides and grain spills follow the flanks. Keep button faces and key labels readable. |
| Vertical action bars 1–8 | Vertical bar, standard plus `snowslide` | Cover the head and both side rails. Snow slides down the rails. Only the head holds sand. |
| Immersive action buttons | Extra snow, snowfall, meltwater, rain, film, storm and runoff | Include every configured button when either Always Show Buttons or Bar Frame Art is on. With both off, follow occupied buttons only. Use continuous sheets on standard rows and columns and individual patches on custom grids. |
| Left and right end caps | Standard except `wind`, plus `snowslide` | Select the actual Alliance gryphon or Horde wyvern UVs on each side, including faction overrides. Hide weather with the cap. |
| Toolbar and bag bar | Exposed horizontal top plus native Immersive utility interiors | Follow the actual visible bookends. Remove the top under bar 3 or docked XP and restore it when the neighbour moves. Ignore folded strips. |
| Data Bar micro menu | Immersive only, snow, snowfall, meltwater, rain, film, storm, runoff and fog | Follow all ten visible menu cells in the left, centre or right section. Leave the secure click layer untouched. |
| XP, single, split or stacked | Experience bar, standard. Immersive adds `icefringe` and `meltwater` | Both halves draw one paired snow variant. Stacked bars expose only the top ledge. Refit when reputation disappears. Add fringe and icicles only with room below. Preserve native XP masking when bars sit on top. |
| Chat 1–10, top | Chat sill, standard except `icewind`, plus `icefringe` and `meltwater` | Follow the active docked tab or a separate chat window. Fit its separator or FlareUI band. Leave tabs, filters and scroll controls clear. |
| Chat 1–10, right | Chat trim, snow, frost, fringe, thaw, film, runoff, ice wind, fog and short releases | Anchor to the separator end. Keep precipitation on top. Limit slides and grains to their native travel distance. Keep the text and edit box clear. |

While typing, chat keeps only static snow, ice and fringe on both contacts, with film and deposited sand on top. Resume motion when typing ends.

## Ownership and limits

- Give each contact one owner. Retain native weather where FlareUI delegates to Blizzard. Suppress a hidden, unknown or unsafe replacement until its layout is valid. Defer protected changes during combat.
- Keep overlays passive. Reserve space for controller hints, companion columns, Next! buttons, auras and tooltips. A hidden contact must leave no floating weather.
- Focus uses the global tier as an independent integration surface. The original `Skycoat_BetterBlizzFrames/Media` folder supplies some portrait and ornament textures. The BetterBlizzFrames host is optional.
- When FlareUI owns the action bars, its adapter fits the visible Blizzard toolbar and bag bookends. A Data Bar bag count is text, with no row of bag buttons. Nameplates, party frames and other widgets without a native Skycoat weather profile remain outside this matrix. Gamepad controls and settings previews do not acquire a second overlay.

## Action bar placement checks

| Layout | Expected weather |
| --- | --- |
| Floating XP, no upper row | Full exposed tops on bar 1, toolbar and bags. XP has hanging ice when there is room below. |
| Bar 2 over bar 1, bar 3 off | Bar 2 catches weather. Toolbar and bags stay exposed. Covered button interiors retain native Immersive weather, including runoff. |
| Bar 3 over the toolbar and bags | Only bar 3 receives the top weather there. Toggling it leaves bar 1 independent. |
| XP close to a lower row | Suppress hanging tips. Shelter only overlapping lower columns. A row directly above XP also masks its covered portions. |
| Bar Frame Art on, either Always Show Buttons setting | The exposed frame catches weather across its full width and shelters the toolbar, bags, other bars and XP below it. Immersive effects cover all configured buttons, including empty ones. |
| Bar Frame Art off, Always Show Buttons on | The full grid catches weather without the metal border. Immersive effects cover all configured buttons, including empty ones. |
| Both off | Occupied sockets catch deposits. Gaps reveal the ledge beneath. Empty rows leave no weather. |

Check the per-bar profile first. A Subtle or Balanced override on bar 1 suppresses Immersive button interiors in both Blizzard and FlareUI layouts. On tiled grids a moving snow patch follows the first eligible button in each group of four.

Placement uses scaled physical overlap. Allow up to 10 units of overlap for negative padding, 16.5 units of clearance above a grid and 32 XP units for hanging tips. XP masks sample 12 positions per half. Check off-centre placements near the thresholds in game.

## Offline evidence

The [simulation](../../dev/simulate_flareui.py) checks 20,390 layout samples on 7.4.11 and 20,726 on 7.4.12 across UI scales 1.00 and 0.75. Each version includes 3,706 matched pairs for expanded and collapsed quest rows. These totals count geometry samples. Playback runs separately on representative layouts.

- [Unit edge alignment](../../tests/integrations/flare_unit_contacts.lua) checks measured FlareUI, Forever and Modern player and target layouts at scales 0.64 and 1.00. It covers the separate Forever nameplate, hidden power, round and square portraits, free edges and detached drops. It also checks playback at all three effect tiers with light, moderate and heavy snow.
- [Target lifecycle](../../tests/integrations/flare_units.lua) covers delayed visibility after the unit event, combat, resizing and rank changes. [Stacked bars](../../tests/integrations/flare_bars.lua) covers occupancy, motion, scaling, utility strips and moving XP.
- [Tracker replay](../../dev/flareui/tracker.lua) checks the minimized title, standalone plus and reopening for FlareUI, Blizzard and Modern at widths 180, 260 and 500. [Live API fixture](../../tests/integrations/flare_live.lua) checks weather in both minimized states.
- [Units](../../dev/flareui/verify_units.lua), [map and chat](../../dev/flareui/verify_map_chat.lua) and [bars and XP](../../dev/flareui/verify_bars.lua) check fitted layers, anchors and selected visible weather against the pinned source. The [combined fixture](../../tests/integrations/flare_surfaces.lua) also tests an undocked window, minimum tiers, sparse slots, fades and a cast during combat without a tracker API.
- The [HUD](../../tests/engine/visibility_native.lua) and [bar](../../tests/engine/visibility_bars.lua) checks use [visible texture and playback probes](../../tests/helpers/weather_visibility.lua). Check airborne sand separately from deposits and spills. Review secondary layers, spacing and clipping in the client.

## In-game checklist

- [ ] Check the Skycoat icon on Preview and FlareUI in the AddOn List. Enter the world with the Data Bar enabled and replacement action bars disabled, then repeat after a reload.
- [ ] Hide and restore the Forever resource strip. Compare the health and resource edges before and after the change. Change target rank in combat and check again after combat.
- [ ] Test an expanded borderless menu and bags, a folded menu, a fading Data Bar and a sparse bar near XP. Only buttons above the track should shelter it. Toggle adjacent bars and XP together in combat and check the final visibility.
- [ ] Switch chat tabs and focus an always-visible input box without sending a message. Check the return to motion after focus leaves. Rotate the round map and verify weather stays on the rim.
- [ ] Enable the relevant modules. Check automatic activation with `/scflare status` and `/skycoat doctor tracker` after login, late loading and `/reload`.
- [ ] Compare the native and replacement surfaces at the same seed, intensity and speed. Try `/skycoat test night snow heavy` with `/skycoat temperature cold`, then thaw. Repeat with day rain, storm, sandstorm, wind and fog. Check all three tiers and reduced motion.
- [ ] In FlareUI, Blizzard and Modern tracker styles, switch from open to collapsed quests, minimized title, plus button and back. Test widths 180, 260 and 500, both anchor directions, settings previews and controller hints.
- [ ] In FlareUI, Forever and Modern (internal key `addon`) unit styles, change portrait shape, rank, scale, bar width and height independently. Clear and reacquire a target repeatedly, including during combat. Clear focus and check crowded lower edges.
- [ ] Check fixed and rotating round maps, square borders and terrain sizes. On versions with independent top controls, toggle zone, clock, tracking and calendar independently, with and without the drawer. The drawer itself stays clear.
- [ ] Try both bar orientations, different row counts, fill directions, page swaps, faction caps, the micro menu, XP section changes, docked and detached chat, typing, hide/show, combat and both UI scales.
- [ ] Confirm click-through, teardown and ownership after `/scflare stop`. Restore `/skycoat temperature auto` and `/skycoat live`.
