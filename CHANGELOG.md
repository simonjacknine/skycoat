# Skycoat changelog

## [Unreleased]

## [1.0.6] - 2027-01-02

### Important

- **FlareUI 7.4.11 or later** · Weather starts automatically on WoW Forever. If you install Skycoat manually, copy all five folders from the ZIP into `Interface/AddOns`, including `Skycoat_FlareUI`.

### Added

- In the **FlareUI**, **Forever** and **Modern** layouts, rain runs down portrait rims and the sides of player, target and focus frames. Snow and ice follow the health and resource bars. Adjust individual effects under **Skycoat → Frames**.
- In **Immersive**, the square minimap gains frost along all four inside edges and falling snow over the map. On a rotating round minimap, the weather stays on the fixed rim.
- On FlareUI action bars 1–8, **Bar Frame Art** covers the whole bar. **Always Show Buttons** alone includes empty buttons. Turn both off to limit deposits to occupied slots.
- Overlapping buttons shelter only the part of the experience bar beneath them. Weather also follows the visible menu and bag buttons, including borderless layouts.
- Weather follows the quest tracker as you collapse it and switches to the active chat tab. Moving effects pause while you type in that chat window.

### Changed

- Skycoat Preview and Skycoat [FlareUI] now show the Skycoat icon in the AddOn List.
- Outside combat, `/skycoat doctor` reports the texture status of visible effects and suggests reinstalling the full package if textures are unassigned.

### Fixed

- On the round minimap, raindrops collect at the rim, break free and fall without stretching into long strands.
- Wind now passes in front of portraits, names and bars on player and target frames.
- In **Immersive**, snowflakes on Blizzard action bars now follow visible slots when buttons change in combat.

## [1.0.5] - 2026-12-31

### Added

- Under **Skycoat → Frames → Effects by frame**, choose which weather effects appear on each frame. For example, turn off **Fog** on just one action bar. Effects you disable under **Weather effects** stay off everywhere.
- Use **Frame profile** to set the detail level of a single frame to **Subtle**, **Balanced** or **Immersive**. In the gamepad UI, use sliders to select the frame and profile.
- Set **Action bar profile** for all action bars, including gamepad bars. A bar’s own profile takes priority. The experience bar stays independent.
- **Reset this frame** restores the inherited profile and effect settings for the selected frame without changing its main switch.

### Changed

- `/skycoat doctor target` now shows which profile the target frame uses, where it comes from and whether a change is pending.

### Fixed

- Snow, ice, rain and sand now follow the gold or silver dragon around elite, rare and boss target portraits. This also works when switching targets in combat and on supported BetterBlizzFrames layouts.
- In the **No Portrait** and **Pixel Border** layouts of BetterBlizzFrames, weather stays on the bars and leaves the small target classification icon clear.

## [1.0.4] - 2026-12-30

### Important

- If you install Skycoat manually, copy all four folders from the ZIP into `Interface/AddOns`.

### Changed

- Two new sub-addons load only when needed. **Skycoat Preview** handles demos and weather tests. **Skycoat [BetterBlizzFrames]** brings weather to supported frames and the Classic minimap when you use BetterBlizzFrames.
- The new API helps us add weather to other UI add-ons faster and more safely. If one integration fails, Skycoat can turn it off separately.

## [1.0.3] - 2026-12-29

### Added

- Weather now follows the square and round buttons on WoW Forever’s native gamepad action bars and the shorter experience bar. You can turn each off separately under **Skycoat → Frames**.
- On the BetterBlizzFrames Classic minimap, weather covers the ring and the zone title above it. If the title sits below the map, only the ring gets weather.

### Changed

- In the gamepad UI, **Effect profile** and the four choices under **Demos** now use sliders. The mouse and keyboard UI keeps the dropdowns. Your selections carry over when you switch.
- On supported BetterBlizzFrames player and target frames, snow and sand slide off exposed edges. **Immersive** adds frost and snow along the inner edges of portraits and bars.
- Rain follows the contours of buttons and bars more closely. On BetterBlizzFrames target frames, drops stop falling from the lower edge when buffs or debuffs appear below it.

### Fixed

- After selecting **Manual test** with the mouse in the gamepad UI and closing settings, you can press gamepad buttons without triggering Blizzard’s blocked action warning.

## [1.0.2] - 2026-12-28

### Added

- Skycoat now detects BetterBlizzFrames automatically and adds weather to supported player and target frames. You can turn each frame off separately under **Skycoat → Frames**.
- Skycoat supports BBF’s Classic, Classic HD, Forever, Retail and Pre-patch layouts, including mirrored target frames and portraits with Big Debuffs enabled.
- Weather adapts to Big and XL health bars, hidden mana bars, No Portrait and Pixel Border.
- Snow, ice, rain and sand follow the contours of Elite, Rare and Rare Elite dragons, including the separate dragon textures in Starter and Bodify.
- Weather stays visible when you switch between compatible targets in combat. If a new frame shape needs to be measured, effects on that frame pause until combat ends.
- Use `/skycoat bbf` outside combat to check which layout Skycoat detected for each frame and see its measurements.

## [1.0.1] - 2026-12-27

### Important

- Skycoat no longer adds weather to the Next! Target Tracker, Target Picker or Objective Bar. Their settings have been removed from Skycoat.

### Added

- On WoW action bars 1–8, snow, ice, rain, wet surfaces and sand now follow visible buttons, including empty slots you keep on screen.
- Test rain or snow at any whole percentage from 0% to 100%. Try `/skycoat test night snow 35%`, then `/skycoat intensity 70%`. Check the current test value with `/skycoat status`.
- Look for the snow-covered S on the minimap, in settings and in the AddOn list.

