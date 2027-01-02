<h1 align="center">
  <img src="docs/art/onboarding/Skycoat.png" width="172" height="172" alt="Skycoat">
</h1>

<p align="center">
  <strong>Bring Azeroth’s weather to your WoW Forever UI.</strong><br>
  Watch snow settle on your action bars, rain bead on your minimap and sand spill over the edges.
</p>

<p align="center">
  <a href="https://github.com/simonjacknine/skycoat/actions/workflows/provider-generate.yml"><img src="https://github.com/simonjacknine/skycoat/actions/workflows/provider-generate.yml/badge.svg?branch=main" alt="Skycoat package build on main"></a>
  <a href="https://github.com/simonjacknine/skycoat/actions/workflows/checks.yml"><img src="https://github.com/simonjacknine/skycoat/actions/workflows/checks.yml/badge.svg?event=pull_request" alt="Skycoat pull request checks"></a>
  <a href="https://github.com/simonjacknine/addongazette"><img src="https://simonjacknine.github.io/addongazette/addons/badge.svg" height="20" alt="Addon Gazette supported"></a>
</p>

<p align="center">
  <a href="https://github.com/simonjacknine/skycoat/releases/latest"><strong>Download Skycoat</strong></a> ·
  <a href="#your-first-snowfall"><strong>Try a snowfall</strong></a> ·
  <a href="CHANGELOG.md">Patch notes</a> ·
  <a href="https://github.com/simonjacknine/skycoat/issues">Feedback</a>
</p>

## Installation

