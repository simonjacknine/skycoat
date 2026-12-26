# Skycoat

Skycoat adds prepared weather effects to the WoW Forever UI. Install both `Skycoat` and `Skycoat_Palettes` side by side under `Interface/AddOns`. Open **Settings → AddOns → Skycoat** or type `/skycoat options`.

Every login and `/reload` starts with bare frames. Weather builds up from zero when you enter the world. Skycoat keeps your settings, including effect and simulation speeds. Moving between zones or entering an instance preserves the current deposits so they can react to the new climate.

## Settings

On a new account the two-step guide compares Subtle, Balanced and Immersive, then shows the selected profile at 25%, 100% and 150% simulation speed. Apply saves both choices. Skip keeps your current settings. Use **Repeat setup** or `/skycoat setup` to try it again, including on an existing account. A custom simulation speed can be retained. The preview runs independently from live weather.

| Page | What you can change |
|---|---|
| **Skycoat** | Turn weather on or off, choose the effect profile, show the minimap button, adjust both speeds, reduce motion or allow lightning flashes. |
| **Frames** | Choose where weather appears. Player and target come first, followed by action and experience bars, minimap, quest tracker, chat and Next! windows. The minimap weather switch leaves the settings button alone. |
| **Weather effects** | Choose snow, frost and icicles, breaks and fragments, rain and meltwater, wind, fog, storms or sand. **Material fractures** controls breakage. Switching off a parent leaves each dependent preference saved. |
| **Demos** | Select **Live**, **Manual test** or a preset and choose whether to randomize the demo seed. Manual tests let you set time, weather and intensity. |

To slow snow buildup and melting, lower **Simulation speed**. To slow falling flakes and sliding snow, lower **Effect speed**. Both default to 100%. For lightning, allow flashes on the main page and enable **Lightning** under **Weather effects**. Reduce motion and 0% effect speed both suppress flashes.

## Profiles and artwork

Skycoat simulates a light breeze from 50% rain or snow intensity. At 80% the wind becomes moderate in snow and strong in rain. The Wind switch controls these gusts. Lightning still requires a thunderstorm and the separate lightning setting.

The Sandstorm switch controls both blowing sand and the faint drift over dry ground in Tanaris, Gadgetzan and Silithus. These effects use the sand animation alone. Clear weather leaves at most a thin dusting from the ground. To try it from a clean surface, enter `/skycoat live`, then `/skycoat test day clear` and `/skycoat climate Gadgetzan`. Wait a few seconds. Use `/skycoat live` to return to the game weather.

