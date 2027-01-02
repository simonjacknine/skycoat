"""Measure pinned FlareUI layouts offline through Skycoat's development probe."""
import argparse
from collections import Counter
from contextlib import chdir
import hashlib
import json
from pathlib import Path

from lupa.lua51 import LuaRuntime

import compare_flareui as tracker
from validate_references import unique_keys

ROOT = Path(__file__).resolve().parents[1]
REVISIONS = {
    "7.4.11": "a78b7b462aedfa2a05c96002c484225d6889a5f4",
    "7.4.12": "092214f47d0df50f4b4cfb807df4165cd9ff1c3b",
}
BASE = {
    "FlareUI.toc": "7db3610898f09f8b11d0b6aad552915e86defbb1518535a76fc9742f94a41988",
    "Modules/ActionBarsOwn.lua": "e241b677db61fd5be42ec80a9f30921cb5ff50fd836a22e0c4b3e59d3e6853d5",
    "Modules/Chat.lua": "5a75bab589d6e7d6e0498cead77e37ab4772ccf956267ed79e2926e91fe63860",
    "Modules/DataBar.lua": "5625cc1f51e3901a0bb4d91cc384ba37a127a9f5efa281fc0f62f443eadf3964",
    "Modules/MinimapBag.lua": "d5b2213737afd3d57dd9b634678de997753f63218601260748a99b0f329c4013",
    "Modules/Minimap.lua": "8253feeadef7a3b133a7d690d1e5d3a5de79302f80d8854784e900a4791e25cb",
    "Modules/ObjectiveTracker.lua": "c7cb4b58752fadf0942552e7ded37caa32043719346c529e358c245ad95b272e",
    "Modules/PadTracker.lua": "03c28fd3a1581907cca33eb50e9e89bd2dad6e258d1b6c16bb607afdb056a810",
    "Modules/UnitFrames.lua": "dc2b6a6b7aa7a7772a33bb20efdf8d084102f779bcc8efa221f4697aad985145",
    "Modules/UnitFramesDragon.lua": "765b3e4460d192cdb1baafd188b3b10f7fab57733002944762f77180ad0e27ca",
    "Modules/UnitFramesRing.lua": "edfdac04dbac30f4ac35c20005d9eca89da26200573d708a50168db42dc4feb3",
    "Modules/XPBar.lua": "63f2c3f98b6364e9d844e363c1e1d80d73564b2ee0687878c65e0ac56b05e2e6",
}
DIGESTS = {
    "7.4.11": BASE,
    "7.4.12": {
        **BASE,
        "FlareUI.toc": "802b56773508287c14d0e34fc794ef36d42fea94e5eccee34adf2d1504c5684a",
        "Modules/ActionBarsOwn.lua": "127307d93bf5c7ace5e08b3a7ef901434c0386ea6aed73e6d23c4555bb8fc90f",
        "Modules/DataBar.lua": "2571577c97583d27437670d985a7b28d4f7a27ade250c4573441b4d02544be89",
        "Modules/MinimapBag.lua": "e212a749539cc6d58188174aefa21073554a516c91a9c089aa7a700eba632036",
        "Modules/Minimap.lua": "ed43dc9e7d19e0d69ec1d1a291c002cf4336393dcfb02805ca25e548994a4ee7",
        "Modules/ObjectiveTracker.lua": "4e79b934651701efc7f9cae51a116ddca429b39fe1795028af6521f02d82e1ea",
        "Modules/UnitFrames.lua": "afcf71874180d5bfad4d0d84340113033a65c6aca348d04cd9c9f1a202d42df2",
        "Modules/XPBar.lua": "08117a71119ca8002688845326b250bf2b25bdf1bf443310eab8384e2c39c8a9",
    },
}
SCALES = (1, .75)
SCENARIOS = ("units", "bars", "map_chat", "tracker")
REQUIRED = {"player": {"health"}, "target": {"health"}, "focus": {"health"},
            "chat": set(), "minimap": {"map"}, "xp": {"left"},
            **{f"bar{i}": {"grid"} for i in range(1, 9)}}