1. Download **`Skycoat-<version>.zip`** from the [latest stable release](https://github.com/simonjacknine/skycoat/releases/latest) for **WoW Forever**. Choose the attached add-on ZIP under **Assets**.
2. Close WoW. Extract all five folders side by side into `Interface/AddOns`. Update `Skycoat`, `Skycoat_Palettes`, `Skycoat_Preview`, `Skycoat_BetterBlizzFrames` and `Skycoat_FlareUI` together.
3. Start WoW and enable **Skycoat** and **Skycoat Weather Palettes**. Enable **Skycoat Preview** for demos and manual weather tests. If you use BetterBlizzFrames or FlareUI, enable the matching **Skycoat [BetterBlizzFrames]** or **Skycoat [FlareUI]** integration. Both host add-ons are optional.

**Testing an upcoming build?** Sign in to GitHub and open a [successful main build](https://github.com/simonjacknine/skycoat/actions/workflows/provider-generate.yml?query=branch%3Amain+is%3Asuccess). Download the `Skycoat-<version>` artifact and install the inner `Skycoat.zip` as above.

## Your first snowfall

On first login, Skycoat shows the same snowfall at three levels of detail.
Type `/skycoat setup` to try the walkthrough again.

1. Try **Balanced** (the default) for sliding snow and falling icicles. Choose **Subtle** for a dusting along the edges or **Immersive** for frost that reaches into portraits and across buttons.
2. Choose how quickly weather builds up and clears. Start with **100%** or try **25%** for a slower change and **150%** for a faster one. Click **Apply**.
3. Type `/skycoat test night snow heavy` and watch the snow build up around your portrait.

**Want to see it melt?** Type `/skycoat weather clear` to stop the snowfall,
then `/skycoat temperature mild` to warm the frame. Watch for drips under the edges.

> Type `/skycoat live` to return to the weather around your character.
> The preview keeps its own snow and ice separate from the live session.

## Weather on your frames

Skycoat combines the weather reported by WoW with your location and shelter.
Snow can stay on your frames after the sky clears. Walk into a warm inn and it
starts to melt. Enter Coldridge Pass in Dun Morogh and it stays frozen.

| Where to look | What to watch for |
| --- | --- |
| Player and target frames | Frost grows inward from the portrait rim. Snow slides off the curve and icicles form under the bars. |
| Minimap | Snow gathers on the ring and zone label. A gust can break a piece off the rim. |
| Action bars | Snow settles on visible buttons and forms a continuous strip over adjacent ones. Loose snow slides down the Alliance gryphons or Horde wyverns. |
| Experience bar | Weather reaches the exposed rim, including gaps between buttons on Action Bars 2 and 3. |
| Quest tracker and chat | Weather follows the **All Objectives** header and chat edges. Chat animations pause while you type. |

**Playing with a gamepad?** Weather follows the square and round buttons on
WoW Forever’s native gamepad bars and the shorter experience bar. Under
**Skycoat → Frames**, you can switch **Action Bars** and **Experience Bar**
on or off separately. The gamepad UI uses sliders for profile choices,
the frame selector and the four choices under **Demos**, even when you use a mouse.

**Using FlareUI 7.4.11 or later?** Weather starts automatically once FlareUI
and the palettes are ready outside combat. Skycoat follows the **FlareUI**,
**Forever** and **Modern** layouts, both minimap shapes and action bars 1–8.
Keep all five Skycoat folders installed even if you only use FlareUI. Its
portraits use textures from `Skycoat_BetterBlizzFrames`. Use `/scflare status`
to [check the integration](docs/art/FlareUI/README.md#try-the-integration).

**Using BetterBlizzFrames?** Skycoat follows the player and target frames in
Classic, Classic HD, Forever, Retail and Pre-patch layouts. This includes
decorated Classic frames, Big and XL health bars, hidden mana, No Portrait
and Pixel Border. On portrait layouts, snow, ice, rain and sand follow
the visible gold or silver dragon when you switch targets, even in combat.
No Portrait and Pixel Border keep weather on the bars and leave the small
classification icon clear.
The Classic minimap also gets weather on its ring and on the zone title
when it sits above the map. Use `/skycoat status` to check the active layout.
Outside combat, `/skycoat bbf` shows the player and target artwork,
texture coordinates and measured bounds separately.
[Supported layouts and checks](docs/effect-architecture.md#betterblizzframes)

Try `/skycoat sandstorm` to see sand pile up on ledges and fall away from steep
edges. In Duskwood, look for fog even on a clear day. Thunderstorms and lightning
are available in previews only.

## Settings and help

Open **Settings → AddOns → Skycoat** or type `/skycoat options`.

| I want to… | How to do it |
| --- | --- |
| Let snow build up more slowly while flakes fall at their usual speed | Lower **Simulation speed**. It also controls melting and drying. |
| Slow down falling ice, sliding snow and ripples | Lower **Effect speed**. Both speed controls default to 100%. |
| Keep my portraits immersive but tone down all action bars | Set **Effect profile** to **Immersive**, then choose **Subtle** under **Frames → Action bar profile**. |
| Change detail on just one frame | Under **Frames → Effects by frame**, select the frame and choose its **Frame profile**. |
| Keep weather off one part of the UI | Open **Frames** and turn off that frame. |
| Hide fog on one action bar | Open **Frames → Effects by frame**, select the bar and uncheck **Fog**. |
| Undo changes for one frame | Select it and choose **Reset this frame** to clear its profile and effect choices. Its master switch stays as it is. |
| Keep snow but hide flying ice chips | Open **Weather effects** and turn off **Ice chips**. |
| Limit movement and flashes | Enable **Reduce motion**. Lightning flashes are off by default. |

**Frame profile** takes priority. Choose **Follow Action Bars** to use the
group setting on a bar, end cap, gamepad bar, Micro Menu or Bag Bar. Choose
**Follow global preset** on the group or any other frame to use Skycoat’s
main profile. The experience bar stays independent. Switching back to an
inherited profile keeps your individual effect checkboxes.

Profiles control the artwork on a frame. Weather intensity and both speed
controls stay shared. Some frames use the same artwork for **Balanced** and
**Immersive**. The Micro Menu, Bag Bar and main bar under a visible experience
bar have their own effects only in **Immersive**. Layout changes wait until
combat ends.

Every frame follows **Weather effects** until you customize it. Turning off an
effect there disables it everywhere. Turning it back on preserves your choices
for individual frames, even after a reload or a switch to BetterBlizzFrames.
The list shows effects supported by the selected frame across detail levels.

<details>
<summary><strong>Why are my frames bare?</strong></summary>

Every login and `/reload` starts with clean frames. Your settings carry over.
Try `/skycoat test night snow heavy` and allow time for snow to settle. If the
frames stay clear, check that Skycoat and its palettes are enabled, **Simulation speed** is
above 0% and the frame is selected under **Frames**. Check **Weather effects**
and the selected frame under **Effects by frame** as well.

Skycoat only draws on layouts it recognizes. A custom frame or a different
target border can leave that surface clear. Use `/skycoat status` to inspect
the active frames and `/skycoat live` to end the test.

</details>

<details>
<summary><strong>How do I try other weather?</strong></summary>

Open **Demos** to choose a preset or use a manual test. Skycoat loads
[Skycoat Preview](Skycoat_Preview/Skycoat_Preview.toc) the first time you start one.
Live weather, setup and browsing settings work without it. If the first request
comes during combat, Skycoat starts the last requested preview after combat.
Type `/skycoat live` to cancel.

| Command | What it does |
| --- | --- |
| `/skycoat test dusk rain heavy` | Preview heavy rain at dusk. |
| `/skycoat test day fog heavy` | Preview dense fog in daylight. |
| `/skycoat sandstorm` | Play the sandstorm demo. |
| `/skycoat climate` | Check your local climate and shelter. |
| `/skycoat measure` | Inspect the live weather reading. Skycoat uses it automatically by default. |
| `/skycoat live` | Return to your character's weather. |
| `/skycoat help` | List commands in chat. |

See the [add-on guide](Skycoat/README.md#commands) for the full command reference.

</details>

## Optional integrations

<details>
<summary><strong>Addon Gazette</strong> · Read patch notes in WoW</summary>

With [Addon Gazette](https://github.com/simonjacknine/addongazette) enabled,
type `/gazette` and find **Skycoat** under **Interface**. Subscribe to see
unread updates in Daily News. German clients receive German notes and other
clients receive English notes.

</details>

Read the [English patch notes](CHANGELOG.md) or [German patch notes](CHANGELOG.de.md) on GitHub.

## Report a problem

[Open an issue](https://github.com/simonjacknine/skycoat/issues) and include
your WoW Forever build, Skycoat version, UI scale, affected frame and steps
to reproduce the problem. If you used a preview, include the command and seed.

Use `/skycoat doctor` to check loaded packages and active frames. Use `/skycoat doctor target` to see which layers are active, paused or blocked. Include the relevant output in your report.

To capture a frame, type `/skycoat inspect` outside combat, hover over the frame and press Enter. Review the selected JSON before sharing it.

Want weather on another frame? [Request a UI integration](https://github.com/simonjacknine/skycoat/issues/new?template=ui-integration.yml).

## Development

Before contributing, follow the [Git privacy and artwork checklist](docs/Contributing.md).

See [runtime reliability](docs/architecture/runtime-reliability.md) for the weather visibility matrix, installed tests and release evidence.

The [UI integration guide](docs/architecture/ui-integration-guide.md) covers frame inspection, shared presets, motion and material export and adapter tests.
Use [previews](dev/previews/) for renders and traces, [pipeline](dev/pipeline/) for texture checks and compression and [release](dev/release/) for packaging and publishing. Existing top-level preview and release commands still work.

<details>
<summary><strong>Run the tests and check the artwork</strong></summary>

Use Python 3.12, Node.js 24 and ImageMagick 7 to match the
[pull request checks](.github/workflows/checks.yml). The Lua 5.1 suite loads the
add-on from its TOC and exercises weather, storage, settings, layout bindings and playback.

```sh
python -m pip install 'lupa>=2.2,<3' 'Pillow>=11' 'jsonschema>=4.22,<5'
python dev/validate_references.py
python tests/reference_schemas.py
python tests/git_privacy.py
python tests/test_integration_inventory.py
python tests/release_readiness.py
python tests/run.py
node dev/pipeline/tga.mjs --check
node --test tests/assets/*.mjs
python dev/pipeline/audit_weather_assets.py
python tests/generic_flipbooks.py
python dev/proof_playerframe_snow.py
python dev/release/package_links.py
```

The weather exporters write [lossless RLE textures](docs/Palettenkomprimierung.md).
Run `node dev/pipeline/tga.mjs --write` after importing raw 32-bit weather TGAs. This
preserves the original dimensions, colors and alpha. The check above validates
the files on disk and their decoded pixels.

Add `--csv /tmp/skycoat-media.csv` to the media audit to export unregistered
files. Missing or unregistered media fail the check. Configure **Lua, Node and
weather assets** as a required status check for `main`.

For [in-game CPU comparisons](docs/effect-architecture.md#ingame-messen), measure
all loaded Skycoat modules with Addon Profiler. Keep the HUD, seed, weather and UI scale
the same across runs.

Start new UI integrations with [`RegisterIntegration` in API v1](docs/architecture/integration-api-v1.md).
Use [`RegisterTarget` and `RegisterProfile`](docs/effect-architecture.md) for explicit target and profile overrides.
Check the [artwork matrix](docs/Skycoat-Wetterpaletten-Matrix.md) and link new work to an active issue.
See the [asset inventory](docs/Effektbestand.md) for export dependencies.
See the [archive](docs/Archive.md) for early measurements and the [gallery](docs/art/Gallery.md) for motion studies.
[Historical renderer tests](tests/historical/README.md) require their original checkout.

</details>

<details>
<summary><strong>Build the ZIP and prepare a release</strong></summary>

### Release builds with Addon Gazette, BigWigs and CurseForge

The [build workflow](.github/workflows/provider-generate.yml) uses
[BigWigs](.pkgmeta) to package all five folders in `Skycoat.zip`. It pins the
packaged guides to the source commit and verifies the archive against the checkout.
Pushes to `main` and manual runs produce GitHub Actions artifacts. An approved release tag reuses the exact reviewed main ZIP. Only the GitHub release job can publish the draft and attached ZIP.

**One-time setup** for maintainers uses the same [Gazette generator](https://github.com/simonjacknine/addongazette/blob/main/docs/GENERATION.md)
as CI. Run these commands in a Python 3.12 virtual environment from this repository.

```sh
git clone https://github.com/simonjacknine/addongazette.git ../addongazette
export SKYCOAT_GAZETTE_DIR=../addongazette
git -C "$SKYCOAT_GAZETTE_DIR" checkout --detach f592def4ff6ef4ae81dc661616c2d2fd21907d62
python -m pip install -r "$SKYCOAT_GAZETTE_DIR/tests/requirements.txt"
```

**For each release**

1. Review the player-facing changes with the [Patch Notes Editor](https://github.com/simonjacknine/addongazette/blob/main/docs/PATCH_NOTES_EDITOR.md). Move the relevant entries from the unreleased sections into matching `## [X.Y.Z] - YYYY-MM-DD` sections in [English](CHANGELOG.md) and [German](CHANGELOG.de.md), newest first. Use `Added`, `Changed`, `Fixed` or `Important` and their German equivalents.
2. Set `## Version: X.Y.Z` in `Skycoat/Skycoat.toc`, `Skycoat_Palettes/Skycoat_Palettes.toc`, `Skycoat_Preview/Skycoat_Preview.toc`, `Skycoat_BetterBlizzFrames/Skycoat_BetterBlizzFrames.toc` and `Skycoat_FlareUI/Skycoat_FlareUI.toc`. With `SKYCOAT_GAZETTE_DIR` set, regenerate the provider and run the checks.

```sh
python dev/release/gazette.py update
python tests/gazette_workflow.py
python tests/run.py
```

3. Review both language previews and commit both changelogs, all five TOCs, `.gazette/Skycoat.json` and `Skycoat/GazetteProvider.lua` together.

Keep the [sequence ledger](.gazette/Skycoat.json) in Git. Its imported profiles,
translations, headlines and IDs 1–6 through 0.19.0 take precedence over their
Markdown summaries. Preserve existing entries and assign each new release the
next ID in publication order. The generated provider ships with the source so
direct installs work without a build step.

Local builds and CI include only the installed release in the provider.
CI reproduces the guarded v1 provider in staging. The Gazette BigWigs integration
checks both languages and the packaged provider, then extracts the tagged sections
for GitHub and CurseForge. Follow the [release guide](docs/Release.md) to review the candidate and create the public tag message. CurseForge uploads require a separate switch.

</details>
