# Runtime reliability and release evidence

[Phase 8 of #73](https://github.com/simonjacknine/skycoat/issues/73) covers the path from an installed add-on to visible weather. A registered palette can still be absent on screen.

## Diagnose a missing effect

Run `/skycoat doctor` while the problem is visible. The snapshot reports the current weather input, module availability, active surface owners, registered integration health, region counts and recorded errors. Region counts include transparent rests. Use `/skycoat doctor target`, `/skycoat doctor player` or `/skycoat doctor minimapHeader` for the layout ID and individual classes. Surface keys are case insensitive. This reads existing playback state and add-on metadata. It never requests an add-on, queries unit auras, runs a layout resolver, advances motion or refreshes the weather.

- **Palettes REGISTERED** confirms that the provider loaded. Region counts include transparent rests. Outside combat, the texture summary checks assigned sources, transparency and loading state on those regions. Even an assigned path cannot verify the local file contents. If every surface stays blank, reinstall the complete package with all media and restart WoW. The offline visibility tests check the sampled files on disk.
- **ABSENT**, **INACTIVE** and **LOADING** describe the host. An installed sibling can remain idle until its host loads. An active host with **UNREGISTERED** or **FAILED** needs investigation. Record the version and the failure line.
- **PLAYING**, **PAUSED**, **REST** and **IN FLIGHT** distinguish an active native clock, stopped motion, an intentional quiet interval and a released fragment. **LOADING** on a row means a texture request is pending. This snapshot cannot prove individual pixels reached the screen.
- **OFF** indicates a global switch, a choice under **Frames → Effects by frame** or a motion policy. **BLOCKED** identifies a mask or material requirement. At the target foot, auras, a cast bar, target of target or inaccessible artwork can suppress falling sand. The upper gust and deposit remain independent. **IDLE** on a layer is normal outside its weather.
- **IDLE** on a surface means no active binding. Record the owner and layout while the relevant target or window is visible. Use `/skycoat inspect` outside combat if the artwork is unfamiliar.

## Repeatable checks

The [startup tests](../../tests/integrations/integration_startup.lua) model one automatic loading opportunity when the host loads. An early host can miss it. Unrelated or duplicate events cannot retry it. A fresh client recreates the preconfigured layout and restores settings with the correct world-entry flags. [Recovery tests](../../tests/integrations/integration_recovery.lua) also suppress automatic loading, exercise incomplete host registration and defer combat activation. [Integration contracts](integration-compliance.md) cover ownership, cleanup and frame budgets.

The [visibility matrix](../../tests/helpers/weather_visibility.lua) checks the active panel, source texture, opacity, parent visibility and native playback. A seeded rest gets a native loop boundary. An airborne sand assertion rejects a spill-only lane. Expected classes are explicit so removing artwork cannot remove its own test. Run `python tests/run.py` from the repository root.

| Surface group | Expected coverage and intentional differences |
| --- | --- |
| [Native HUD](../../tests/engine/visibility_native.lua) | Player, target, minimap, tracker and main chat cover snow, ice, rain, settled sand, blowing sand, wind and fog. The minimap title omits the standalone wind strip. Native map controls use snow, ice and rain. A live sandstorm switches to rain after a target change and rescale. |
| [Native elite and rare targets](../../tests/profiles/profile_target_elite.lua) | Plain → gold → silver → winged gold on either base → plain → clear. Include the first target acquired during lockdown, incomplete atlas swaps and invalid sheet pairs. Check all three ornament banks across the full weather matrix and [stock C60 under BBF](../../tests/integrations/bbf/profile_bbf_native_elite.lua) in rain. |
| [BBF](../../tests/integrations/bbf/visibility_bbf.lua) | Both mirrored unit frames, Classic ring and title at two scales. Check the owning integration, both title alignments, dragon variants and reduced bars. The title omits standalone wind. |
| [BBF NPC dragons](../../tests/integrations/bbf/profile_bbf_custom_elite.lua) | Check the full weather matrix on mirrored Forever, No Mana, XL, Reduced, No Name Background, Retail and Prepatch. Verify the actual film and rail contacts during combat, including the Retail rare crop in Prepatch. [Classic and Classic HD](../../tests/integrations/bbf/profile_bbf_classic.lua) also cover a dragon created after combat begins. |
| [Action bars and XP](../../tests/engine/visibility_bars.lua) | Eight bars, scaled vertical rails, both factions, full and half XP and covered XP. End caps omit wind. Utility surfaces use snow, rain and fog. [Gamepad groups](../../tests/profiles/profile_gamepad.lua) and [gamepad XP](../../tests/profiles/profile_xp_gamepad.lua) also exercise their alternate ownership. |
| [FlareUI recovery](../../tests/integrations/flare_rebind.lua) | With native bar 2 visible, load FlareUI during combat. Confirm automatic adoption after combat, inherited frame strata and level, and both orientations of the shared main-bar art. Check that `/scflare status` reports a deferred failure and world entry restores the surfaces. An explicit stop must persist until reload. |
| [FlareUI units](../../tests/integrations/flare_units.lua) | Reacquire a target after the secure state driver shows it. Check normal and decorated ranks, combat and independent frame sizes. |
| [FlareUI bars](../../tests/integrations/flare_bars.lua) | Move XP above or below a row. Check cropped sparse buttons, exposed utility tops, Immersive interiors and unrelated updates during combat. |
| [FlareUI tracker](../../tests/integrations/flare_live.lua) | Check automatic startup of the [bundled integration](../art/FlareUI/README.md#try-the-integration) at login and reload with and without `LoadWith`. Check both rails on the open and minimized title in all three styles, the standalone plus and reopening. Include runoff, airborne sand, thaw and clearance checks. |
| [FlareUI weather matrix](flareui-weather-matrix.md) | The [separate offline replay](../art/FlareUI/README.md#repeat-the-offline-measurements) checks player, target and focus variants, round and square maps with controls, eight bars, faction end caps, XP sections and chat. Confirm visible placement and click-through in WoW. |
| [Generic presets](../../tests/engine/visibility_generic.lua) | All five shapes include airborne and deposited sand. Rectangles and the vertical rail carry icicles. The square and ring use frozen fringe. Check removal of each previous owner. |

[Frame preferences](../../tests/integrations/surface_effects.lua) follow the canonical
surface ID through reloads and provider changes. Only local exclusions are saved
in `SkycoatDB.surfaceEffects`. A disabled class loses its subscription on that
surface and [stops pending textures and flights](../../tests/profiles/surface_effects.lua).
[Material tests](../../tests/engine/surface_effects.lua) cover exposed sand and snow,
including particles registered after binding. The renderer shares one extra
visual sample only where a hidden companion changes the mixture. There is
still one weather model and one event clock per class.

[Frame profiles](../../tests/engine/surface_profiles.lua) use the same IDs.
`SkycoatDB.surfaceProfiles` and `SkycoatDB.actionBarProfile` store explicit
tier IDs 1–3. An absent value inherits the next preset. A bar can have its
own override even when it currently matches the group. The layout queue
applies a tier change after combat without restarting the shared simulation.
`/skycoat doctor actionbar2` reports the effective preset, its source and
any pending change. The [bar tests](../../tests/profiles/action_surface_profiles.lua)
check hidden buttons, separate XP ownership and utility artwork.

When adding an integration or effect, extend the relevant matrix and [installation cases](../../dev/release/readiness.py). Include a failure case that would leave another layer visible. The installed checks use the shipped TOCs in a clean temporary directory. Each test starts in its own Lua 5.1 runtime.

### Elite portrait acceptance for [#56](https://github.com/simonjacknine/skycoat/issues/56)

1. Use the default WoW Forever target frame with Skycoat and its palettes. Set `/skycoat seed 6257`, then `/skycoat test night snow heavy` and `/skycoat temperature cold`. Leave the scene running.
2. Select a normal creature, a gold elite, a rare, a rare elite, a winged gold boss and the normal creature again. Clear the target. Repeat during combat and with `/skycoat test day rain heavy`. Inspect the active layout with `/skycoat doctor target`. Rare and rare elite share a silver wing. A rare base with boss status must show winged gold.
3. At UI scales 1.00 and 0.75, check the crest, spines, bar edges and lower clearance during a cast and with auras. Confirm the name, health, portrait, dragon features and level remain legible. Compare the projected silver crest and wing with a native Studio capture before signing off. Check normal portrait clicks and confirm that no duplicate or stale weather remains.
4. Repeat with BetterBlizzFrames on the stock rim, a mirrored Forever rim, Retail, Prepatch, Classic and Classic HD. Start with the player dragon disabled and the target dragon visible. Enter combat on a normal target before selecting the first rare. Then enable the player dragon and include a self-target in the rotation. Run `/skycoat bbf` outside combat to identify the art.
5. Check that hiding a separate BBF dragon restores the plain replacement rim. No Portrait and Pixel Border have only a small classification icon, so only the rails carry weather. Record the BBF version and settings for any discrepancy, then restore `/skycoat live` and the previous seed setting.

## Candidate checklist

The [release process](../Release.md#preparing-a-release) uses the following stages. Keep the candidate ZIP and its verification record together outside the game.

| Stage | Required evidence |
| --- | --- |
| Code Verified | Successful full checks for the candidate commit. Record the run URL or local test report with version and totals. |
| Package Verified | The build compares every file against the checkout and executes the installation cases. The main push build records its run ID, commit, ZIP SHA-256 and case list in `verification.json`. |
| Visual Verified | Review the same candidate at 100% simulation and animation speed with a fixed seed. Record images or video at two UI scales. Check edge continuity, overhangs, rests, mirrored artwork, clear labels and independent sand lanes. |
| Ingame Verified | Record the WoW Forever build, BBF and FlareUI versions, settings, steps and results below. Include any script errors and Addon Profiler measurements under the same conditions. |
| Release Ready | All four stages passed for the same candidate. A new commit or rebuilt archive requires a matching review. |

1. Install all five folders from the ZIP. Cold start with BBF and FlareUI disabled. Run `/skycoat doctor` in live mode before opening any preview. Check that the preview remains unloaded.
2. Select a native target. Use `/skycoat seed 6257`, `/skycoat simulation 100`, `/skycoat speed 100` and `/skycoat test day sandstorm heavy`. Watch the deposit develop. Add and remove auras, cast bar and target of target. Check `/skycoat doctor target` while blocked and after the lower edge clears.
3. Enable BBF and its integration, configure a mirrored target, an elite player and the Classic minimap. Cold start, then `/reload`. Verify both frames, the ring and title with `/skycoat test night snow heavy` and `/skycoat temperature cold`. Record `/skycoat doctor` and `/skycoat bbf`.
4. Switch to rain, wind and fog. Change scale, target and bar visibility. Check the XP halves, chat focus, combat transitions, click-through and recovery after combat. Return with `/skycoat live` and restore previous preferences.
5. In **Frames → Effects by frame**, turn off target snowfall while keeping settled snow. Check the player, switch targets and reload. Toggle the global snowfall switch off and on. Verify the target still omits flakes. Restore just that frame using **Reset this frame**. Repeat with BBF and check separate bars using the gamepad selector.
6. Set the global profile to **Immersive** and **Frames → Action bar profile** to **Subtle**. Confirm player portrait weather stays immersive and visible buttons lose their interior artwork. Set just Action Bar 2 to **Immersive**, leave a button empty and reload. Check the empty slot and XP edge. Select **Follow Action Bars** on the bar and **Follow global preset** on the group to restore the previous detail.
7. Disable BBF and enable FlareUI 7.4.11 or later with **Skycoat [FlareUI]**. Check automatic startup after login and `/reload` with `/scflare status`. Follow the [FlareUI checklist](flareui-weather-matrix.md#in-game-checklist), including both map shapes and all four combinations of **Bar Frame Art** and **Always Show Buttons**. Restore `/skycoat live` and the previous settings.

Download the reviewed artifact to `.release/` at the matching checkout. Complete the `code`, `visual` and `ingame` entries with a reviewer, evidence and a boolean `passed` per stage. Leave unverified entries pending. Run `python dev/release/readiness.py check` before tagging. Keep the record private. Use [the release commands](../Release.md#preparing-a-release) to generate a separate, public tag message. The tag workflow verifies the recorded main run, approvals and original ZIP again. The release manager remains responsible for confirming the client observations.
