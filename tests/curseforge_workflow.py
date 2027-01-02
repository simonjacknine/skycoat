"""Offline release checks. No request in this suite may reach CurseForge."""
from contextlib import chdir
from email import policy
from email.parser import BytesParser
import hashlib
import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZipFile


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from dev.release import curseforge as cf


class CurseForgeWorkflow(unittest.TestCase):
    def setUp(self):
        self.enterContext(chdir(self.enterContext(tempfile.TemporaryDirectory())))
        self.connection = self.enterContext(patch.object(cf, "HTTPSConnection")).return_value
        self.enterContext(patch.object(cf, "print", create=True))
        self.entry = {"version": "99.99.99"}
        cf.LEDGER.parent.mkdir()
        cf.LEDGER.write_text(json.dumps({"entries": [self.entry]}))
        cf.ZIP.parent.mkdir()
        cf.NOTES.write_bytes(b"fixture")
        self.license = Path("LICENSE")
        self.license.write_bytes(b"fixture license\n")
        with ZipFile(cf.ZIP, "w") as archive:
            archive.write(self.license, "Skycoat/LICENSE")
            for name in cf.ADDONS:
                path = Path(name, name + ".toc")
                path.parent.mkdir()
                path.write_bytes(b"## Interface: 16001\n## Version: 99.99.99\n")
                archive.write(path)
        env = {
            "GITHUB_REPOSITORY": "simonjacknine/skycoat", "GITHUB_EVENT_NAME": "push",
            "GITHUB_REF": "refs/tags/v99.99.99", "GITHUB_REF_NAME": "v99.99.99", "GITHUB_RUN_ATTEMPT": "1",
            "CURSEFORGE_ENABLED": "true", "CURSEFORGE_PROJECT_ID": "42", "CF_API_TOKEN": "fixture",
            "ZIP_SHA256": hashlib.sha256(cf.ZIP.read_bytes()).hexdigest(),
            "NOTES_SHA256": hashlib.sha256(cf.NOTES.read_bytes()).hexdigest(),
            "GAZETTE_RELATION": '{"slug":"addon-gazette","type":"optionalDependency"}',
        }
        self.enterContext(patch.dict(os.environ, env, clear=True))
        self.versions = [
            {"name": "1.60.1", "gameVersionTypeID": 517, "id": 11},
            {"name": "1.60.1", "gameVersionTypeID": 88568, "id": 12},
        ]
        self.response = self.connection.getresponse.return_value
        self.response.status = 200
        self.response.read.side_effect = [json.dumps(self.versions), '{"id":123}']

    def test_exact_verified_archive_and_optional_relation(self):
        cf.verify()
        with patch.object(self.connection, "request") as send:
            posts = []

            def capture(method, path, body, headers):
                if method == "POST":
                    posts.append(b"".join(body))

            send.side_effect = capture
            cf.publish()
            get, post = send.call_args_list
        self.assertEqual(get.args, ("GET", "/api/game/versions"))
        self.assertEqual(post.args, ("POST", "/api/projects/42/upload-file"))
        headers = post.kwargs["headers"]
        self.assertEqual(headers["X-Api-Token"], "fixture")
        self.assertEqual(len(posts[0]), int(headers["Content-Length"]))
        prefix = ("Content-Type: " + headers["Content-Type"] + "\r\n\r\n").encode()
        message = BytesParser(policy=policy.default).parsebytes(prefix + posts[0])
        metadata, archive = message.iter_parts()
        self.assertEqual(archive.get_filename(), "Skycoat-99.99.99.zip")
        self.assertEqual(archive.get_payload(decode=True), cf.ZIP.read_bytes())
        self.assertEqual(json.loads(metadata.get_payload(decode=True)), {
            "changelog": "fixture", "changelogType": "markdown", "displayName": "Skycoat 99.99.99",
            "gameVersions": [12], "releaseType": "release",
            "relations": {"projects": [{"slug": "addon-gazette", "type": "optionalDependency"}]},
        })

    def test_local_checks_reject_before_network(self):
        for key, value in {
            "CURSEFORGE_ENABLED": "", "CURSEFORGE_PROJECT_ID": "0", "CF_API_TOKEN": "",
            "GITHUB_REPOSITORY": "other/skycoat", "GITHUB_EVENT_NAME": "workflow_dispatch",
            "GITHUB_REF": "refs/heads/main", "GITHUB_RUN_ATTEMPT": "2",
            "ZIP_SHA256": "0" * 64, "NOTES_SHA256": "", "GAZETTE_RELATION": "{}",
        }.items():
            with self.subTest(key=key), patch.dict(os.environ, {key: value}), self.assertRaises(SystemExit):
                cf.publish()
        for row in [dict(self.entry, legacy=True), {"version": "1.2.3"}]:
            cf.LEDGER.write_text(json.dumps({"entries": [row]}))
            with self.assertRaises(SystemExit):
                cf.publish()
        self.connection.request.assert_not_called()

    def test_no_fallback_to_retail_or_neighboring_client(self):
        for rows in [self.versions[:1], self.versions * 2, [dict(self.versions[1], name="1.60.2")]]:
            self.response.read.side_effect = [json.dumps(rows)]
            with self.assertRaises(SystemExit):
                cf.publish()
        self.assertEqual([call.args[0] for call in self.connection.request.call_args_list], ["GET"] * 3)

    def test_ambiguous_upload_is_not_retried(self):
        self.response.read.side_effect = [json.dumps(self.versions), TimeoutError()]
        with self.assertRaises(SystemExit):
            cf.publish()
        self.assertEqual(self.connection.request.call_count, 2)

    def test_package_rejects_missing_or_changed_license(self):
        for license_data in (None, b"unexpected license"):
            with self.subTest(license_data=license_data):
                with ZipFile(cf.ZIP, "w") as archive:
                    for name in cf.ADDONS:
                        archive.write(Path(name, name + ".toc"))
                    if license_data is not None:
                        archive.writestr("Skycoat/LICENSE", license_data)
                message = ("Package file list differs" if license_data is None
                           else "Packaged file differs: Skycoat/LICENSE")
                with self.assertRaisesRegex(SystemExit, message):
                    cf.verify()

    def test_missing_asset_and_extra_file(self):
        missing = Path("Skycoat_Palettes/example.tga")
        missing.write_bytes(b"data")
        with self.assertRaises(SystemExit):
            cf.verify()
        with ZipFile(cf.ZIP, "a") as archive:
            archive.write(missing)
            archive.writestr("docs/private.md", b"")
        with self.assertRaises(SystemExit):
            cf.verify()

    def test_checked_in_manifests_match_the_current_release(self):
        release = json.loads((ROOT / cf.LEDGER).read_bytes())["entries"][-1]
        with ZipFile(cf.ZIP, "w") as archive:
            for name in cf.ADDONS:
                path = Path(name, name + ".toc")
                archive.write(ROOT / path, path)
        with ZipFile(cf.ZIP) as archive:
            cf.client_version(archive, expected_version=release["version"])

    def test_load_on_demand_manifests_required_in_build_and_upload(self):
        for sibling in ("Skycoat_BetterBlizzFrames", "Skycoat_FlareUI", "Skycoat_Preview"):
            for manifest, error in (
                (None, f"Missing .*{sibling}"),
                (b"## Interface: 16002\n## Version: 99.99.99\n", "interfaces differ"),
                (b"## Interface: 16001\n## Version: 99.99.98\n", "versions differ"),
            ):
                with ZipFile(cf.ZIP, "w") as archive:
                    archive.write(self.license, "Skycoat/LICENSE")
                    for name in cf.ADDONS:
                        if name != sibling:
                            archive.write(Path(name, name + ".toc"))
                    if manifest is not None:
                        archive.writestr(f"{sibling}/{sibling}.toc", manifest)
                os.environ["ZIP_SHA256"] = hashlib.sha256(cf.ZIP.read_bytes()).hexdigest()
                for check in (cf.verify, cf.publish):
                    with self.subTest(addon=sibling, check=check.__name__, manifest=manifest):
                        with self.assertRaisesRegex(SystemExit, error):
                            check()
        self.connection.request.assert_not_called()


if __name__ == "__main__":
    unittest.main()
