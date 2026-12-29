"""Run shipped-addon tests in isolated Lua 5.1 runtimes."""
import argparse
import os
from pathlib import Path
import sys

from lupa.lua51 import LuaRuntime


def contract_cases():
    # Every optional integration package, including development add-ons,
    # needs a descriptor. Losing a fixture must not silently reduce coverage.
    packages = {toc.parent.name for toc in Path(".").glob("Skycoat_*/*.toc")}
    # Built-in artwork and preview tools do not register an external UI.
    packages.difference_update({"Skycoat_Palettes", "Skycoat_Preview"})
    packages.update(toc.parent.name for toc in Path("tests/addons").glob("*/*.toc"))
    contracts = Path("tests/contracts")
    fixtures = {
        path.stem.removesuffix("_fixture"): path
        for path in contracts.glob("*_fixture.lua")
    }
    if not packages or packages != fixtures.keys():
        sys.exit(f"Integration coverage mismatch. Missing fixtures: {sorted(packages - fixtures.keys())}, "
                 f"missing packages: {sorted(fixtures.keys() - packages)}")
    for package, path in sorted(fixtures.items()):
        for order in ("absent", "early", "late"):
            yield f"{package} ({order})", contracts / "integration_compliance.lua", (path.as_posix(), order)


def unit_cases():
    # Keep new suites discoverable. Support files and add-on entry points
    # run only through their callers, never in an empty Lua environment.
    root = Path("tests")
    support = {"addons", "contracts", "fixtures", "helpers", "historical"}
    for path in sorted(root.rglob("*.lua")):
        if path.relative_to(root).parts[0] in support or path == root / "client.lua":
            continue
        if not path.stem.endswith("_fixture"):
            yield path.as_posix(), path, ()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--suite", choices=("all", "unit", "contracts"), default="all")
    args = parser.parse_args()
    os.chdir(Path(__file__).resolve().parents[1])
    cases = []
    if args.suite != "unit":
        cases.extend(contract_cases())
    if args.suite != "contracts":
        units = list(unit_cases())
        if not units:
            sys.exit("No Lua unit tests discovered")
        cases.extend(units)
    failures = []
    for label, path, params in cases:
        try:
            program = LuaRuntime().eval("assert(loadfile(...))", path.as_posix())
            result = program(*params)
            if params and result is not True:
                raise RuntimeError("Integration contract did not run to completion")
        except Exception as error:
            failures.append(label)
            print(f"FAIL {label}\n{error}", file=sys.stderr, flush=True)
        else:
            print(f"PASS {label}", flush=True)
    print(f"{len(cases) - len(failures)}/{len(cases)} Lua 5.1 programs passed.", flush=True)
    return bool(failures)


if __name__ == "__main__":
    sys.exit(main())
