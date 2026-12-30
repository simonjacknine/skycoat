"""Compare a test build ZIP with the working copy, optionally including Minimap and TargetFrame."""
import argparse
from pathlib import Path
import os
from statistics import median
import tempfile
from zipfile import ZipFile

from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("baseline", type=Path)
parser.add_argument("--with-minimap", action="store_true")
parser.add_argument("--with-target", action="store_true")
args = parser.parse_args()
script = (root / "dev/replay_playerframe.lua").read_text()
with tempfile.TemporaryDirectory() as old:
    with ZipFile(args.baseline) as archive:
        for name in archive.namelist():
            if name.startswith(("Skycoat/", "Skycoat_Palettes/", "Skycoat_Preview/", "Skycoat_BetterBlizzFrames/")):
                archive.extract(name, old)
    (Path(old) / "tests").symlink_to(root / "tests", target_is_directory=True)
    for scene in ("snow", "frozen", "hidden"):
        values = {old: [], root: []}
        for run in range(7):
            for folder in ((old, root) if run % 2 == 0 else (root, old)):
                os.chdir(folder)
                values[folder].append(LuaRuntime().execute(script, scene, args.with_minimap, args.with_target))
                os.chdir(root)
        for folder, samples in values.items():
            mean, p95, geo, texture, uv, visible, size = map(median, zip(*samples))
            print(scene, "before" if folder == old else "after",
                  f"{mean:.2f} µs, P95 {p95:.1f} µs, geometry {geo}, texture {texture}, UV {uv}, "
                  f"{visible} visible, {size / 1048576:.3f} MiB in final pose")
