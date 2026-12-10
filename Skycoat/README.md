# Skycoat

Skycoat adds prepared weather effects to the WoW Forever UI. Install the `Skycoat` folder under `Interface/AddOns`. Open **Settings → AddOns → Skycoat** or type `/skycoat options`.

The **Frames** page controls the player, target, minimap, quest tracker, chat, experience bar, action bars and Next! surfaces. Each surface needs artwork registered for its actual layout. Skycoat supports versioned layouts for FlareUI, DaylightUI and Next!. HUD artwork is being produced in issue #5. The optional benchmark includes a separate visible snow sample. [Layout catalog](../docs/effect-architecture.md) · [Artwork matrix](../docs/Skycoat-Wetterpaletten-Matrix.md)

**Weather effects** lets you toggle individual classes and adjust playback cadence. **Balanced** is the default. **Subtle** and **Immersive** select which authored layers the profile includes. A fixed seed keeps coordinated variants repeatable.

## Commands

| Command | Behavior |
|---|---|
| `/skycoat help` | Show the command reference. |
| `/skycoat options` | Open settings. |
| `/skycoat effect <subtle\|balanced\|immersive>` | Set the effect profile. |
| `/skycoat on` or `/skycoat off` | Toggle all Skycoat effects. |
| `/skycoat module <frame> <on\|off>` | Toggle `minimap`, `tracker`, `player`, `target`, `actionbar`, `xp`, `chat`, `next`, or `nextbar`. The action bar switch covers bars 1–8 and their end caps. Chat covers the selected tab and visible undocked windows. |
| `/skycoat icon <on\|off>` | Toggle the minimap button. |
| `/skycoat motion <reduced\|normal>` | Set the animation level. Reduced motion also suppresses lightning reflections. |
| `/skycoat speed <0-300>` | Set **Effect speed (%)** for live weather and previews. 0 holds playback and pauses falling ice. 100 is normal and 300 runs motion at triple speed. Deposits keep evolving at the selected simulation rate. |
| `/skycoat fractures <on\|off>` | Toggle prepared material fractures. When off, deposits use their ordinary growth and thaw phases. |
| `/skycoat simulation <0-200>` | Set **Simulation speed (%)** for live weather and previews. 100 is the default rate. At 50 the model takes half as many steps. At 0 buildup and thaw pause while playback can continue. |
| `/skycoat lightning <on\|off>` | Toggle lightning reflections. |
| `/skycoat test dusk rain heavy` | Start a manual test. Optional intensity defaults to `light`. |
| `/skycoat time <time>` | Set `morning`, `day`, `dusk`, `night`, or a time such as `06:45`. |
| `/skycoat weather <weather>` | Set `clear`, `rain`, `snow`, `sandstorm`, `other`, `unknown`, `storm`, `fog`, `frost`, `dew`, or `wind`. |
| `/skycoat intensity <light\|moderate\|heavy>` | Set manual weather intensity. Clear and unknown weather have no intensity. |
| `/skycoat temperature <cold\|mild\|auto>` | Set simulated air temperature. |
| `/skycoat humidity <0–100\|auto>` | Set the humidity readout for a manual climate probe. |
| `/skycoat climate [zone name]` | Show the live climate or try a zone such as `Ironforge`. English and German place names are accepted. |
| `/skycoat status` | Show the mode, climate, frames, and live readings. The numbers after **Action Bars** identify the bars currently carrying weather. |
| `/skycoat measure [light\|moderate\|heavy]` | Show calibration values or record a weather reference in Live mode. |
| `/skycoat seed <number\|fixed\|random>` | Set demo repeatability. A seed change restarts the running demo. |
| `/skybench` | Open the optional Skycoat Benchmark companion. Its controls and results share one window. All benchmark commands below require the companion. |
| `/skycoat benchmark [seconds]` | Measure Skycoat callback time and client frame intervals. Defaults to 30 seconds. Accepts whole numbers from 5 to 120. |
| `/skycoat benchmark detail [seconds]` | Add inclusive timings and counters for effects, layout, and rendering. |
| `/skycoat benchmark stop` or `/skycoat benchmark report` | End the current run or show the last result from this session. |
| `/skycoat live` | Return to your current zone, time, and weather. |

## Weather changes and testing

Live weather combines the readable client signal, zone climate and the indoor flag. Forever interface 16001 exposes clear, rain, snow, sandstorm and miscellaneous weather types. The dedicated thunderstorm, fog and wind scenarios are available in previews. Snow and ice persist through a zone change and thaw as the surface warms. Rain dries and settled sand gradually clears indoors. The manual preview has its own state. For a repeatable transition use a matching art package, select `/skycoat seed 1729`, then `/skycoat test night snow heavy`. Let snow accumulate, select `/skycoat weather clear` and `/skycoat temperature mild`. The previous cursor-brush interaction depends on contour hit testing. Prepared brush artwork and interaction profiles are tracked as B01 in the artwork matrix. Use `/skycoat live` to return to the character's weather.

Install `Skycoat_Benchmark` alongside the core and run `/skybench` to measure a prepared snow strip or the current scene. The performance report covers two UI scales and explains which measurements require the game client. [Measurements and in-game procedure](../docs/performance-0.19.0.md)