[Fog and haze](https://github.com/simonjacknine/skycoat/blob/main/docs/art/Fog/README.md) drift along unit frames, the minimap and zone label, action bars and end caps, exposed XP sections, chat windows and both edges of the primary quest tracker header. Chat motion pauses while typing. Immersive also covers the menu and bag strips. Try `/skycoat test day fog heavy`, then `/skycoat weather clear` and `/skycoat live`. The client has no separate fog signal. Humidity is a climate readout. Rain and melting deposits supply visible water.

[Sand and sandstorms](https://github.com/simonjacknine/skycoat/blob/main/docs/art/Sand/README.md) use the matching `Skycoat_Palettes` package. Sand rests only on upward-facing ledges and shallow curves. Grains slide down steep rims and fall away from the sides. Strong wind produces denser showers once the ledge is more than half full. Rain darkens and washes away deposits. Reduced motion and zero effect speed hide airborne grains. Typing hides them in that chat window. Try `/skycoat sandstorm` or hold `/skycoat test day sandstorm heavy` for a minute, then use `/skycoat weather rain` and `/skycoat live`.

Each surface needs artwork registered for its actual layout. Skycoat supports the native WoW Forever HUD. **Next!** (addon folder `QuestTargets`) is the only optional UI integration. HUD artwork is being produced in issue #5. [Layout catalog](https://github.com/simonjacknine/skycoat/blob/main/docs/effect-architecture.md) · [Artwork matrix](https://github.com/simonjacknine/skycoat/blob/main/docs/Skycoat-Wetterpaletten-Matrix.md)

**Subtle** keeps the base layers. **Balanced** is the default and keeps the previous Immersive edge effects. **Immersive** adds [interior snow, frost and runoff](https://github.com/simonjacknine/skycoat/blob/main/docs/art/Immersive.md) across the supported stock HUD. Switch with `/skycoat effect balanced` or `/skycoat effect immersive`. A fixed seed keeps coordinated variants repeatable.

[Portrait frost](https://github.com/simonjacknine/skycoat/blob/main/docs/art/PortraitFrost/README.md) grows inward from the rim of the standard round player and C60 target portraits, even in dry cold. The center and level badge stay clear. **Ice and frost** controls the glass and outer frost together.

Install the matching `Skycoat_Palettes` folder alongside `Skycoat` for the winter artwork. The [fixed round minimap](https://github.com/simonjacknine/skycoat/blob/main/docs/art/Minimap-Standardring/Winter/README.md) supports snow banks, frost, a detachable ice plate, icicles and melting water. The same Minimap switch covers the native zone strip above the map. Moving the strip below the map disables its weather and leaves the ring active. Tracking, calendar and addon indicator buttons have their own edge effects.

On **Balanced** and **Immersive**, strong wind lifts snow from cold deposits. [Blowing snow](https://github.com/simonjacknine/skycoat/blob/main/docs/art/StormGusts/README.md) follows each visible ledge or curve. Several overlapping plumes travel together and change direction between passes. Each surface draws a seeded sequence of three variations with no immediate repeats. **Effect speed** controls the motion. Normal snowfall and occasional light ice wind keep their own timing. **Loose snow on edges**, **Blowing snow** and **Ice chips** have separate controls. Disabling settled snow or the frozen fringe also disables its dependent particles.

The fixed ring and upper strip share four snow patterns. The pattern stays in place until the last snow melts. **Breakable snow ledges** lets a strong gust shed the exposed left or right edge once per deposit. In live weather, a rise into strong snowfall (80% or higher) can trigger a break on a cold, exposed bank that is already at least three quarters full. New snow can rebuild it after a partial thaw. The remaining snow stays put in dry cold weather.

The [normal C60 target frame](https://github.com/simonjacknine/skycoat/blob/main/docs/art/TargetFrame-PortraitOn-C60/Winter/README.md) has four snow patterns. Each deposit keeps its pattern across target switches until it melts. Strong gusts can dislodge snow from the left end of the name bar or the right portrait rim. The ice plate on the left can break during thaw. Target auras, a cast bar or a visible target of target hide the hanging icicles, chips and drips. Changing targets during combat suspends the overlay until the layout can be checked again. Elite and rare ornaments require separate artwork.

The [horizontal action bars](https://github.com/simonjacknine/skycoat/blob/main/docs/art/ActionBar-Winter/README.md) use one continuous cover per standard twelve-slot row. The main frame, both end caps and the experience rim share a snow pattern. Alliance gryphons and [Horde wyverns](https://github.com/simonjacknine/skycoat/blob/main/docs/art/ActionBar-Horde-Wyvern/README.md) have separate artwork for each side. Extra rows pick their own pattern. With both lower rows hidden, weather spans the full experience rim. Action Bar 2 on the left leaves the right half exposed. Action Bar 3 on the right leaves the left half exposed. Showing both pauses XP weather while preserving the XP setting. The outer edge on Action Bar 1 pauses while XP is visible, even with XP weather disabled. Immersive still covers the button faces, leaving the central icon, key and count clear. The outer edge returns when XP disappears or switches to reputation. Action Bars 2 and 3 keep their own weather whenever shown, either separately or together. Both end caps keep their effects. Bars 4–8 have no effect on XP weather.

The [vertical winter draft](https://github.com/simonjacknine/skycoat/blob/main/docs/art/ActionBar-Vertikal/README.md) covers the top and both edges of standard twelve-slot bar 4, alone or with bar 5 on its left. Both columns use the current snow level when shown. The inner edges leave a gap at the default spacing. Studio measurements and in-game verification are pending. Immersive places separate deposits on occupied cells of supported custom grids.

From **Balanced** upwards, loose snow slides down the gryphons, wyverns and sides of supported action bars. On each wyvern it follows the neck and the outer wing. The amount of settled snow and the current snowfall, wind or meltwater determine how often clumps fall and scatter. In still, dry cold the snow stays put. Turn off **Loose snow on edges** to hide just these particles.

The [quest tracker](https://github.com/simonjacknine/skycoat/blob/main/docs/art/QuestTracker-PrimaryHeader-C60/Weather/README.md) follows the two rails of **All Objectives** whether the quest list is open or closed. Frost and short icicles can form in dry cold. Snow, rain, meltwater and gusts follow the current weather. The optional Next! integration has separate controls.

With **Next! Tracker & Picker** enabled, weather follows the metal bottom edge of the Target Tracker and the top rule of the Target Picker. A transparent tracker stays clear. The picker leaves targets, search and close controls free. Use `/skycoat module next off` to disable both windows and the objective bar. Use `/skycoat module nextbar on` to restore the bar alone. The stock quest tracker keeps its own switch. See the [tested Next! layouts and remaining client checks](https://github.com/simonjacknine/skycoat/blob/main/docs/effect-architecture.md#next-und-questtargets).

The [chat weather palette](https://github.com/simonjacknine/skycoat/blob/main/docs/art/ChatFrame1-RightRail/Winter/README.md) follows the upper and right edges of the selected Blizzard chat tab and visible floating windows. Each edge can work independently. The upper edge sits behind the clickable tabs. While you type, motion pauses and existing deposits stay in place. Use `/skycoat module chat on` or `/skycoat module chat off` for all ten windows. Check the active chat layout with `/skycoat status`.

The [winter palettes](https://github.com/simonjacknine/skycoat/blob/main/docs/art/WinterHarmony/README.md) use the same falling speed on all surfaces. Effect speed controls the motion. Simulation speed controls accumulation and thaw. Snow settles above ice and tones down exposed frost as the bank grows. Each portrait uses one of three seeded patterns with clear space around the eyes.

## Patch notes in Addon Gazette

If you use [Addon Gazette](https://github.com/simonjacknine/addongazette), open `/gazette` and find **Skycoat** under **Interface**. Subscribe there to include unread updates in Daily News. Skycoat works independently of Gazette and leaves your subscription settings alone.

German clients receive German notes. Other clients receive English notes. Gazette 1.0.0 refreshes translations after a language change and keeps your read status. Use `/gazette check Skycoat` to check registration in game.

## Commands

| Command | Behavior |
|---|---|
| `/skycoat help` | Show the command reference. |
| `/skycoat options` | Open settings. |
| `/skycoat setup` | Compare profiles and simulation speeds in the two-step guide. |
| `/skycoat effect <subtle\|balanced\|immersive>` | Set the effect profile. |
| `/skycoat on` or `/skycoat off` | Toggle all Skycoat effects. |
| `/skycoat module <frame> <on\|off>` | Toggle `minimap`, `tracker`, `player`, `target`, `actionbar`, `xp`, `chat`, `next`, or `nextbar`. The action bar switch covers bars 1–8 and their end caps, plus the stock micro menu and bags in Immersive. Chat covers the selected tab and visible undocked windows. |
| `/skycoat icon <on\|off>` | Toggle the minimap button. |
| `/skycoat motion <reduced\|normal>` | Set the animation level. Reduced motion also suppresses lightning reflections. |
| `/skycoat speed <0-300>` | Set **Effect speed (%)** for live weather and previews. 0 holds playback and pauses falling ice. 100 is normal and 300 runs motion at triple speed. Deposits keep evolving at the selected simulation rate. |
| `/skycoat fractures <on\|off>` | Toggle prepared material fractures. When off, deposits use their ordinary growth and thaw phases. |
| `/skycoat simulation <0-200>` | Set **Simulation speed (%)** for live weather and previews. 100 is the default rate. At 50 the model takes half as many steps. At 0 buildup and thaw pause while playback can continue. |
| `/skycoat lightning <on\|off>` | Toggle lightning reflections in simulated thunderstorms. |
| `/skycoat test dusk rain heavy` | Start a manual test. Optional intensity defaults to `light`. |
| `/skycoat test night snow 28%` · `/skycoat intensity 70%` | Test rain or snow at a whole percentage from 0% to 100%. Change the intensity during the test without resetting deposits. |
| `/skycoat time <time>` | Set `morning`, `day`, `dusk`, `night`, or a time such as `06:45`. |
| `/skycoat weather <weather>` | Set `clear`, `rain`, `snow`, `sandstorm`, `other`, `unknown`, `storm`, `fog`, `frost`, or `wind`. |
| `/skycoat intensity <light\|moderate\|heavy>` | Set manual weather intensity. Available for rain, snow, sandstorms, fog, wind and simulated thunderstorms. |
| `/skycoat temperature <cold\|mild\|auto>` | Set simulated air temperature. |
| `/skycoat humidity <0–100\|auto>` | Set the humidity readout for a manual climate probe. |
| `/skycoat climate [zone name]` | Show the live climate or try a zone such as `Ironforge`. English and German place names are accepted. |
| `/skycoat status` | Show the mode, climate, frames, and live readings. The numbers after **Action Bars** identify the bars currently carrying weather. |
| `/skycoat measure` | Show the current raw reading, source and effective live precipitation. |
| `/skycoat measure auto` · `/skycoat measure manual` | Use native readings or restore saved references for the current weather type. |
| `/skycoat measure reset` | Delete the three references for the current weather type and return it to automatic readings. |
| `/skycoat measure <light\|moderate\|heavy>` | Optionally record a reference in Live mode. Three ordered references enable a manual override. |
| `/skycoat seed <number\|fixed\|random>` | Set demo repeatability. A seed change restarts the running demo. |
| `/skycoat live` | Return to your current zone, time, and weather. |

## Weather changes and testing

Skycoat uses the first readable rain, snow or sandstorm intensity automatically. The Forever API specifies a number without documenting its range. Skycoat treats values from 0 to 1 as continuous strength. A reading of 0.283 gives 28.3% input and zero stops new precipitation. Missing, protected, non-finite or out-of-range readings fall back to Light (32%) for an active type. Clear, miscellaneous and unknown types supply no precipitation.

For rain and snow, Skycoat labels positive readings below 40% as Light, 40% to below 70% as Moderate and 70% or more as Heavy. For sandstorms the labels follow equal thirds. Falling snow and rain respond in one-percent steps within these bands. Snowflakes fall more slowly in light snow. The player portrait uses five flake densities. Paired rain streams change density at different points so a shower builds gradually.

Your three saved references correspond to 32%, 62% and 100%. Skycoat interpolates between them for rain and snow. Use `/skycoat measure auto` during that weather type to bypass them without losing the values. Incomplete references leave automatic mode active. Adjusting time, humidity, temperature or zone from Live preserves the exact precipitation reading, including zero. Selecting a new weather type or a named intensity uses the preset levels. With no zone data, a zero-intensity snow report lets stored cold fade away. The effect tier controls artwork coverage independently.

When all surfaces sleep, continuous polling stops. On wake, Skycoat first checks the current location and weather. If an event was missed, deposits age in the observed climate without adding precipitation for the uncertain interval. Timestamped changes retain their original history.

Live weather combines the readable client signal, zone climate and the indoor flag. Forever interface 16001 exposes clear, rain, snow, sandstorm and miscellaneous weather types. The dedicated thunderstorm, fog and wind scenarios are available in previews. Snow and ice persist through a zone change and thaw as the surface warms. Rain dries and settled sand gradually clears indoors. The manual preview has its own state. For a repeatable transition use a matching art package, select `/skycoat seed 1729`, then `/skycoat test night snow heavy`. Let snow accumulate, select `/skycoat weather clear` and `/skycoat temperature mild`. Weather overlays leave mouse input to the underlying UI. Use `/skycoat live` to return to the character's weather.

In [mapped frozen caves and passes](Zonenklima.md#eisige-höhlen-und-pässe), including Coldridge Pass in Dun Morogh, shelter stops incoming weather while the air stays below freezing. Snow and ice stop melting on entry. Check `/skycoat climate` for the local name and `Frozen shelter`. Other interiors retain their usual warmth.

Selected [zones and dungeons](Zonenklima.md#ortsnebel) supply a local fog level even when the sky is clear. Only the listed dungeon areas retain fog indoors. In Scarlet Monastery this requires a confirmed Graveyard wing. The Ruins of Lordaeron dungeon has its own fog profile, separate from Undercity. The stronger of local fog and weather haze drives the same mist layer. Check `/skycoat climate` for the local value.

Use an external addon such as Addon Profiler to measure the cost of the same HUD before and after a weather change. [In-game procedure](https://github.com/simonjacknine/skycoat/blob/main/docs/effect-architecture.md#ingame-messen)
