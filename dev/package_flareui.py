"""Build and smoke-test the complete local FlareUI candidate for a clean install."""
import argparse
from contextlib import chdir
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
FOLDERS = ("Skycoat", "Skycoat_Palettes", "Skycoat_BetterBlizzFrames", "Skycoat_Preview",
           "tests/addons/Skycoat_FlareUI")
CHECKS = ("engine/visibility_native", "engine/visibility_bars", "integrations/bbf/visibility_bbf",
          "integrations/flare_live", "integrations/flare_probe", "integrations/flare_tracker",
          "integrations/flare_anchors", "integrations/flare_bars", "integrations/flare_units",
          "integrations/flare_unit_contacts", "integrations/flare_surfaces", "integrations/flare_rebind",
          "ui/doctor", "ui/minimap_button")


def inventory():
    files = {"Skycoat/LICENSE": ROOT / "LICENSE"}
    tracked = subprocess.check_output(["git", "ls-files", "-z", "--", *FOLDERS], cwd=ROOT)
    for name in tracked.decode().rstrip("\0").split("\0"):
        source = ROOT / name
        if not source.is_file() or source.is_symlink():
            raise ValueError(f"Missing or invalid package file {name}")
        files[name.removeprefix("tests/addons/")] = source
    for folder in FOLDERS:
        addon = Path(folder).name
        if f"{addon}/{addon}.toc" not in files:
            raise ValueError(f"Missing tracked manifest for {addon}")
    return files


def verify(path, files):
    with TemporaryDirectory() as tmp, ZipFile(path) as archive:
        actual = set(archive.namelist())
        if len(archive.infolist()) != len(files) or actual != files.keys():
            diff = sorted(actual.symmetric_difference(files))
            raise ValueError(f"Archive differs from the full installation in {len(diff)} paths: {diff[:3]}")
        archive.extractall(tmp)
        for name, source in files.items():
            if (Path(tmp) / name).read_bytes() != source.read_bytes():
                raise ValueError(f"Installation differs at {name}")
        # Keep the mock client's tests/addons fallback outside the clean installation.
        shutil.copytree(ROOT / "tests", Path(tmp) / "tests", ignore=shutil.ignore_patterns("addons", "__pycache__"))
        shutil.copytree(ROOT / "dev/flareui", Path(tmp) / "dev/flareui")
        with chdir(tmp):
            for case in CHECKS:
                LuaRuntime().execute(f'dofile("tests/{case}.lua")')
                print(f"PASS clean install {case}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="New ZIP path outside the installation")
    args = parser.parse_args()
    files = inventory()
    with TemporaryDirectory() as work:
        path = Path(work) / "Skycoat.zip"
        with ZipFile(path, "w") as archive:
            for name, source in sorted(files.items()):
                entry = ZipInfo(name)
                entry.external_attr = 0o100644 << 16
                archive.writestr(entry, source.read_bytes(), compress_type=ZIP_DEFLATED, compresslevel=9)
        verify(path, files)
        with args.output.open("xb") as output, path.open("rb") as source:
            shutil.copyfileobj(source, output)
    print(f"Verified {len(files)} files in {len(FOLDERS)} add-ons. Saved {args.output}")


if __name__ == "__main__":
    main()
