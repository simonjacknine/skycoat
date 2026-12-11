# Skycoat

Skycoat plays prepared weather artwork on supported WoW Forever frames. It tracks rain, snow, ice, meltwater, sand, fog, wind and storms. Install `Skycoat/` in `Interface/AddOns` and open `/skycoat options`. Production HUD palettes are tracked in issue #5. Frames acquire weather when matching artwork is registered. [Addon guide](Skycoat/README.md) · [Artwork matrix](docs/Skycoat-Wetterpaletten-Matrix.md)

## Development

The Lua 5.1 suite loads the shipped addon from its TOC and exercises the weather clocks, storage, settings, layout bindings and playback. Historical contour-renderer tests can be run from their pinned checkout.

```sh
python -m pip install lupa
python tests/run.py
```

Install the optional sibling `Skycoat_Benchmark/` for measurements. Open `/skybench`, select **Test snow strip** to run a seeded visible sample, or **Current scene** to profile the active HUD. Results include callback time, client frame intervals and detailed counters. Native addon CPU is available when supported and enabled in the client. The benchmark artwork belongs to the companion. [Performance comparison and in-game protocol](docs/performance-0.19.0.md)

Use the public registration API to add artwork or a UI layout. The architecture guide lists layout IDs, reference sizes, supported addon versions, phase definitions and event routing. The legacy contour previews and CPU replays require their original checkout. [Renderer architecture](docs/effect-architecture.md) · [Historical tests](tests/historical/README.md)
