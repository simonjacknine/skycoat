# FlareUI weather and reference capture

[Issue #28](https://github.com/simonjacknine/skycoat/issues/28) · [Try the integration](#try-the-integration) · [Weather matrix](../../architecture/flareui-weather-matrix.md) · [Layout assessment](../../architecture/flareui-assessment.md) · [Capture privacy](../palette-production.md#2-verify-the-reference)

The bundled FlareUI integration fits Skycoat weather to FlareUI's quest tracker, player, target, focus, minimap and controls, eight action bars, end caps, the toolbar and bags, the Data Bar micro menu, XP and chat. Use the same layout for clean captures and weather comparisons.

## Try the integration

1. Close WoW. Use the complete Skycoat ZIP from version 1.0.6 onward with FlareUI 7.4.11 or later on WoW Forever 16001. Move previous Skycoat folders outside `Interface/AddOns` and extract the ZIP there. Keep your saved settings. The five sibling folders are `Skycoat`, `Skycoat_Palettes`, `Skycoat_Preview`, `Skycoat_BetterBlizzFrames` and [Skycoat_FlareUI](../../../Skycoat_FlareUI/). BetterBlizzFrames itself is optional. Its Skycoat package supplies portrait and rank textures.
2. Start WoW, enable **Skycoat [FlareUI]** and choose the desired surfaces in Skycoat and FlareUI. FlareUI's Quest Tracker defaults to off. To check the native HUD first, disable FlareUI and run `/skycoat test night snow heavy`. Re-enable FlareUI for the following checks.
3. Weather starts automatically when FlareUI and the Skycoat palettes are ready, including after `/reload`. If they load in combat, activation waits until combat ends. Close Settings and Edit Mode for the checks. FlareUI 7.4.12 selects the square or round map at startup. Use `/reload` after changing its shape.
4. Run `/skycoat test night snow heavy`. Use `/scflare status` for the latest integration or tracker decision and `/skycoat doctor tracker` for ownership. Substitute another surface ID such as `target`, `minimapHeader` or `chat` to inspect its classes.
5. With action bar 2 visible, check `/skycoat doctor actionbar2` and `/skycoat doctor minimap`. Test with and without bar art, with empty slots and with the rotating compass. In **Immersive**, check for frost on the inside edges of the square map and snowfall over the map. The add-on drawer stays clear on both map shapes. Repeat the [action bar placement checks](../../architecture/flareui-weather-matrix.md#action-bar-placement-checks).
6. Track a quest in FlareUI, Blizzard and Modern styles in turn. Collapse individual quests, minimize to the title, minimize to the standalone plus and reopen. Both header rails should retain weather on the minimized title. In button mode only the plus should carry weather. Check readability, clicks, Next! buttons and controller focus. An overlapping companion column or active controller hints can suppress the effect.
7. Follow the [weather matrix](../../architecture/flareui-weather-matrix.md) for the other surfaces and weather changes. Restore `/skycoat temperature auto` and `/skycoat live`. Use `/scflare stop` before taking clean references. This pauses the FlareUI integration until the next login or `/reload`.

## Build a standalone test package

From the repository root with the development dependencies installed, run `python dev/package_flareui.py Skycoat-FlareUI-Full.zip` with a new output name. The [builder](../../../dev/package_flareui.py) uses the tracked files in the five add-on folders, compares a clean extraction against the working tree and runs native and integrated playback checks. This includes the shared textures required even when FlareUI is disabled. For release verification, use the [packaged candidate from the main build](../../Release.md#preparing-a-release).

## Repeat the offline measurements

Use a separate, unmodified copy of [FlareUI 7.4.11](https://github.com/malkkav/FlareUI/tree/a78b7b462aedfa2a05c96002c484225d6889a5f4) or [FlareUI 7.4.12](https://github.com/malkkav/FlareUI/releases/tag/7.4.12). Run from the Skycoat root with the development dependencies installed. The [runner](../../../dev/simulate_flareui.py) verifies the TOC and all eleven Lua files before evaluating selected functions. It needs no game installation, network access or SavedVariables. Choose a new output filename on each run.

```sh
mkdir -p .private
python dev/simulate_flareui.py --source /path/to/FlareUI --out .private/flareui-simulated.json
```

The report contains 20,390 samples for 7.4.11 or 20,726 for 7.4.12 at UI scales 1.00 and 0.75. Each record identifies its case and includes the decoded `/scflare` output under `probe`. The adjacent `parameters` include the settings and extra geometry such as ring diameter, header controls or chat separator. Use the tuple of version, sample, case and UI scale as the key. Source ranges are one-based and inclusive. Build `"0"`, `liveVerified: false` and `approvedForArt: false` identify simulation data. Keep it outside Studio reference folders.

| Surface | Reports across both scales | Coverage |
| --- | ---: | --- |
| Tracker | 7,412 | Expanded and collapsed quests at every integer width 180–500 in three styles. Independent list caps 150–1,000, spacing 2–20, all sixteen button combinations, bottom anchor and controller hints |
| Player, target, focus | 4,380 | FlareUI, Forever and Addon styles, independent width, height, power and portrait scale, plate minimums, level discs and target/focus ranks |
| Action bars | 1,584 | Eight holders, both orientations, 1–4 rows, 1–12 icons, sample fill corners, art and scaling |
| XP | 6,154 | Three styles, every width at height 14 and every height at width 560, secondary section hidden in split and double examples |
| Minimap 7.4.11 | 848 | 696 square cases including five built-in looks and a sample Shared Media border, plus 152 projections of the round layout |
| Minimap 7.4.12 | 1,184 | 1,032 square cases including all 16 visibility combinations for zone, clock, tracking and calendar with and without the drawer, plus 152 round cases. The simulated clock uses the minimum width of 40 units |
| Chat | 12 | Independent width, height and scale of a synthetic primary chat box |

Each sweep changes selected settings. It does not enumerate every combination. The [test host](../../../dev/flareui/run.lua) supplies unsnapped geometry and font metrics. The tracker uses five short synthetic quests with three objectives each, or sixteen quests for height caps.

Playback checks are separate from the sample counts. The [tracker replay](../../../dev/flareui/tracker.lua) exercises the minimized title, standalone plus, reopening and blocked clearance. Fresh clients exercise [units and ranks](../../../dev/flareui/verify_units.lua), [bars, caps and XP](../../../dev/flareui/verify_bars.lua) and [maps, controls and chat](../../../dev/flareui/verify_map_chat.lua). These checks inspect binding and playback on selected layouts. Actual pixels, occlusion, input and performance still need review in WoW.

### Reading the variants

- **Player** has 1,368 reports. FlareUI does not attach an NPC rank to the player. **Target** and **focus** have 1,506 reports each. Compare the same style, side and scale across normal, Elite, Rare, Rare Elite and world boss. The 232 decorated reports include 56 Elite, 112 Rare and 64 Boss. `classification` describes the unit. `rankKind` identifies the observed artwork. A boss can supersede a rare classification. A hidden rank can leave only the classification.
- [Rank simulation](../../../dev/flareui/ranks.lua) uses FlareUI's ring placement and tiled dragon code. The simulated Forever boss helper selects the gold, winged gold or winged silver atlas. For atlas sizes see [AtlasInfo.lua](https://github.com/Ketho/BlizzardInterfaceResources/blob/e230342a476eb4ef484ba7b34adc0da6ecc6acc1/Resources/AtlasInfo.lua). The coordinates include transparent margins. Quest icons, level discs and mirrored artwork need a visual check. Combo points and secondary mana are outside the model.
- **Square maps** vary map scale and terrain size independently. Check the header, tracking, calendar, drawer, border and information bar. The Shared Media case models a registered border with fallback geometry. **Round maps** use FlareUI's 256 × 283 preview and a projection of Forever's map container at 50–200% with fixed or rotating compass and upper or lower header. Live child resizing, map rotation and visible pixels require the client.

## Take the first pair

1. Follow the [installation steps](#try-the-integration), enable FlareUI's Quest Tracker and run `/scflare stop` outside combat. Use the same quests for both captures.
2. Start with FlareUI style, width 260, maximum list height 340, gap 9 and UI scale 1.00. Record the chosen style, side, anchor direction, height limit, control switches, Next! state and input mode in a private note. Close Settings and Edit Mode and leave combat.
3. Expand the quests. Take a clean screenshot. Type `/scflare expanded`, copy the selected JSON with Ctrl+C and dismiss with Esc. Save it as `expanded.json` in a private folder. The command labels the state you chose. It reads no quest data.
4. Collapse those quests, keeping their titles visible. Leave all settings and the tracker's anchor unchanged. Take another clean screenshot and run `/scflare collapsed`. Save `collapsed.json`. Both reports apply to a live open list. The operation has no saved history or automatic upload.
5. From the repository root with the [development dependencies](../../../README.md#development) installed, compare the reports locally.

```sh
python dev/compare_flareui.py .private/expanded.json .private/collapsed.json
```

The check compares FlareUI version, build, input mode, scale, holder width, title, controls, strips and visible controller hints. It allows changing height and upward growth, including the case where both lists stay at their height limit. A mismatch needs review before reusing a contact. A match establishes comparable geometry only. Transparent strip ends, glyph overhang, cursor focus and the full weather animation still need visual inspection.

The current [Forever UI Studio source](https://github.com/simonjacknine/ForeverUIStudio/tree/80a3fd1849fdd3a3fa4696e42a8b032fc4ce2ae6) does not declare the earlier FlareUI shortcut. If a separate Studio build supports `/foreverui flare tracker live`, remeasure the live frame at 100% preview scale. Save a measurement screenshot and `studio-export.json` per state. Verify `flare.tracker.native`, `FlareUI_ObjectiveTracker` and live sample mode before using the export. Keep preview samples separate. Probe JSON and Studio exports are different formats.

## Capture matrix

| Pair or control | Change one variable at a time | Evidence |
| --- | --- | --- |
| First pair | Same quests expanded and collapsed | Both clean screenshots, measurement screenshots, probe reports and Studio exports pending |
| Width | 180, 260, 500, then one intermediate width | Check strip ends, title, minimize, filter, sort and auto buttons |
| Height and position | Max list 150, 340, 1000. Top, bottom, automatic. Left and right screen edges | Check upward and downward growth, capped lists, scroll and clipping |
| Style and scale | FlareUI, Blizzard, Modern. UI scale 1.00 and 0.75 | Separate same-size variants when the contact or controls change |
| Neighbours | Next! off/on with and without a quest item, companion column, controller hints above and below | Check both flanks, focus and click-through during motion |
| Minimize modes | Visible header, standalone plus, then reopen in each style | Record each separately from the open-list pair. Check both title rails or the button alone |
| Negative controls | Hidden, Edit Mode, preview, disabled and gamepad delegation | Check suppression or confirmed native ownership. No floating effects |

Keep raw files private and use separate folders for each pair. The planned first reviewed references are `QuestTracker/Expanded/` and `QuestTracker/Collapsed/`. Remove the optional folder after measurement.

## Additional measurements

Use `/scflare` for help. One command samples one visible surface. Each rectangle is `[left, top, width, height, effectiveScale]` relative to the root's top left in **root UI units**, with positive Y down. The final value is the region's own effective scale. Positions are local. Reports omit screen position, frame text, character information, quest IDs and chat messages.

| Command suffix | Captured geometry |
| --- | --- |
| `expanded`, `collapsed` | Holder, list, header, title, buttons, visible strip parts, footer segment and controller hints |
| `player`, `target`, `focus` | Visible bars, portrait and shape, ring, name box, level disc, classification, rank art and icons when available |
| `bar1` … `bar8` | FlareUI holder and separately scaled grid |
| `xp` | XP frame and visible bar sections |
| `minimap` | Outer frame, map, visible header, tracking, calendar, bronze border, compass, drawer and sundial where available. Square layouts with independent top controls also capture visible zone and clock bounds |
| `chat` | The first chat window's visible FlareUI skin |

If capture fails, confirm that FlareUI is at least 7.4.11 and the frame is visible. Check `/scflare status` for missing methods. If a host update changed a frame, use `/skycoat inspect` over a visible child for preliminary dimensions and review the new source.
