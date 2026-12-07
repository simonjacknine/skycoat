# Skycoat

Skycoat adds daylight, rain, snow, and sand to UI frames in WoW Forever. Extract the `Skycoat` folder into `Interface/AddOns`, then use `/skycoat options` to open settings, `/skycoat demo` to start the preview, or `/skycoat live` to return to live weather. [Addon guide and command reference](Skycoat/README.md)

## Development

Use `/skycoat benchmark` to measure a scene in WoW Forever. See the [effect architecture and benchmark guide](docs/effect-architecture.md) for the comparison procedure.

The Lua modules and TGA textures live in `Skycoat/`. The offline tests load the addon from its TOC file and run with Python and Lupa.

```sh
python -m pip install lupa
python tests/run.py
```

The `dev/` scripts generate weather textures and previews. They use NumPy and Pillow. The video renderers also use Lupa, FFmpeg, and the DejaVu and Open Sans fonts. Save your own terrain image to `.cache/terrain.png` before rendering.

```sh
python -m pip install numpy Pillow lupa
python dev/preview_art.py .cache/native
python dev/render_preview.py still
```

Set `SKYCOAT_ART` and `SKYCOAT_TERRAIN` to override the reference-art and terrain paths.