def sources(folder):
    """Only provide reviewed bytes to Lua. Never run an external TOC or startup."""
    files = {}
    toc = hashlib.sha256((folder / "FlareUI.toc").read_bytes().replace(b"\r\n", b"\n")).hexdigest()
    version = next((v for v, pins in DIGESTS.items() if pins["FlareUI.toc"] == toc), None)
    if not version:
        raise ValueError("FlareUI.toc does not match a reviewed release")
    for path, digest in DIGESTS[version].items():
        if not path.endswith(".lua"):
            continue
        data = (folder / path).read_bytes().replace(b"\r\n", b"\n")
        if hashlib.sha256(data).hexdigest() != digest:
            raise ValueError(f"{path} differs from FlareUI {version} at {REVISIONS[version]}")
        files[path] = data.decode("utf-8")
    return version, files


def validate(data, sample, scale, version):
    if (data.get("build") != "0" or data.get("sample") != sample or version not in DIGESTS
            or data.get("version") != version
            or data.get("uiScale") != scale or type(data.get("gamepad")) is not bool):
        raise ValueError(f"Unexpected offline metadata for {sample}")
    if sample in ("expanded", "collapsed"):
        tracker.validate(data, sample)
    elif sample not in REQUIRED or not REQUIRED[sample].issubset(data):
        raise ValueError(f"Incomplete capture for {sample}")
    if not isinstance(data.get("root"), list) or data["root"][:2] != [0, 0]:
        raise ValueError(f"Missing local origin for {sample}")
    for key in data.keys() - tracker.METADATA - {"shape", "classification", "rankKind"}:
        rect = data[key]
        if (not isinstance(rect, list) or len(rect) != 5 or not all(map(tracker.numeric, rect))
                or min(rect[2:]) <= 0):
            raise ValueError(f"Invalid {sample} {key} bounds")


def check_unit(probe, parameters):
    sample = probe["sample"]
    rank = parameters.get("rankKind")
    if probe.get("rankKind") != rank:
        raise ValueError("Rank art differs from the simulated decorations")
    dragon = {k for k in probe if k.startswith("dragon")}
    if sample == "player":
        if rank or dragon or "boss" in probe or "classification" in probe:
            raise ValueError("Player cannot carry a target rank")
    elif probe.get("classification") != parameters.get("classification"):
        raise ValueError("Classification differs from the simulated unit")
    if parameters["style"] == "addon":
        expected = set()
        if rank:
            expected.update(("dragonTop", "dragonSegment", "dragonBottom"))
            expected.update(f"dragonRun{i+1}" for i in range(parameters.get("dragonTiles", 0)))
        if expected != dragon or "boss" in probe or "ring" in probe:
            raise ValueError("Unexpected Modern frame decoration")
    else:
        if dragon or ("boss" in probe) != bool(rank) or "ring" not in probe:
            raise ValueError("Unexpected circular frame decoration")
        x, y, w, h, _ = probe["ring"]
        if abs(w - h) > .001:
            raise ValueError("Non-circular ring")
        if "portrait" in probe:
            px, py, pw, ph, _ = probe["portrait"]
            if max(abs(pw - .9*w), abs(ph - .9*h), abs(px - x - .05*w), abs(py - y - .05*h)) > .001:
                raise ValueError("Portrait is displaced or stretched")


