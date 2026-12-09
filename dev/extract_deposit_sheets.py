"""Extract the Skycoat reference sheets into registered, straight-alpha PNG stamps.

Use this before import_deposit_palette.py. Input files are PNGs or JPEGs named
for the layouts below. Supply --sheet NAME=PATH to use a differently named file.
Run with --help to see the names. Equally scaled copies of the 2048x1152 sheets
are supported. Only sequences represented by the supplied sheets are updated.

The optional catalog retains study rows and their original identifiers. The
overview is a composition reference. Some shaped frost, heap and wind studies
include illustrated supports or terrain. See ACTIVE_ROWS for the subset used
in game. A flattened sheet cannot uniquely determine its original alpha. The
matte estimates the local background and preserves both bright and blue ice.
"""

import argparse
from contextlib import ExitStack
from dataclasses import dataclass
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory

import numpy as np
from PIL import Image, ImageOps


@dataclass(frozen=True)
class Layout:
    """Cell centers and text-free artwork bands in the 2048x1152 source."""
    columns: int
    first_x: float
    step_x: float
    width: int
    bands: tuple
    names: tuple

    def box(self, row, col):
        center = self.first_x + col * self.step_x
        top, bottom = self.bands[row]
        return round(center - self.width / 2), top, round(center + self.width / 2), bottom


def regular_bands(first, step, height, count=10):
    return tuple((round(first + step * i), round(first + step * i + height))
                 for i in range(count))


def table(columns, left, right, bands, names, inset=4):
    step = (right - left) / columns
    return Layout(columns, left + step / 2, step, round(step - 2 * inset), bands, names)


STATE_BANDS = ((80, 183), (308, 411), (532, 642), (753, 858), (979, 1089))
STATES_A = ("rectangular-buildup", "rectangular-slide", "curved-slide", "fracture", "thaw")
STATES_B = ("windblown-drift", "hoarfrost", "glaze-and-crust", "avalanche", "impact")
WIND_DETAIL = (
    "51-whirling-powder-trail", "52-thin-drift-ridge",
    "53-wind-carved-snow-wedge", "54-cresting-snow-cornice",
    "55-feathery-wind-swept-shelf", "56-extended-blowing-snow-overhang",
    "57-blowing-spindrift-plumes", "58-wind-carved-snow-dune-edge",
    "59-peeling-snow-spray", "59b-extended-blizzard-snowdrift-accumulation",
)
LAYOUTS = {
    "flakes": Layout(8, 128, 256, 248, regular_bands(5, 287, 279, 4),
                     tuple(f"row-{i:02}" for i in range(1, 5))),
    "states-01-50": Layout(10, 124, 200, 184, STATE_BANDS, STATES_A),
    "states-51-100": Layout(10, 124, 200, 184, STATE_BANDS, STATES_B),
    "wind-detail": Layout(10, 124, 200, 184, STATE_BANDS, WIND_DETAIL),
    "heaps": table(10, 8, 2040, regular_bands(8, 114, 106),
                   ("natural-mound", "buried-log", "boulder", "dune", "bush",
                    "corner", "rough-slush", "overhang", "multi-mound", "avalanche")),
    "icicles": Layout(10, 498, 149, 140, regular_bands(50, 110.5, 97),
                      ("straight-needles", "spiral", "bulbous", "forked", "bent",
                       "fringe", "thick", "droplet-tip", "stacked", "cluster")),
    "shaped-frost": table(10, 344, 2034, regular_bands(19, 112, 106),
                          ("inner-corner", "edge-needles", "ledge-branching", "outer-corner",
                           "feathered-seam", "outer-arc", "concave-arc", "radial-rosette",
                           "crown", "spiral")),
    "mist": table(5, 425, 2010, regular_bands(50, 109, 102),
                  ("whirl", "fog", "plume", "wind", "ring", "cascade", "sparkle",
                   "tendril", "surge", "eddies")),
    "wind": table(10, 255, 2025, regular_bands(57, 109, 103),
                  ("linear", "gust", "wave", "blizzard", "ribbon", "orbital",
                   "crescent", "ring", "curved-ribbon", "curved-spiral")),
}
SHEET_NAMES = ("overview", *LAYOUTS)

# Source row and inclusive stage numbers are one-based. Study-only rows stay in
# the catalog. The first two natural-mound stages have the printed row title.
# The shaped frost sheet features blue geometric supports. The unobstructed
# hoarfrost sequence serves both the cold deposit and the rim effect.
ACTIVE_ROWS = {
    "states-01-50": ((1, 1, 10, "snow"), (2, 1, 10, "slide"), (3, 1, 10, "arcSlide"),
                     (4, 1, 10, "fracture"), (5, 1, 10, "thaw")),
    "states-51-100": ((1, 1, 10, "drift"), (2, 1, 10, "cold"), (2, 1, 10, "rimFrost"),
                      (3, 1, 7, "glaze")),
    "heaps": ((1, 3, 10, "heap"),),
    "icicles": ((1, 1, 10, "icicle"),),
    "mist": ((2, 1, 5, "mist"),),
    "wind": ((1, 1, 10, "wind"),),
}


