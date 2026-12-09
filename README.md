# Skycoat

Skycoat adds daylight, rain, snow, and sand to UI frames in WoW Forever. Extract the `Skycoat` folder into `Interface/AddOns`, then use `/skycoat options` to open settings, `/skycoat demo` to start the preview, or `/skycoat live` to return to live weather. [Addon guide and command reference](Skycoat/README.md)

## Development

Install the optional sibling folder `Skycoat_Benchmark/` alongside `Skycoat/` for development. Open **Settings → AddOns → Skycoat Benchmark → Open benchmark** or use `/skybench`. Choose **Visible snow** for a fresh heavy-snow scene with seed 1729 and a 10-second warm-up. Keep the Blizzard quest tracker visible for build comparisons. Choose **Current scene** to profile your own setup, including a disabled baseline. Select lightweight or detailed timing and a duration of 5–120 seconds.

The Results pane keeps the last 12 reports for the current UI session. The first line of each report includes the Skycoat build. Closing the window lets the test continue. Stop or disable the benchmark to end a run early and restore the scene. For a release, package only `Skycoat/`. The main addon runs independently. With the companion installed, the original `/skycoat benchmark` commands also work. [Effect architecture and benchmark guide](docs/effect-architecture.md) · [0.17.4 snow performance measurements](docs/schnee-performance-0.17.4.md)

The benchmark also reports Skycoat's net memory change for the selected interval and native CPU time when WoW script profiling is active. The local replay compares packaged builds under identical weather and pointer input. [0.17.10 performance measurements](docs/performance-0.17.10.md)

The Lua modules and TGA textures live in `Skycoat/`. The offline tests load the addon from its TOC file and run with Python and Lupa.

Skycoat uses separate simulation and animation clocks. Its 129-second seeded weather journey shows all effect families on the standard HUD. [Current update intervals](docs/effect-architecture.md) · [0.18.1 performance measurements](docs/performance-0.18.1.md)

```sh
python -m pip install lupa
python tests/run.py
```

The `dev/` scripts generate weather textures and previews. They use NumPy and Pillow. The video renderers also use Lupa, FFmpeg, and the DejaVu and Open Sans fonts. Save your own terrain image to `.cache/terrain.png` before rendering.

```sh
python -m pip install numpy Pillow lupa
python dev/make_weather_palettes.py --check
python dev/preview_art.py .cache/native
python dev/render_preview.py still
```

Set `SKYCOAT_ART` and `SKYCOAT_TERRAIN` to override the reference-art and terrain paths.
