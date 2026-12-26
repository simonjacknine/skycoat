# Skycoat

Skycoat adds weather to the native WoW Forever HUD and, optionally, [Next!](docs/effect-architecture.md#next-und-questtargets). It tracks rain, snow, ice, meltwater, sand, fog, and wind. Thunderstorms and lightning are preview effects. Install both `Skycoat/` and `Skycoat_Palettes/` in `Interface/AddOns` and open `/skycoat options`. Production HUD palettes are tracked in issue #5. Frames acquire weather when matching artwork is registered. [Addon guide](Skycoat/README.md) · [Artwork matrix](docs/Skycoat-Wetterpaletten-Matrix.md)

## Development

The Lua 5.1 suite loads the shipped addon from its TOC and exercises the weather clocks, storage, settings, layout bindings and playback. Historical contour-renderer tests can be run from their pinned checkout.

```sh
python -m pip install lupa Pillow
python tests/run.py
node dev/tga.mjs --check
node --test tests/*.mjs
python dev/proof_playerframe_snow.py
python dev/package_links.py
```

The weather exporters write [lossless RLE textures](docs/Palettenkomprimierung.md). Run `node dev/tga.mjs --write` after importing raw 32-bit weather TGAs. This keeps the original dimensions, colors and alpha. The check above validates the on-disk files and their decoded pixels.

Run `python dev/audit_weather_assets.py --csv /tmp/skycoat-media.csv` to check the addon manifests and export any unregistered media paths. Missing files and unregistered media fail the check. See the [asset inventory and export dependencies](docs/Effektbestand.md).

The [pull request check](.github/workflows/checks.yml) runs these checks and the media audit. Configure **Lua, Node and weather assets** as a required status check in the repository rules for main. During release builds, the packaged guides link to the exact source commit.

The [Next! integration workflow](.github/workflows/next-integration.yml) tests the adapter against Next! 1.9.17, 1.9.18 and the current Next! `main` branch. To reproduce a run, check out the corresponding revision of [Next!](https://github.com/simonjacknine/next) alongside Skycoat and run `python tests/next_integration.py ../next` from Skycoat.

For in-game CPU comparisons, measure both addon folders with an external tool such as Addon Profiler. Use the same HUD, seed, weather and UI scale across runs. [Test procedure](docs/effect-architecture.md#ingame-messen)

Use the public registration API to add artwork or a UI layout. The architecture guide lists layout IDs, reference sizes, tested Next! versions, phase definitions and event routing. The legacy contour previews and CPU replays require their original checkout. [Renderer architecture](docs/effect-architecture.md) · [Historical tests](tests/historical/README.md)

### Release builds with Addon Gazette, BigWigs and CurseForge

The [GitHub workflow](.github/workflows/provider-generate.yml) builds `Skycoat.zip` with [BigWigs](.pkgmeta) and verifies both addon folders against the checkout. Download the `Skycoat-<version>` artifact and extract the inner ZIP into `Interface/AddOns`. Pushes to `main` and manual runs only build artifacts. CurseForge uploads are off by default and require a new `vX.Y.Z` tag push. See the [first release and CurseForge setup guide](docs/Release.md) before enabling uploads. The workflow has read-only repository access and creates no GitHub release.

**One-time setup** for maintainers uses Python 3.12, Node.js 24 and the same [Gazette generator](https://github.com/simonjacknine/addongazette/blob/main/docs/GENERATION.md) as CI. Run in a Python virtual environment from this repository.

```sh
git clone https://github.com/simonjacknine/addongazette.git ../addongazette
export SKYCOAT_GAZETTE_DIR=../addongazette
git -C "$SKYCOAT_GAZETTE_DIR" checkout --detach f592def4ff6ef4ae81dc661616c2d2fd21907d62
python -m pip install -r "$SKYCOAT_GAZETTE_DIR/tests/requirements.txt"
```

**Prepare each release**

1. Move the relevant notes from `Unreleased` into matching `## [X.Y.Z] - YYYY-MM-DD` sections in [English](CHANGELOG.md) and [German](CHANGELOG.de.md), newest first. Use `Added`, `Changed`, `Fixed` or `Important` and their German equivalents. Set `## Version: X.Y.Z` in both `Skycoat/Skycoat.toc` and `Skycoat_Palettes/Skycoat_Palettes.toc`.
2. With `SKYCOAT_GAZETTE_DIR` set, regenerate the local provider and run the checks.

```sh
python dev/gazette.py update
python tests/gazette_workflow.py
python tests/run.py
```

3. Commit both changelogs, both TOCs, `.gazette/Skycoat.json` and `Skycoat/GazetteProvider.lua` together. Local builds and CI include only the installed release in the provider. The newer Gazette BigWigs integration validates both locales, checks the packaged provider and extracts only the tagged sections for CurseForge.

The [sequence ledger](.gazette/Skycoat.json) preserves the original profile, translations, headlines and IDs 1–6 through 0.19.0. Those imported records take precedence over their Markdown summaries. New releases receive the next ID in publication order. Keep the ledger in Git and never reinitialize it or edit old releases. The generated provider stays in the source tree so direct installs work. Skycoat retains its guarded registration and bounded queue. No Gazette installation is required to play.
