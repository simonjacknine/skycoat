"""Run smoke tests on the verified ZIP and check candidate-specific sign-off."""
import argparse
from contextlib import chdir
import hashlib
import json
import os
import re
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
    "profiles/profile_target_elite", "integrations/bbf/profile_bbf_native_elite",
    "integrations/bbf/profile_bbf_custom_elite", "integrations/bbf/profile_bbf_classic",
    "integrations/bbf/visibility_bbf", "profiles/profile_gamepad",
    "integrations/flare_live", "integrations/flare_unit_contacts",
    "integrations/flare_bars", "integrations/flare_surfaces",
    "profiles/profile_xp_gamepad", "ui/doctor",
)
REVIEWS = ("code", "visual", "ingame")


def new_review(commit, digest, run_id=None):
    review = {"commit": commit, "sha256": digest, "package": list(SMOKE)}
    if run_id is not None:
        review["run_id"] = run_id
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


def require_run(review):
    run_id = review.get("run_id")
    if type(run_id) is not int or run_id < 1:
        raise SystemExit("Release blocked. Use the artifact from a push to main.")
    return run_id


def tag_record(review, commit, digest):
    """The tagger attests to the private evidence. Keep free text out of Git."""
    run_id = require_run(review)
    if pending(review, commit, digest):
        raise SystemExit("Release blocked. Complete the main build review before tagging.")
    record = new_review(commit, digest, run_id)
    for stage in REVIEWS:
        proof = json.dumps(review[stage], sort_keys=True, ensure_ascii=False).encode("utf-8")
        record[stage] = {"passed": True, "reviewer": "on file",
                         "evidence": "sha256:" + hashlib.sha256(proof).hexdigest()}
    return record


def check_source(run, review, commit, repo):
    """Only a successful push build from this repository's main branch can be promoted."""
    expected = {"id": review["run_id"], "head_sha": commit, "head_branch": "main",
                "event": "push", "conclusion": "success", "status": "completed",
                "path": ".github/workflows/provider-generate.yml"}
    if (run.get("repository", {}).get("full_name") != repo
            or any(run.get(key) != value for key, value in expected.items())):
        raise SystemExit("Release blocked. Expected a successful main package run at this commit.")


def check_candidate(review, candidate, commit, digest):
    run_id = require_run(review)
    if candidate != new_review(commit, digest, run_id):
        raise SystemExit("Release blocked. The original build record does not match the ZIP.")
    if pending(review, commit, digest) or any(
        review[stage]["reviewer"] != "on file"
        or not re.fullmatch("sha256:[a-f0-9]{64}", review[stage]["evidence"])
        for stage in REVIEWS
    ):
        raise SystemExit("Release blocked. Tag approval does not cover this commit and ZIP.")


def promote(commit):
    # The release manager attests to the three reviews in an annotated tag.
    # This job can only read Actions artifacts. It never uploads or creates tags.
    tag = os.environ["GITHUB_REF_NAME"]
    repo = os.environ["GITHUB_REPOSITORY"]
    if not re.fullmatch(r"v[0-9]+[.][0-9]+[.][0-9]+", tag):
        raise SystemExit("Expected a vX.Y.Z release tag.")
    ref = "refs/tags/" + tag
    if subprocess.check_output(["git", "rev-parse", ref + "^{commit}"], text=True).strip() != commit:
        raise SystemExit("Release blocked. Tag commit differs from the checkout.")
    raw = subprocess.check_output(["git", "cat-file", "tag", ref], text=True)
    message = raw.split("\n\n", 1)[1].split("\n-----BEGIN ", 1)[0]
    review = json.loads(message)
    run_id = require_run(review)
    if pending(review, commit, review.get("sha256")):
        raise SystemExit("Release blocked. Missing main run or incomplete approval.")
    run = json.loads(subprocess.check_output(["gh", "api", f"repos/{repo}/actions/runs/{run_id}"]))
    check_source(run, review, commit, repo)
    if REVIEW.parent.exists():
        raise SystemExit("Promotion needs a clean .release directory.")
    subprocess.run(["gh", "run", "download", str(run_id), "--repo", repo,
                    "--name", "Skycoat-" + tag[1:], "--dir", str(REVIEW.parent)], check=True)
    with curseforge.ZIP.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
    check_candidate(review, json.loads(REVIEW.read_text(encoding="utf-8")), commit, digest)
    with ZipFile(curseforge.ZIP) as archive:
        curseforge.client_version(archive, expected_version=tag[1:])
    smoke()
    REVIEW.write_text(json.dumps(review, indent=2) + "\n", encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["prepare", "check", "attest", "promote"])
    args = parser.parse_args()
    commit = subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()
    if args.command == "promote":
        promote(commit)
    with curseforge.ZIP.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
    if args.command == "prepare":
        if REVIEW.exists():
            raise SystemExit(f"Move the previous {REVIEW} before preparing another candidate.")
        smoke()
        run_id = None
        if os.getenv("GITHUB_REF") == "refs/heads/main" and os.getenv("GITHUB_EVENT_NAME") == "push":
            run_id = int(os.environ["GITHUB_RUN_ID"])
        review = new_review(commit, digest, run_id)
        REVIEW.write_text(json.dumps(review, indent=2) + "\n", encoding="utf-8")
        print(f"Package Verified · {commit} · {digest}")
    else:
        review = json.loads(REVIEW.read_text(encoding="utf-8"))
    if args.command == "attest":
        record = tag_record(review, commit, digest)
        REVIEW.with_name("tag-message.json").write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")
    missing = pending(review, commit, digest)
    if missing:
        print("Pending · " + ", ".join(missing))
        if args.command != "prepare":
            raise SystemExit("Release blocked. Check the candidate and outstanding evidence.")
    else:
        require_run(review)
        print(f"Release Ready · {commit} · {digest}")


if __name__ == "__main__":
    main()