def check_variants(records):
    classes = {"normal": None, "rare": "Rare", "rareelite": "Rare", "elite": "Elite", "worldboss": "Boss"}
    expected = {(sample, style, rank, side) for sample in ("target", "focus")
                for style in ("addon", "flareui", "forever") for rank in classes for side in ("left", "right")}
    for sample, style, rank, side in sorted(expected):
        case = f"{style}-{rank}-{side}"
        row = records.get((sample, case))
        if not row:
            raise ValueError(f"Missing {sample} case {case}")
        params = row["parameters"]
        if (params.get("rankKind") != classes[rank] or params.get("classification") != rank
                or (classes[rank] and params.get("rankSide") != side.upper())):
            raise ValueError(f"Incorrect rank or side in {sample} {case}")
    shapes, top_rows = set(), set()
    for (sample, case), row in records.items():
        p, settings = row["probe"], row["parameters"]
        if sample in ("player", "target", "focus"):
            check_unit(p, settings)
            if settings.get("bossMob") and settings.get("rankKind") != "Boss":
                raise ValueError(f"Boss override lost at {case}")
            if settings.get("questObjective") and ("classIcon" in p or "questIcon" not in p):
                raise ValueError(f"Expected a quest marker instead of the star at {case}")
        elif sample == "minimap":
            circular = p["shape"] == "round"
            hidden, drawer = settings["topBarHidden"], settings["drawerEnabled"]
            visible = {"header": not hidden, "drawer": drawer, "tracking": True,
                       "calendar": not (hidden and drawer), "compass": circular,
                       "sundial": settings["sundialVisible"]}
            if not circular and p["version"] == "7.4.12":
                parts = frozenset(filter(None, settings["hideTop"].split(",")))
                if not parts <= {"zone", "clock", "tracking", "calendar"}:
                    raise ValueError(f"Unknown minimap control at {case}")
                visible.update(header=not {"zone", "clock"}.issubset(parts),
                               zone="zone" not in parts, clock="clock" not in parts,
                               tracking="tracking" not in parts, calendar="calendar" not in parts)
                for key in ("zone", "clock"):
                    if (key + "Width" in settings) != (key not in parts):
                        raise ValueError(f"Unexpected {key} visibility at {case}")
                if "zone" in parts and "clock" not in parts:
                    if settings.get("headerWidth") != settings["clockWidth"] + 6:
                        raise ValueError(f"Unexpected clock-only header width at {case}")
                top_rows.add((settings["squareBorder"], settings["squareHeader"], drawer, parts))
            for key, shown in visible.items():
                if (key in p) != shown:
                    raise ValueError(f"Unexpected {key} visibility at {case}")
            if circular:
                shapes.add((settings["rotation"], settings["headerUnderneath"]))
            else:
                shapes.add("art" if settings["squareHeader"] == "art" else settings["squareBorder"])
    borders = {"bronze", "thick", "thin", "none", "art", "shared"}
    if shapes != borders | {(r, h) for r in (False, True) for h in (False, True)}:
        raise ValueError("Missing minimap variants")
    if top_rows and len(top_rows) != len(borders) * 2 * 16:
        raise ValueError("Missing square minimap control combinations")


def check_pair(expanded, collapsed, settings):
    tracker.compare(expanded, collapsed, verbose=False)
    width = settings["width"]
    for row in (expanded, collapsed):
        if row["header"][:4] != [8, 3, width - 16, 27]:
            raise ValueError("Header fit changed")
        if ("foot" in row) != (settings["frameStyle"] == "flareui"):
            raise ValueError("Unexpected footer")
        if ("stripM" in row) != (settings["frameStyle"] != "custom"):
            raise ValueError("Unexpected strip")
        if row["padOpen"]:
            above = settings["anchor"] == "BOTTOM"
            expected = -24 if above else row["root"][3] + 4
            if row["hints"][1] != expected or {"autoAccept", "autoTurnIn"} & row.keys():
                raise ValueError("Controller hint or auto button conflict")
        count = settings["questCount"]
        height = count * (16 + (48 if row["sample"] == "expanded" else 0))
        height += (count - 1) * (2 + settings["questGap"])
        if row["root"][3] != 54 + min(height, settings["maxHeight"]):
            raise ValueError("Unexpected list cap or quest spacing")


def run_scale(files, scale, spans, version):
    lua = LuaRuntime()
    records = {}

    def capture(sample, case, parameters, raw):
        report = json.loads(raw, object_pairs_hook=unique_keys)
        validate(report, sample, scale, version)
        key = sample, case
        if key in records:
            raise ValueError(f"Duplicate capture {key}")
        records[key] = {"case": case, "parameters": dict(parameters.items()), "probe": report}

    def trace(path, first, last):
        spans.add((path, first, last))

    # Each host family starts without previously installed frames, watchers
    # or settings. Only the measurement pass below may append records.
    for family in ("units", "bars", "map_chat"):
        client = LuaRuntime()
        harness = client.eval("assert(loadfile('dev/flareui/run.lua'))")
        isolated = harness(client.table_from(files), scale, None, trace, version)
        client.eval(f"dofile('dev/flareui/verify_{family}.lua')")(isolated)

    sim = lua.eval("assert(loadfile('dev/flareui/run.lua'))")(lua.table_from(files), scale, capture, trace, version)
    for name in SCENARIOS:
        result = lua.eval(f"dofile('dev/flareui/{name}.lua')")(sim)
        if name == "tracker":
            visibility = result.split()
    if {s for s, _ in records} != REQUIRED.keys() | {"expanded", "collapsed"}:
        raise ValueError("Missing probe surface")
    check_variants(records)
    expanded = {case for sample, case in records if sample == "expanded"}
    collapsed = {case for sample, case in records if sample == "collapsed"}
    sweep = {f"{style}-{w}" for style in ("flareui", "blizzard", "custom") for w in range(180, 501)}
    if not sweep <= expanded or expanded != collapsed:
        raise ValueError("Missing tracker pair or slider step")
    for case in sorted(expanded):
        a, b = records["expanded", case], records["collapsed", case]
        check_pair(a["probe"], b["probe"], a["parameters"])
    return records, visibility


