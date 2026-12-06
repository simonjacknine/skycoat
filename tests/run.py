"""Run each addon test in a fresh Lua 5.1 interpreter."""
import os
from pathlib import Path

from lupa.lua51 import LuaRuntime


def main():
    root = Path(__file__).resolve().parents[1]
    os.chdir(root)
    cases = sorted(
        path for path in Path("tests").glob("*.lua")
        if path.name != "client.lua" and not path.stem.endswith("_fixture")
    )
    for path in cases:
        LuaRuntime().execute("dofile(...)", path.as_posix())
    print(f"{len(cases)} Lua-5.1-Testprogramme bestanden.")


if __name__ == "__main__":
    main()
