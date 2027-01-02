"""Verify BigWigs output or publish those exact bytes to CurseForge for WoW Forever."""
import argparse
import hashlib
from http.client import HTTPException, HTTPSConnection
import itertools
import json
import os
from pathlib import Path
import re
import secrets
from zipfile import ZipFile


ADDONS = ("Skycoat", "Skycoat_Palettes", "Skycoat_Preview", "Skycoat_BetterBlizzFrames", "Skycoat_FlareUI")
ZIP = Path(".release/Skycoat.zip")
NOTES = Path(".release/release-notes.md")
LEDGER = Path(".gazette/Skycoat.json")
FOREVER = 88568  # CurseForge gameVersionTypeID, not a game version ID.


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def client_version(archive, expected_version=None):
    interfaces = []
    versions = []
    for addon in ADDONS:
        name = f"{addon}/{addon}.toc"
        require(name in archive.namelist(), f"Missing packaged manifest: {name}")
        toc = archive.read(name).decode("utf-8-sig")
        values = re.findall(r"^## Interface: ([^\r\n]+)", toc, re.M)
        require(len(values) == 1 and re.fullmatch(r"16[0-9]{3}", values[0]),
                f"Expected one WoW Forever interface for {addon}.")
        interfaces.append(values[0])
        values = re.findall(r"^## Version: ([^\r\n]+)", toc, re.M)
        require(len(values) == 1, f"Expected one version for {addon}.")
        versions.append(values[0])
    require(len(set(interfaces)) == 1, "Packaged interfaces differ.")
    require(len(set(versions)) == 1, "Packaged addon versions differ.")
    if expected_version is not None:
        require(versions[0] == expected_version, "Tag and packaged Skycoat version differ.")
    interface = interfaces[0]
    return f"1.{int(interface[1:3])}.{int(interface[3:])}"


def verify():
    # Gazette checks the manifests and provider. Also catch lost artwork, token
    # expansion, line-ending conversion or extra files in any addon.
    files = {path.as_posix(): path for addon in ADDONS
             for path in Path(addon).rglob("*") if path.is_file()}
    # BigWigs puts the repository license inside the primary addon folder.
    license_path = Path("LICENSE")
    require(license_path.is_file(), "Missing repository LICENSE.")
    files["Skycoat/LICENSE"] = license_path
    with ZipFile(ZIP) as archive:
        version = client_version(archive)
        names = [entry.filename for entry in archive.infolist() if not entry.is_dir()]
        require(sorted(names) == sorted(files), "Package file list differs from the expected addon files.")
        for name, path in files.items():
            require(archive.read(name) == path.read_bytes(), f"Packaged file differs: {name}")
    print(f"Verified {len(files)} files for WoW Forever {version}.")


def request(path, token, body=None, headers=None):
    # No redirects or automatic POST retries. Never print an authenticated response body.
    conn = HTTPSConnection("wow.curseforge.com", timeout=240)
    try:
        conn.request("GET" if body is None else "POST", "/api" + path, body=body,
                     headers={"X-Api-Token": token, "User-Agent": "Skycoat-release", **(headers or {})})
        response = conn.getresponse()
        require(200 <= response.status < 300, f"CurseForge returned HTTP {response.status} for {path}.")
        return json.loads(response.read())
    except (HTTPException, OSError, ValueError):
        raise SystemExit(f"CurseForge request failed for {path}. Check the project before retrying.") from None
    finally:
        conn.close()


def publish():
    env = os.environ
    tag = env.get("GITHUB_REF_NAME", "")
    require(env.get("CURSEFORGE_ENABLED", "").lower() == "true", "CurseForge uploads are disabled.")
    require(env.get("GITHUB_REPOSITORY") == "simonjacknine/skycoat"
            and env.get("GITHUB_EVENT_NAME") == "push" and env.get("GITHUB_RUN_ATTEMPT") == "1"
            and env.get("GITHUB_REF") == "refs/tags/" + tag
            and re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+", tag), "Expected a new Skycoat release tag.")
    version = tag[1:]
    latest = json.loads(LEDGER.read_text(encoding="utf-8"))["entries"][-1]
    require(latest["version"] == version and not latest.get("legacy"),
            "Prepare a new bilingual Gazette release before publishing. Imported history is read-only.")
    project, token = env.get("CURSEFORGE_PROJECT_ID", ""), env.get("CF_API_TOKEN", "")
    require(re.fullmatch(r"[1-9][0-9]*", project), "Set the numeric CURSEFORGE_PROJECT_ID variable.")
    require(token and token.isascii() and token.isprintable(), "Set the CF_API_TOKEN secret.")
    relation = json.loads(env.get("GAZETTE_RELATION") or "null")
    require(relation == {"slug": "addon-gazette", "type": "optionalDependency"},
            "Missing optional Gazette relation.")
    for path, key in ((ZIP, "ZIP_SHA256"), (NOTES, "NOTES_SHA256")):
        with path.open("rb") as file:
            require(hashlib.file_digest(file, "sha256").hexdigest() == env.get(key), f"Invalid digest: {path}")
    notes = NOTES.read_text(encoding="utf-8").strip()
    require(notes, "Empty release notes.")
    with ZipFile(ZIP) as archive:
        client = client_version(archive, expected_version=version)

    rows = request("/game/versions", token)
    require(isinstance(rows, list), "Invalid CurseForge version list.")
    ids = [row.get("id") for row in rows if isinstance(row, dict)
           and row.get("gameVersionTypeID") == FOREVER and row.get("name") == client]
    require(len(ids) == 1 and type(ids[0]) is int and ids[0] > 0,
            f"Missing or ambiguous CurseForge ID for WoW Forever {client}.")
    metadata = {
        "displayName": f"Skycoat {version}", "releaseType": "release", "gameVersions": ids,
        "changelog": notes, "changelogType": "markdown", "relations": {"projects": [relation]},
    }
    boundary = secrets.token_hex(24)
    prefix = (
        f'--{boundary}\r\nContent-Disposition: form-data; name="metadata"\r\n'
        f'Content-Type: application/json\r\n\r\n{json.dumps(metadata, ensure_ascii=False)}\r\n'
        f'--{boundary}\r\nContent-Disposition: form-data; name="file"; filename="Skycoat-{version}.zip"\r\n'
        'Content-Type: application/zip\r\n\r\n'
    ).encode()
    suffix = f"\r\n--{boundary}--\r\n".encode()
    headers = {
        "Content-Type": f"multipart/form-data; boundary={boundary}",
        "Content-Length": str(len(prefix) + ZIP.stat().st_size + len(suffix)),
    }
    with ZIP.open("rb") as file:
        body = itertools.chain([prefix], iter(lambda: file.read(1024 * 1024), b""), [suffix])
        result = request(f"/projects/{project}/upload-file", token, body, headers)
    require(isinstance(result, dict) and type(result.get("id")) is int and result["id"] > 0,
            "Missing CurseForge file ID. Check the project before retrying.")
    print(f"CurseForge accepted Skycoat {version} for WoW Forever {client} as file {result['id']}.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["verify", "publish"])
    args = parser.parse_args()
    if args.command == "verify":
        verify()
    else:
        publish()


if __name__ == "__main__":
    main()
