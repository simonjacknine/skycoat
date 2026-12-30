"""Run smoke tests on the verified ZIP and check candidate-specific sign-off."""
import argparse
from contextlib import chdir
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZipFile

import curseforge

REVIEW = Path(".release/verification.json")
SMOKE = (
    "integrations/integration_startup", "integrations/integration_recovery",
    "engine/visibility_native", "engine/visibility_bars", "engine/visibility_generic",
    "integrations/bbf/visibility_bbf", "profiles/profile_gamepad",
    "profiles/profile_xp_gamepad", "ui/doctor",
)
REVIEWS = ("code", "visual", "ingame")


def new_review(commit, digest):
    review = {"commit": commit, "sha256": digest, "package": list(SMOKE)}
    for stage in REVIEWS:
        review[stage] = {"passed": False, "reviewer": "", "evidence": ""}
    return review


def pending(review, commit, digest):
    missing = []
    if (review.get("commit") != commit or review.get("sha256") != digest
            or review.get("package") != list(SMOKE)):
        missing.append("Package Verified")
    for stage in REVIEWS:
        item = review.get(stage)
        if (not isinstance(item, dict) or item.get("passed") is not True
                or any(not isinstance(item.get(k), str) or not item[k].strip()
                       for k in ("reviewer", "evidence"))):
            missing.append(stage.title() + " Verified")
    return missing


def smoke():
    from lupa.lua51 import LuaRuntime

    # Compare every file with the build checkout before executing packaged Lua.
    curseforge.verify()
    with TemporaryDirectory() as work:
        with ZipFile(curseforge.ZIP) as archive:
            for entry in archive.infolist():
                if not entry.is_dir():
                    archive.extract(entry, work)
        shutil.copytree("tests", Path(work) / "tests")
        with chdir(work):
            for case in SMOKE:
                LuaRuntime().execute("dofile(...)", f"tests/{case}.lua")
                print("PASS installed", case)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["prepare", "check"])
    args = parser.parse_args()
    commit = subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()
    with curseforge.ZIP.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
    if args.command == "prepare":
        if REVIEW.exists():
            raise SystemExit(f"Move the previous {REVIEW} before preparing another candidate.")
        smoke()
        review = new_review(commit, digest)
        REVIEW.write_text(json.dumps(review, indent=2) + "\n", encoding="utf-8")
        print(f"Package Verified · {commit} · {digest}")
    else:
        review = json.loads(REVIEW.read_text(encoding="utf-8"))
    missing = pending(review, commit, digest)
    if missing:
        print("Pending · " + ", ".join(missing))
        if args.command == "check":
            raise SystemExit("Release blocked. Check the candidate and outstanding evidence.")
    else:
        print(f"Release Ready · {commit} · {digest}")


if __name__ == "__main__":
    main()
