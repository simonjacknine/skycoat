"""Compare two private /scflare reports without inferring painted pixels."""
import argparse
import json
import math
from pathlib import Path
import re

from validate_references import finite_float, unique_keys

MIN_VERSION = (7, 4, 11)
VERSION = re.compile(r"[vV]?([0-9]+)\.([0-9]+)\.([0-9]+)(?:([+-])[0-9A-Za-z][0-9A-Za-z._-]*)?")
REQUIRED = {"root", "header", "list", "title", "minimize"}
STRIPS = {"stripL", "stripM", "stripR"}
OPTIONAL = STRIPS | {"foot", "hints", "zone", "sort", "autoAccept", "autoTurnIn"}
METADATA = {"sample", "build", "version", "gamepad", "padOpen", "uiScale"}


def supported_version(value):
    match = VERSION.fullmatch(value) if isinstance(value, str) else None
    if not match:
        return False
    release = tuple(map(int, match.group(1, 2, 3)))
    return release > MIN_VERSION or (release == MIN_VERSION and match[4] != "-")


def numeric(value):
    return type(value) in (int, float) and math.isfinite(value)


def read(path, sample):
    data = json.loads(path.read_text(encoding="utf-8-sig"), object_pairs_hook=unique_keys,
                      parse_float=finite_float, parse_constant=finite_float)
    return validate(data, sample)


def validate(data, sample):
    if not isinstance(data, dict) or data.get("sample") != sample:
        raise ValueError(f"Expected a {sample} report")
    if not (REQUIRED | METADATA <= data.keys() <= REQUIRED | METADATA | OPTIONAL):
        raise ValueError(f"{sample} report has missing or unexpected fields")
    if (not supported_version(data["version"]) or not isinstance(data["build"], str) or not data["build"].isdigit()
            or not numeric(data["uiScale"]) or data["uiScale"] <= 0
            or any(type(data[k]) is not bool for k in ("gamepad", "padOpen"))):
        raise ValueError(f"Unsupported {sample} metadata")
    if (STRIPS.intersection(data) or "foot" in data) and not STRIPS.issubset(data):
        raise ValueError("Incomplete header strip")
    for key in data.keys() - METADATA:
        rect = data[key]
        if (not isinstance(rect, list) or len(rect) != 5 or not all(map(numeric, rect))
                or min(rect[2:]) <= 0):
            raise ValueError(f"Invalid {sample} {key} bounds")
    # The open scroll area fills the holder between the 30+10
    # unit title band and the 14 unit lower margin. Check both axes.
    left, top, width, height, _ = data["list"]
    w, h = data["root"][2:4]
    if max(abs(left), abs(top - 40), abs(width - w), abs(h - height - top - 14)) > .01:
        raise ValueError(f"{sample} list does not fit the open tracker")
    return data


def compare(expanded, collapsed, *, verbose=True):
    if expanded.keys() != collapsed.keys():
        raise ValueError("Visible controls or strips differ")
    for key in METADATA - {"sample"}:
        if expanded[key] != collapsed[key]:
            raise ValueError(f"Capture settings differ at {key}")
    for key in sorted(expanded.keys() - METADATA):
        a, b = expanded[key], collapsed[key]
        for axis, (x, y) in enumerate(zip(a, b)):
            if axis == 3 and key in ("root", "list"):
                continue  # Both may stay capped, even after quests collapse.
            if axis == 1 and (key == "foot" or (key == "hints" and x > 0 and y > 0)):
                x -= expanded["root"][3]
                y -= collapsed["root"][3]
            if abs(x - y) > (.0001 if axis == 4 else .01):
                raise ValueError(f"{key} geometry differs. Review the pair as separate variants.")
    if not verbose:
        return
    width, height = expanded["header"][2:4]
    print(f'Holder height {expanded["root"][3]:g} -> {collapsed["root"][3]:g} UI units')
    print(f"Matched header {width:g} x {height:g}. Check painted edges and motion clearance in game.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("expanded", type=Path)
    parser.add_argument("collapsed", type=Path)
    args = parser.parse_args()
    try:
        compare(read(args.expanded, "expanded"), read(args.collapsed, "collapsed"))
    except (OSError, ValueError, OverflowError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