def active_paths(sheet, row, col):
    if sheet == "flakes":
        return [Path("flake", f"{row * 8 + col + 1:02}.png")]
    result = []
    for source_row, first, last, name in ACTIVE_ROWS.get(sheet, ()):
        if source_row == row + 1 and first <= col + 1 <= last:
            result.append(Path(name, f"{col + 2 - first:02}.png"))
    return result


def catalog_path(sheet, row, col):
    layout = LAYOUTS[sheet]
    if sheet == "wind-detail":
        group = row * 2 + col // 5
        return Path(sheet, layout.names[group], f"{col % 5 + 1:02}.png")
    index = col + 1
    if sheet in ("states-01-50", "states-51-100", "flakes"):
        index += row * layout.columns
    if sheet == "states-51-100":
        index += 50
    name = layout.names[row]
    if sheet != "flakes":
        name = f"{row + 1:02}-{name}"
    return Path(sheet, name, f"{index:02}.png")


def local_background(rgb):
    """Fit a color plane to perimeter pixels, rejecting snow-covered edges."""
    height, width = rgb.shape[:2]
    y, x = np.mgrid[-1:1:complex(height), -1:1:complex(width)]
    design = np.stack((np.ones_like(x), x, y), axis=-1).astype(np.float32)
    border = np.zeros((height, width), dtype=bool)
    band = max(1, min(5, min(height, width) // 12))
    border[:band] = border[-band:] = True
    border[:, :band] = border[:, -band:] = True
    coords, sample = design[border], rgb[border]
    # The gray paper is comparatively neutral. Exclude blue ink first and
    # estimate paper brightness on the darker side of the remaining population.
    chroma = sample.max(axis=1) - sample.min(axis=1)
    neutral = chroma <= max(18, np.percentile(chroma, 30) + 10)
    lightness = sample.mean(axis=1)
    center = np.percentile(lightness[neutral], 35)
    spread = np.percentile(np.abs(lightness[neutral] - center), 40)
    keep = neutral & (np.abs(lightness - center) <= max(12, 3 * spread))
    if keep.sum() < 4:
        keep = neutral

    for _ in range(3):
        coeff = np.linalg.lstsq(coords[keep], sample[keep], rcond=None)[0]
        errors = np.abs(sample - coords @ coeff).max(axis=1)
        typical = np.median(errors[keep])
        mad = np.median(np.abs(errors[keep] - typical))
        refined = errors <= max(5, typical + 4 * mad)
        if refined.sum() < 4 or np.array_equal(refined, keep):
            break
        keep = refined
    return np.clip(design @ coeff, 0, 255), border, keep


def lift_matte(cell):
    source = np.asarray(cell)
    if np.mean(source[:, :, 3] == 0) > .05:
        return cell.copy()
    rgb = source[:, :, :3].astype(np.float32)
    paper, border, keep = local_background(rgb)
    delta = rgb - paper
    r, g, b = np.moveaxis(delta, 2, 0)
    # A saturated blue crystal can be darker than the paper. White snow can
    # have little chroma. Test both components against local paper variation.
    signal = np.maximum(.2 * r + .4 * g + .4 * b, .85 * (b - r))
    noise = signal[border][keep]
    median = np.median(noise)
    deviation = 1.4826 * np.median(np.abs(noise - median))
    floor = max(2, median + 3.8 * deviation)
    gate = np.clip((signal - floor) / max(3, 1.5 * deviation), 0, 1)
    fall = -delta / np.maximum(paper, 1)
    rise = delta / np.maximum(255 - paper, 1)
    # Smallest physically feasible opacity for the observed RGB difference.
    # Recover unassociated foreground RGB so the original gray does not halo.
    opacity = np.clip(np.maximum(fall, rise).max(axis=2), 0, 1)
    foreground = paper + delta / np.maximum(opacity[:, :, None], 1 / 255)
    alpha = np.rint(255 * opacity * gate).astype(np.uint8)
    alpha[alpha < 4] = 0
    rgba = np.empty_like(source)
    rgba[:, :, :3] = np.clip(np.rint(foreground), 0, 255).astype(np.uint8)
    rgba[:, :, :3][alpha == 0] = 0
    rgba[:, :, 3] = alpha
    return Image.fromarray(rgba)


def extract_sheet(path, sheet, active, catalog):
    layout = LAYOUTS[sheet]
    count = 0
    with Image.open(path) as source:
        page = ImageOps.exif_transpose(source).convert("RGBA")
    sx, sy = page.width / 2048, page.height / 1152
    if abs(sx / sy - 1) > .025:
        raise ValueError(f"{path}: expected the complete 16:9 {sheet} reference sheet")
    for row, (top, bottom) in enumerate(layout.bands):
        # Translate the same scaled window between cells. Independently rounding
        # both boundaries would vary canvas size on scaled copies of the sheet.
        width, height = max(1, round(layout.width * sx)), max(1, round((bottom - top) * sy))
        for col in range(layout.columns):
            destinations = [active / dest for dest in active_paths(sheet, row, col)]
            if not destinations and not catalog:
                continue
            left = round(layout.box(row, col)[0] * sx)
            y = round(top * sy)
            frame = lift_matte(page.crop((left, y, left + width, y + height)))
            if destinations and frame.getchannel("A").getextrema() in ((0, 0), (255, 255)):
                raise ValueError(f"{path}: check artwork at row {row + 1}, column {col + 1}; "
                                 "the selected frame has no usable matte")
            count += len(destinations)
            if catalog:
                destinations.append(catalog / catalog_path(sheet, row, col))
            for dest in destinations:
                dest.parent.mkdir(parents=True, exist_ok=True)
                frame.save(dest)
    return count


def sheet_inputs(directory, overrides):
    if not directory.is_dir():
        raise ValueError(f"{directory} is not a sheet directory")
    result = dict(overrides)
    for name in SHEET_NAMES:
        if name in result:
            continue
        matches = [p for p in directory.iterdir() if p.is_file() and p.stem.lower() == name
                   and p.suffix.lower() in (".png", ".jpg", ".jpeg")]
        if len(matches) > 1:
            raise ValueError(f"multiple files for {name}: select one using --sheet {name}=PATH")
        if matches:
            result[name] = matches[0]
    if not result:
        raise ValueError("no named sheets found; use --help for sheet names or --sheet NAME=PATH")
    for name, path in result.items():
        if name not in SHEET_NAMES or path.suffix.lower() not in (".png", ".jpg", ".jpeg"):
            raise ValueError(f"expected a known sheet and PNG/JPEG path, got {name}={path}")
        if not path.is_file():
            raise ValueError(f"sheet file missing: {path}")
    return result


def publish(staging, destination):
    for path in sorted(staging.rglob("*")):
        if path.is_file():
            target = destination / path.relative_to(staging)
            target.parent.mkdir(parents=True, exist_ok=True)
            path.replace(target)


def extract(sources, output, catalog=None):
    if catalog and (catalog.resolve() == output.resolve() or catalog.resolve() in output.resolve().parents
                    or output.resolve() in catalog.resolve().parents):
        raise ValueError("use separate directories for the active pack and study catalog")
    if not catalog and not any(name in sources for name in (*ACTIVE_ROWS, "flakes")):
        raise ValueError("these sheets contain reference studies; supply --catalog to export them")
    output.parent.mkdir(parents=True, exist_ok=True)
    count = 0
    with ExitStack() as stack:
        active_stage = Path(stack.enter_context(TemporaryDirectory(dir=output.parent)))
        catalog_stage = None
        if catalog:
            catalog.parent.mkdir(parents=True, exist_ok=True)
            catalog_stage = Path(stack.enter_context(TemporaryDirectory(dir=catalog.parent)))
        for sheet in SHEET_NAMES:
            if sheet not in sources:
                continue
            if sheet == "overview":
                if catalog_stage:
                    path = sources[sheet]
                    shutil.copyfile(path, catalog_stage / ("overview" + path.suffix.lower()))
            else:
                count += extract_sheet(sources[sheet], sheet, active_stage, catalog_stage)
        # Keep unrelated or manually curated sequences. Replace obsolete numbered
        # frames only for an active sequence that the current inputs regenerated.
        sequences = {d.name: {p.name for p in d.iterdir()} for d in active_stage.iterdir()}
        publish(active_stage, output)
        for name, wanted in sequences.items():
            for old in (output / name).glob("*.png"):
                if old.stem.isascii() and old.stem.isdigit() and old.name not in wanted:
                    old.unlink()
        if catalog_stage:
            publish(catalog_stage, catalog)
    return count


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("source", type=Path, help="directory with the named source sheets")
    parser.add_argument("output", type=Path, help="destination for renderer sequence directories")
    parser.add_argument("--sheet", action="append", default=[], metavar="NAME=PATH",
                        help="override a source file; names: " + ", ".join(SHEET_NAMES))
    parser.add_argument("--catalog", type=Path, help="separate directory for all study rows and the overview")
    args = parser.parse_args()
    try:
        overrides = {}
        for value in args.sheet:
            name, sep, path = value.partition("=")
            if not sep or name in overrides or not path:
                raise ValueError(f"expected a unique NAME=PATH for --sheet, got {value}")
            overrides[name] = Path(path)
        sources = sheet_inputs(args.source, overrides)
        count = extract(sources, args.output, args.catalog)
    except (ValueError, OSError) as exc:
        parser.exit(1, f"{exc}\n")
    print(f"Extracted {count} active frames from {len(sources)} supplied sheet(s) into {args.output}")
    if args.catalog:
        print(f"Study catalog: {args.catalog}")


if __name__ == "__main__":
    main()