def check_scale(reference, rows, scale):
    if reference.keys() != rows.keys():
        raise ValueError("Surface coverage changed with UI scale")
    for key, row in rows.items():
        first, current = reference[key]["probe"], row["probe"]
        if first.keys() != current.keys() or any(first.get(k) != current.get(k) for k in ("shape", "classification", "rankKind")):
            raise ValueError(f"Visible regions changed at {key}")
        for field, rect in current.items():
            if isinstance(rect, list):
                base = first[field]
                if rect[:4] != base[:4] or abs(rect[4] - base[4] * scale) > .000001:
                    raise ValueError(f"Unexpected scaling at {key} {field}")


def measure(files, version):
    spans, records, checks = set(), [], []
    for scale in SCALES:
        rows, effects = run_scale(files, scale, spans, version)
        if scale == 1:
            reference = rows
        else:
            check_scale(reference, rows, scale)
        checks.append({"uiScale": scale, "trackerWeather": effects, "suppressedWhenBlocked": True,
                       "playback": ["tracker", "units", "minimap", "bars", "caps", "menu", "xp", "chat"],
                       "fixture": "Tracker callbacks, minimized header, plus and reopened list. "
                                  "Separate playback samples exercise the other HUD families."})
        records.extend(rows.values())
    counts = Counter(r["probe"]["sample"] for r in records)
    return {
        "evidence": "offline-simulation", "liveVerified": False, "approvedForArt": False,
        "flareUI": version, "source": f"https://github.com/malkkav/FlareUI/tree/{REVISIONS[version]}",
        "skycoat": "1.0.5 with development probe", "client": "Skycoat tests/client.lua, Lua 5.1",
        "screenPx": [1920, 1080], "scales": SCALES, "seed": 6257,
        "matchedScalePairs": len(reference), "sourceSHA256": DIGESTS[version],
        "rect": "[left, top, width, height, effectiveScale] in root UI units, positive down from top left",
        "notes": [
            "Each probe is the decoded /scflare result. Build 0 is reserved for simulations.",
            "Parameters include synthetic settings and additional derived boxes, not user settings.",
            "No pixel snapping, painting, combat, focus, event timing or neighbour clearance verification.",
            "Tracker uses synthetic quests, no zones, three short objectives per quest, title rows 16 and "
            "objectives 14 units high. Title box 72 x 16 and hint text width 160 are assumed.",
            "Tracker atlas size 300 x 40 from the native Studio reference. Transparent edges unknown.",
            "Rank artwork uses the FlareUI placement paths with simulated classifications and atlas sizes. Combo points and extra mana are excluded. Dragon rectangles include transparent texels.",
            "Round minimap uses a projected Forever container on a fixed preview canvas. Shared Media uses a synthetic border. Chat, XP and action bars use simulated inputs.",
            "Weather checks inspect playback state on the development integration. They do not prove visible pixels.",
        ],
        "sourceSpans": [{"file": p, "first": a, "last": b} for p, a, b in sorted(spans)],
        "checks": checks, "total": len(records), "counts": dict(counts), "trackerPairs": counts["expanded"],
        "records": records,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True, help="Local folder containing FlareUI.toc")
    parser.add_argument("--out", type=Path, required=True, help="New simulation JSON outside docs/art")
    args = parser.parse_args()
    try:
        if args.out.resolve().is_relative_to(ROOT / "docs/art"):
            raise ValueError("Keep simulated data outside live art references")
        version, files = sources(args.source)
        with chdir(ROOT):
            data = measure(files, version)
        encoded = json.dumps(data, sort_keys=True, allow_nan=False, separators=(",", ":"))
        with args.out.open("x", encoding="utf-8") as file:
            file.write(encoded + "\n")
        print(f'{data["total"]} reports, {data["trackerPairs"]} matched tracker pairs, {args.out}')
    except (OSError, ValueError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
