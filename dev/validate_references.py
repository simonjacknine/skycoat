"""Validate Skycoat references, their Studio exports and cross-file identities."""

import argparse
import hashlib
import json
import math
from pathlib import Path
import sys

from jsonschema import Draft202012Validator

DEV = Path(__file__).resolve().parent
ART = DEV.parent / "docs" / "art"


def validator(name):
    schema = json.loads((DEV / "schemas" / f"{name}.schema.json").read_text(encoding="utf-8"))
    Draft202012Validator.check_schema(schema)
    return Draft202012Validator(schema)


def unique_keys(items):
    result = {}
    for key, value in items:
        if key in result:
            raise ValueError(f"duplicate JSON key {key!r}")
        result[key] = value
    return result


def finite_float(value):
    number = float(value)
    if not math.isfinite(number):
        raise ValueError(f"invalid JSON number {value}")
    return number


def load(path, schema):
    raw = path.read_bytes()
    try:
        data = json.loads(raw.decode("utf-8-sig"), object_pairs_hook=unique_keys,
                          parse_constant=finite_float, parse_float=finite_float)
    except ValueError as exc:
        raise ValueError(f"{path}: {exc}") from exc
    error = next(schema.iter_errors(data), None)
    if error:
        raise ValueError(f"{path} {error.json_path}: {error.message[:250]}")
    return data, raw


def check_export(path, data):
    ids = set()
    for i, region in enumerate(data["regions"]):
        if region["id"] in ids:
            raise ValueError(f"{path} regions[{i}]: duplicate region ID {region['id']!r}")
        ids.add(region["id"])
    for item in data["protection"]:
        if item["region"] not in ids:
            raise ValueError(f"{path} protection: unknown region {item['region']!r}")

    for bounds in (data["reference"], data["nativeFrameBounds"], *data["regions"]):
        for space in ("localUI", "normalized", "previewPx", "pixelRange"):
            box = bounds[space]
            width = box["right"] - box["left"]
            height = box["bottom"] - box["top"]
            mismatch = space == "pixelRange" and (width, height) != (box["width"], box["height"])
            if width <= 0 or height <= 0 or mismatch:
                raise ValueError(f"{path} {bounds.get('id', 'frame')} {space}: invalid rectangle")
    return ids


def links(reference):
    if "studioExport" in reference:
        yield "", reference
    for measurement in reference.get("measurements", {}).values():
        yield "", measurement
    for variant in reference.get("variants", []):
        if "studioExport" in variant:
            yield "", variant
        else:
            for unit in ("player", "target"):
                yield variant["directory"], variant[unit]


def check_files(path, reference):
    """Require public bytes and keep declared private sources outside the tree."""
    base = path.parent.resolve()

    def check(record, directory="", alias=None):
        name = record.get("filename") or record.get("file") or record["fingerprint"]
        if name in (".", "..") or any(c in name for c in "/\\:\0"):
            raise ValueError(f"{path}: unsafe capture filename")
        source = base / directory / name
        if not source.resolve().is_relative_to(base) or source.is_symlink():
            raise ValueError(f"{path}: capture outside the reference folder")
        if record.get("storage") == "local-only":
            if source.exists():
                raise ValueError(f"{source}: keep local-only evidence outside the reference folder")
            return
        if alias is not None:
            if alias["sha256"] != record["sha256"] or alias["filename"] == name:
                raise ValueError(f"{path}: invalid identical original")
            if not source.exists():
                return  # The canonical original was checked first.
        if not source.is_file():
            raise ValueError(f"{source}: missing public capture")
        raw = source.read_bytes()
        if "fingerprint" in record:
            raw = raw.replace(b"\r\n", b"\n")
        if hashlib.sha256(raw).hexdigest() != record["sha256"]:
            raise ValueError(f"{source}: capture sha256 mismatch")

    for group in (reference.get("capture", {}), *reference.get("measurements", {}).values()):
        for key in ("original", "measurement"):
            if key in group:
                check(group[key])
        if "identicalOriginal" in group:
            if "original" not in group:
                raise ValueError(f"{path}: missing canonical original")
            check(group["identicalOriginal"], alias=group["original"])
        originals = group.get("originals", [])
        if group.get("identicalOriginals") and len(originals) < 2:
            raise ValueError(f"{path}: expected multiple identical originals")
        for index, record in enumerate(originals):
            check(record, alias=originals[0] if index and group.get("identicalOriginals") else None)
    for record in reference.get("screenshots", []):
        check(record)
    for variant in reference.get("variants", []):
        for color, record in variant["screenshots"].items():
            if "fingerprint" in record and (
                reference["addon"] != "BetterBlizzFrames" or variant.get("unit") != "player"
                or variant.get("bar") != "big" or record["fingerprint"] != f"player-big-{color}.json"
            ):
                raise ValueError(f"{path}: unexpected fingerprint")
            check(record, variant.get("directory", ""))


def validate(root):
    """Check a directory or a single file, including linked Studio exports."""
    reference_schema = validator("reference")
    studio_schema = validator("studio-export")
    files = [root] if root.is_file() else sorted(root.rglob("*.json"))
    references = [p for p in files if p.name == "reference.json"]
    exports = {p for p in files if p.match("studio-export*.json")}
    if not references and not exports:
        raise ValueError(f"{root}: no reference.json or studio-export*.json files found")

    manifests = []
    linked = []
    for path in references:
        reference, _ = load(path, reference_schema)
        manifests.append((path, reference))
        for directory, link in links(reference):
            export = path.parent / directory / link["studioExport"]
            if not export.resolve().is_relative_to(path.parent.resolve()):
                raise ValueError(f"{path}: Studio export outside the reference folder")
            exports.add(export)
            linked.append((path, reference, export, link))

    captures = {}
    for path in sorted(exports):
        studio, raw = load(path, studio_schema)
        ids = check_export(path, studio)
        # Git may convert line endings on a Windows checkout.
        digest = hashlib.sha256(raw.replace(b"\r\n", b"\n")).hexdigest()
        captures[path] = studio, digest, ids

    for path, reference, export, link in linked:
        studio, digest, ids = captures[export]
        expected = {
            "profileId": link.get("studioProfileID", link.get("profileId")),
            "variant": link.get("studioVariant"),
            "nativeFrame": reference.get("nativeFrame"),
            "client build": str(reference.get("clientBuild") or reference["client"]["build"]),
            "sha256": link.get("sha256", link.get("studioExportSHA256")),
        }
        actual = {**studio, "client build": studio["client"]["build"], "sha256": digest}
        for field, value in expected.items():
            if value is not None and value != actual[field]:
                raise ValueError(f"{path}: {field} does not match {export}")
        if not ids.issuperset(link.get("anchorRegions", [])):
            raise ValueError(f"{path}: missing anchor region in {export}")
    for path, reference in manifests:
        check_files(path, reference)
    return len(references), len(exports)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("path", nargs="?", type=Path, default=ART, help="directory or file (default docs/art)")
    args = parser.parse_args()
    try:
        references, exports = validate(args.path)
    except (OSError, ValueError) as exc:
        print(exc, file=sys.stderr)
        return 1
    print(f"Validated {references} references and {exports} Studio exports.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
