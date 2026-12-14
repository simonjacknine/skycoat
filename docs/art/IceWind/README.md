# Cold-air gusts and minimap contacts

Refs #5 · V01 · local test build · client acceptance pending

## Reference and scope

The [Studio measurement](../Minimap-Standardring/studio-export.json) and
[reference capture](../Minimap-Standardring/reference.json) cover the fixed
253 × 253 compass in Forever 71346. The [concept](../concepts/skycoat_minimap_concept.jpg)
shows exposed metal at six o'clock and ice gathered at the two shoulders.
The lower contact follows the measured radius of 103.8 UI units. Leave the
map, north marker and middle coordinate area clear. The existing I04 release
shares its attached and moving socket at (92, 221.9). Its flight stays vertical.

| Profile or artwork | Local references | V01 layers |
| --- | --- | --- |
| UI-HUD-Minimap-Frame | MinimapCompassTexture | I01 frost, I03 fringe, S03 lower banks, I04 socket, W01 Ring |
| ui-hud-minimap-header-button | ZoneTextButton.StateTexture 152 × 23 | I01, I03, existing S02, W01 Header |
| ui-hud-minimap-tracking-button | Tracking.Button.StateTexture 23 × 23 | I01, I03, S02, W01 Button |
| ui-hud-minimap-calendar-button | GameTimeFrame.StateTexture 23 × 23 | I01, I03, S02, W01 Button |
| ui-hud-minimap-addon-indicator | AddonCompartmentFrame.StateTexture 23 × 22 | I01, I03, S02, W01 Button |
| Player and target with portraits | Player 198 × 71, target C60 194 × 68 | W01 Player, Target |
| Action bars, end caps, XP | Existing horizontal, vertical, stepped and split profiles | W01 Main, Grid, Head, Flank, Left, Right, XP |
| Horde end caps | [Separate C60 wing and crest paths](../ActionBar-Horde-Wyvern/README.md) | W01 WyvernLeft and WyvernRight |
| Chat, tracker | Stock chat rail outside typing, primary Blizzard header and C60 | W01 Chat, Tracker |
| Next! window and button bar | Validated bottom metal, single compass, horizontal and vertical spans | W01 NextWindow, Compass, NextH, NextV |

The [control planes](../Minimap-Standardring/Controls/master.json) are local to
each named button. Each layer has three growth stages, full and three thaw stages.
The snow class needs actual deposited snow. The small fringes do not fracture.
Do not enumerate map buttons or use movable add-on icons as obstacles.

## Motion and export

The [track master](master.json) gives coordinates, spread, cell size and seconds.
Each W01 track has a transparent first and last cell and a native 32-frame
FlipBook. W01 here denotes the cold-air palette in `Media/IceWind`. The existing
player powder animation keeps its original filename and snowdrift class.
The first gust starts after 3–6 simulation seconds in a cold episode.
Subsequent starts are 10–21 simulation seconds apart. A seed selects intervals
once per event. Effect speed controls native playback. Reduce motion suppresses
gusts. Warmth, indoor weather or hiding the host clears the animation. No
particle positions are computed in Lua.

Run the exporters from the repository root with Node and ImageMagick.

```sh
node dev/export_minimap_winter.mjs
node dev/export_minimap_controls.mjs
node dev/export_ice_wind.mjs
node --test tests/minimap_winter.mjs tests/ice_wind.mjs
python tests/run.py
```

The normal export reads editable RGBA PNGs. The optional `--fit` flag overwrites
the painted planes. The three output directories under `Skycoat_Palettes/Media`
are `Minimap/StandardRing`, `Minimap/Controls` and `IceWind`. For the motion proof,
`capture(24,6257,false,true,"icewind")` in `dev/profile_preview.mjs` emits the
player and map poses during clear cold and accelerated snow accumulation.

## In-game checks still open

At 100% and 75% UI scale, check the header buttons, coordinates, clock, north
marker, click targets and frost during combat. Confirm a gust crosses the
visible edges in clear Coldridge Valley and during snowfall. Check the two
Next! orientations on 1.9.7 preview and confirm the thin strips remain readable
against both ground and sky. This build is for local review.
