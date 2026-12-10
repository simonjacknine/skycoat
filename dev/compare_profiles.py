"""Replay heavy snow on one header-sized surface at two UI scales (Lua 5.1, Lupa, Pillow).

The baseline is extracted from this repository. Independent timing and counting
passes compare steady state with the interval beginning at the clear-weather command.
"""
import argparse
from contextlib import chdir
from functools import lru_cache
from io import BytesIO
from math import ceil, degrees
from pathlib import Path
from statistics import mean, median
import subprocess
from tempfile import TemporaryDirectory
from time import perf_counter
from zipfile import ZipFile

from lupa.lua51 import LuaRuntime
from PIL import Image, ImageStat

ROOT = Path(__file__).resolve().parents[1]
BASELINE = "02fd794"
REPLAY = Path(__file__).with_suffix(".lua").read_text()


@lru_cache(maxsize=256)
def source_image(media, path):
    with Image.open(media / f"{path}.tga") as texture:
        return texture.convert("RGBA")


def snow_layers(rows, media, scale):
    # The 512 × 32 local-unit strip covers the exposed upper edge. Discard
    # masked interior lighting and other materials from the strength comparison.
    target_size = (round(512 * scale), round(32 * scale))
    scale *= 4  # retain subpixel coverage of small flakes at both UI scales
    size = (round(512 * scale), round(32 * scale))
    bank, flakes = Image.new("RGBA", size), Image.new("RGBA", size)
    for row in sorted(rows.values(), key=lambda r: r[15]):
        path, x, y, w, h, angle, alpha, red, green, blue, u1, u2, v1, v2 = (row[i] for i in range(1,15))
        art = source_image(media, path)
        box = (min(u1,u2) * art.width, min(v1,v2) * art.height,
               max(u1,u2) * art.width, max(v1,v2) * art.height)
        art = art.resize((max(1, round(w * scale)), max(1, round(h * scale))), Image.Resampling.BILINEAR, box=box)
        if u1 > u2:
            art = art.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        if v1 > v2:
            art = art.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
        if angle:
            art = art.rotate(degrees(angle), Image.Resampling.BILINEAR, expand=True)
        art = Image.merge("RGBA", tuple(c.point(lambda value: value * k) for c,k in zip(art.split(), (red,green,blue,alpha))))
        layer = flakes if "Flake" in path or "Snowfall" in path else bank
        layer.alpha_composite(art, (round(size[0]/2 + x*scale - art.width/2),
                                    round(size[1] - y*scale - art.height/2)))
    return tuple(layer.resize(target_size, Image.Resampling.BOX) for layer in (bank, flakes))


def replay(checkout, prepared, scale, transition, seconds, count=False, export=None):
    media = checkout / ("Skycoat_Benchmark" if prepared else "Skycoat") / "Media"
    with chdir(checkout):
        vm = LuaRuntime(unpack_returned_tuples=True)
        env = vm.globals()
        env.prepared, env.uiScale, env.transition = prepared, scale, transition
        env.fixtureRoot, env.numFrames, env.countPass = str(ROOT), seconds * 60, count
        env.wallTime = perf_counter

        def render_sample(index, rows):
            bank, flakes = snow_layers(rows, media, scale)
            if export:
                # Snapshot the first, middle and last steady deposits, plus one
                # short sequence of actual flake poses midway through the run.
                deposits = {1: 1, 301: 2, 597: 3}
                if index in deposits:
                    bank.save(export / f"OverBank{deposits[index]}.tga")
                if 301 <= index < 333:
                    flakes.save(export / f"Snowfall{1 + (index-301)//4}.tga")
            bank.alpha_composite(flakes)
            return ImageStat.Stat(bank.getchannel("A")).sum[0] / 255

        env.renderSample = render_sample
        cpu, wall, counters, strength, regions = vm.execute(REPLAY)
        frame_cpu, frame_wall = list(cpu.values()), sorted(wall.values())
        return (mean(frame_cpu), frame_wall[ceil(.95 * len(frame_wall)) - 1], max(frame_wall),
                *[counters[k] for k in ("geometry", "visibility", "writes", "assignments")], strength, regions)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", default=BASELINE, help="git revision of the procedural renderer")
    parser.add_argument("--seconds", type=int, default=10)
    parser.add_argument("--runs", type=int, default=5)
    parser.add_argument("--export-strip", type=Path, help="write the 1× benchmark strip textures from the baseline to a directory")
    args = parser.parse_args()
    if min(args.runs, args.seconds) < 1:
        parser.error("seconds and runs must be positive")
    with TemporaryDirectory() as tmp:
        commit = subprocess.check_output(["git", "rev-parse", "--verify", f"{args.baseline}^{{commit}}"], cwd=ROOT, text=True).strip()
        archive = subprocess.check_output(["git", "archive", "--format=zip", commit, "Skycoat"], cwd=ROOT)
        before = Path(tmp)
        with ZipFile(BytesIO(archive)) as files:
            files.extractall(before)
        if args.export_strip:
            directory = args.export_strip.resolve()
            directory.mkdir(parents=True, exist_ok=True)
            replay(before, False, 1, False, 10, count=True, export=directory)
            return
        print(f"# baseline {commit}, fixed seed 1729, 60 FPS, 10 s warm-up, {args.seconds} s/window, median of {args.runs} runs")
        print("scale,scene,renderer,mean_cpu_ms,wall_p95_ms,wall_max_ms,geometry_calls,visibility_calls,ui_writes,texture_assignments,visible_snow_alpha_px2,mean_regions")
        for scale in (.75, 1.0):
            for transition in (False, True):
                roots = (before, ROOT)
                timings = {path: [] for path in roots}
                for i in range(args.runs):
                    for path in (roots if i % 2 == 0 else reversed(roots)):
                        timings[path].append(replay(path, path == ROOT, scale, transition, args.seconds)[:3])
                for path in roots:
                    counts = replay(path, path == ROOT, scale, transition, args.seconds, count=True)[3:]
                    avg, p95, peak = map(median, zip(*timings[path]))
                    geometry, visibility, writes, assignments, strength, regions = counts
                    print(f"{scale},{'snow-to-clear' if transition else 'snow'},{'prepared' if path == ROOT else 'contour'},"
                          f"{avg:.5f},{p95:.5f},{peak:.5f},{geometry},{visibility},{writes},{assignments},{strength:.2f},{regions:.2f}", flush=True)


if __name__ == "__main__":
    main()