### Changed

- Rain and snowfall change more gradually with intensity. In light snow, fewer flakes fall and they drift down more slowly.
- Weather now reaches exposed sections of the XP bar between buttons on action bars 2 and 3, even when action bar effects are disabled.

### Fixed

- Snow and sand taper off at the edges of individual buttons. Sand piles keep their shape on narrow buttons.
- Snowfall, wind and blowing sand continue across gaps instead of stopping at each button.

## [1.0.0] - 2026-12-24

### Important

- Extract both folders, `Skycoat` and `Skycoat_Palettes`, directly into `Interface/AddOns`. Open **Settings → AddOns → Skycoat**, click the minimap button or type `/skycoat options`.

### Added

- On first launch, compare three profiles in the same snowfall, then watch snow build up at 25%, 100% and 150% simulation speed. Apply your choices, skip the preview or run it again with `/skycoat setup`.
- **Subtle** keeps the effects light. **Balanced**, the default, adds loose snow and longer icicles along the edges. **Immersive** extends snow, frost and runoff onto portraits, bars, action buttons, the menu and bags.
- **Live** picks up rain, snow, sandstorms and their intensity from the game. Frames start clear on login and after `/reload`. Existing deposits stay with you when you change zones.
- **Location, time of day and shelter** affect melting. Warm rooms melt snow and ice completely. Snow can linger in frozen caves, and frost can form even in dry cold.
- **Wind and fog** are simulated. Rain and snow bring a light breeze at 50% intensity. At 80%, wind becomes moderate in snow and strong in rain. Some areas can get fog even in clear weather.
- **Sand** drifts across your bars on clear days in Tanaris, Gadgetzan and Silithus. Dunes grow during sandstorms, grains spill over the sides and rain washes the sand away. Sand still drifts when Wind is off.
- Choose **Player Frame, Target Frame, Action Bars 1–8 as a group, Experience Bar, Minimap, Quest Tracker and Chat Windows** independently. You can click through all the effects.
- Skycoat supports horizontal and vertical bars, gryphons, wyverns and exposed sections of the XP bar. Weather also reaches the minimap ring, the zone strip above it, supported buttons and the quest tracker header. Chat effects pause while you type, including in undocked windows.
- With **Next!**, one switch covers the Target Tracker, Target Picker and Objective Bar together. The Objective Bar also has its own switch.
- **Snow** – Falling snow, settled snow, loose snow on edges and blowing snow.
- **Ice** – Ice and frost on frames and portraits, ice glaze, a frozen fringe of short icicles, ice chips, and hanging and falling icicles.
- **Material fractures** – Gusts can break off snow ledges, and ice plates can come loose as they thaw. Toggle each separately or switch off all breakage. Icicles still grow and thaw with breakage off.
- **Water** – Rain, rain droplets, water film and meltwater.
- **Wind and storms** – Wind, light ice wind, fog, storms and lightning.
- **Sand** – Control sandstorms and blowing sand separately from settled sand.
- **Simulation speed** (0–200%) controls buildup, melting and drying. **Effect speed** (0–300%) controls motion such as falling flakes and sliding snow. Both default to 100%. Set either to 0% to pause just that part.
- **Reduce motion** holds animations and suppresses flashes. Lightning flashes are off by default. To see them during simulated thunderstorms, enable **Allow lightning flashes** and **Weather effects → Lightning** with normal motion and effect speed above 0%.
- **Enable frame weather** switches all weather on or off. Move or hide the **minimap button** independently of minimap effects. Skycoat saves settings across your account, including preferences within disabled groups. You can reset each settings page separately.
- **Nine demos** – Weather journey, Extended weather study, Five-second loop, Weathered edges, Surface deposits, Snow to sunshine, Mountain to forge, Jungle and desert and Tanaris sandstorm. Randomize each run, repeat a sequence or set your own seed with `/skycoat seed 1729`.
- **Manual test** lets you choose time of day, weather and intensity (light, moderate or heavy). Try `/skycoat test night snow heavy`, then `/skycoat weather clear`. Chat commands also let you set an exact time, zone, temperature and humidity. Humidity is for display only. Return to game weather with `/skycoat live`.
- **Check the weather** – `/skycoat status` shows current weather, `/skycoat climate` shows the local climate and `/skycoat measure` shows raw and effective intensity. Save light, moderate and heavy readings for each precipitation type, switch back to automatic readings or reset your references. Type `/skycoat help` for all commands.
- **Addon Gazette** is optional. Open `/gazette` and subscribe to Skycoat under **Interface** to include updates in **Daily News**.

## [0.19.0] - 2026-12-10

### Added

- Skycoat selects artwork to match each supported frame and its layout.

### Important

- Each layout needs matching artwork. Install Skycoat_Palettes alongside Skycoat for the winter effects.

### Fixed

- Light snowfall no longer covers as much of a clear surface as heavy snowfall.

## [0.18.4] - 2026-12-08

### Changed

- Effect intensity changes the density of snow. Flakes settle in more varied places.

### Added

- Fully grown ice crystals can break apart.

## [0.18.2] - 2026-12-08

### Added

- Use /skycoat simulation 50 to let snow build up and melt at half speed while animations keep their pace.

## [0.17.10] - 2026-12-08

### Changed

- Weather rendering takes less work. Check its cost with /skybench in the optional Skycoat_Benchmark addon.

## [0.17.1] - 2026-12-06

### Changed

- Weather effects stay visible in combat.
- Snow and ice fit the action bars, minimap, unit frames and objective tracker more closely.

## [0.16.0] - 2026-12-06

### Added

- Customize weather effects in Settings under AddOns → Skycoat.
