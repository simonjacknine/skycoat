"""Run shipped-addon tests and isolated historical component tests in Lua 5.1."""
import os
from pathlib import Path
import sys

from lupa.lua51 import LuaRuntime


def main():
    root = Path(__file__).resolve().parents[1]
    os.chdir(root)
    cases = sorted(
        path for path in Path("tests").glob("*.lua")
        if path.name != "client.lua" and not path.stem.endswith("_fixture")
    )
    cases.extend(sorted(Path("tests/historical/components").glob("*.lua")))
    failures = []
    for path in cases:
        try:
            LuaRuntime().execute("dofile(...)", path.as_posix())
        except Exception as error:
            failures.append(path)
            print(f"FAIL {path}\n{error}", file=sys.stderr, flush=True)
        else:
            print(f"PASS {path}", flush=True)
    print(f"{len(cases) - len(failures)}/{len(cases)} Lua 5.1 programs passed.", flush=True)
    return bool(failures)


if __name__ == "__main__":
    sys.exit(main())
