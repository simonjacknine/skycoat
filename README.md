# Skycoat

Skycoat adds daylight, rain, snow, and sand to UI frames in WoW Forever. Extract the `Skycoat` folder into `Interface/AddOns`, then use `/skycoat options` to open settings, `/skycoat demo` to start the preview, or `/skycoat live` to return to live weather. [Addon guide and command reference](Skycoat/README.md)

## Development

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

### Frost, snow and thaw palettes

The bundled pack contains 126 precomputed stages and variants in 14 sequences, plus 37 centered versions for the masked minimap and tracker surfaces. Its artwork was adapted from the visual winter references using two newly illustrated sheets. The intermediate frames were prepared offline. The game loads BC3-compressed BLP2 textures with mipmaps. The current pack occupies about 1.12 MiB before ZIP compression.

| Sequence | Rendered effect |
| --- | --- |
| `cold`, `rimFrost` | Frost growing on the surface and around a rim |
| `snow`, `drift`, `heap` | Accumulation on a ledge, a cornice and a receiving pocket |
| `fracture`, `slide`, `arcSlide` | A loaded bank cracking and a detached clump progressing along a straight or curved edge |
| `icicle`, `glaze` | A straight pendant growing or falling, and standing droplets freezing |
| `thaw` | The wet cap thinning to slush and meltwater |
| `flake`, `mist`, `wind` | Seeded flake shapes, cold mist and wind-driven powder |

Deposits advance with the simulation's local mass. The thaw sequence starts with a wet cap and progresses as the remaining mass decreases. A stable stage keeps the texture already bound to the pooled sprite. The weather driver also supplies the timing for slides and wind. Reduced motion keeps deposits visible and suppresses moving gusts and sliding debris.

The renderer measures the left and right flanks, upper bends and lower returns when the frame layout changes. Bare flanks collect frost. Snow wraps around the available corners and hangs beneath the lower lip. Each upper bend shares its flank's snow load, thaw stage and brush response. Released snow falls vertically. On the native unit frames and main action bar, the frame artwork masks the inward fold. External layouts use their declared rail and arc segments, including any gaps.

To import the original reference sheets, use the canonical names printed by `--help` or map individual files with `--sheet NAME=PATH`. The extractor uses the cell layout to exclude captions, estimates alpha from the paper background and keeps the stages registered to a common canvas. The optional study catalog preserves the additional effect variants and original numbering.

```sh
python dev/extract_deposit_sheets.py /path/to/sheets .cache/winter-stamps --catalog .cache/winter-studies
python dev/import_deposit_palette.py .cache/winter-stamps
python -m unittest discover -s tests -p 'test_*.py'
python tests/run.py
```

For hand-cut artwork, start with the second command. Supply transparent PNGs with consecutive numbers starting at `01.png` in each sequence directory. The pack requires `cold/`, `snow/` and `thaw/`. The remaining sequences are optional. The importer generates `Skycoat/Media/Palette/` and `Skycoat/PaletteMedia.lua`, including brush masks sampled from the packed textures. It fits BC3 colors using visible texels so near-transparent color fringes cannot tint opaque snow.
