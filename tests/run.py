"""Run shipped-addon tests in isolated Lua 5.1 runtimes."""
import argparse
import os
import re
from pathlib import Path
import sys

from lupa.lua51 import LuaRuntime


# Keep adapter IDs statically enumerable even when a host is absent or a
# registration is conditional. Ignore comments and quoted Lua data.
LUA_TOKEN = re.compile(
    r"""--\[(=*)\[.*?\]\1\]|--[^\n]*|\[(=*)\[.*?\]\2\]|"""
    r"""'(?:\\.|[^'\\])*'|"(?:\\.|[^"\\])*"|[a-zA-Z_]\w*|\S""", re.S)
BUILT_INS = {"Skycoat", "Skycoat_Palettes", "Skycoat_Preview"}


def registrations(source):
    text = source.read_text(encoding="utf-8-sig")
    if "RegisterIntegration" not in text and "registerIntegration" not in text:
        return
    tokens = [m[0] for m in LUA_TOKEN.finditer(text) if not m[0].startswith("--")]
    # Exempt the definition and the v1 table entry, never a call on its RHS.
    export = ["RegisterIntegration", "=", "A", ".", "registerIntegration"]
    for i, token in enumerate(tokens):
        if (i and tokens[i-1] == "[" and tokens[i+1:i+2] == ["]"]
                and token.strip("[]='\"") in {"RegisterIntegration", "registerIntegration"}):
            raise ValueError(f"{source} requires a direct registration with a literal integration ID")
        if token not in {"RegisterIntegration", "registerIntegration"}:
            continue
        if token == "registerIntegration" and tokens[i-3:i] == ["function", "A", "."]:
            continue
        start = i if token == "RegisterIntegration" else i - 4
        if (start >= 0 and tokens[start:start+5] == export
                and tokens[start+5:start+6] in ([","], ["}"])):
            continue
        args = tokens[i+1:i+4]
        if (len(args) != 3 or args[0] != "(" or args[2] != ","
                or not re.fullmatch(r"""(['"])([^'"\\]+)\1""", args[1])):
            raise ValueError(f"{source} requires a direct registration with a literal integration ID")
        yield args[1][1:-1]


def contract_cases(root=Path(".")):
    packages = sorted(root.glob("Skycoat*/*.toc")) + sorted(root.glob("tests/addons/*/*.toc"))
    contracts = root / "tests/contracts"
    expected, owners = set(), {}
    for toc in packages:
        package = toc.parent.name
        for line in toc.read_text(encoding="utf-8-sig").splitlines():
            path = line.strip().replace("\\", "/")
            if path.startswith("#") or not path.endswith(".lua"):
                continue
            for name in registrations(toc.parent / path):
                if name in owners:
                    raise ValueError(f"Duplicate integration {name} in {owners[name]} and {package}")
                owners[name] = package
                expected.add((package, name))
        # Also require coverage for legacy packages using the native profile API.
        if package not in BUILT_INS and package not in owners.values():
            expected.add((package, ""))

    fixtures = {}
    for path in sorted(contracts.glob("*_fixture.lua")):
        spec = LuaRuntime().execute(path.read_text(encoding="utf-8"))
        key = (spec.package, spec.integration or "")
        if not spec.package or not spec.key or (not spec.integration and not spec.profileOnly):
            raise ValueError(f"Incomplete integration descriptor {path}")
        if key in fixtures:
            raise ValueError(f"Duplicate fixture for {key}")
        fixtures[key] = path

    if not expected or expected != fixtures.keys():
        raise ValueError(f"Integration coverage mismatch. Missing fixtures {sorted(expected - fixtures.keys())}, "
                         f"unmatched fixtures {sorted(fixtures.keys() - expected)}")
    for (package, name), path in sorted(fixtures.items()):
        for order in ("absent", "early", "late"):
            label = f"{package}/{name or 'profile'} ({order})"
            yield label, contracts / "integration_compliance.lua", (path.as_posix(), order)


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
