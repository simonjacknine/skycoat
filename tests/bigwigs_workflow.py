"""Offline packaging smoke test with real BigWigs and Gazette checkouts."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest
import zipfile


ROOT = Path(__file__).resolve().parents[1]
PACKAGER = os.environ.get("SKYCOAT_PACKAGER_DIR")
GAZETTE = os.environ.get("SKYCOAT_GAZETTE_ACTION_DIR")


@unittest.skipUnless(PACKAGER and GAZETTE, "Set SKYCOAT_PACKAGER_DIR and SKYCOAT_GAZETTE_ACTION_DIR")
class BigWigsWorkflow(unittest.TestCase):
    def test_verified_five_folder_archive(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        root = Path(work.name)
        toc = "Skycoat/Skycoat.toc"
        adapter = "Skycoat_BetterBlizzFrames"
        preview = "Skycoat_Preview"
        flare = "Skycoat_FlareUI"
        game = {path: (ROOT / path).read_bytes() for path in
                (toc, "Skycoat/GazetteProvider.lua", "Skycoat_Palettes/Skycoat_Palettes.toc",
                 f"{adapter}/{adapter}.toc", f"{preview}/{preview}.toc", f"{flare}/{flare}.toc")}
        # Include all scripts referenced by the preview and FlareUI manifests.
        for folder in (preview, flare):
            for line in game[f"{folder}/{folder}.toc"].decode().splitlines():
                if line.endswith(".lua") and not line.startswith("#"):
                    script = f"{folder}/{line}".replace("\\", "/")
                    game[script] = (ROOT / script).read_bytes()
        game["Skycoat/Media/Onboarding/Art.blp"] = b"BLP2\x00\r\n@project-version@\xff"
        game["Skycoat_Palettes/Media/Snow.tga"] = bytes(range(256)) * 100
        game[f"{adapter}/Media/Motion/Rain/Test.blp"] = b"BLP2\x00\r\n@project-version@\xff" * 100
        game[f"{adapter}/Palettes/Rain.lua"] = b"-- @project-version@\r\n"
        game["Skycoat/README.md"] = b"[Guide](https://github.com/simonjacknine/skycoat/blob/main/docs/draft.md)"
        game[f"{adapter}/README.md"] = game["Skycoat/README.md"]
        game[f"{flare}/README.md"] = game["Skycoat/README.md"]
        extras = {"docs/draft.md": b"", "tests/Test.lua": b"", ".gazette/state.json": b"{}"}
        (root / "LICENSE").write_bytes((ROOT / "LICENSE").read_bytes())
        for path, data in {**game, **extras, ".pkgmeta": (ROOT / ".pkgmeta").read_bytes()}.items():
            (root / path).parent.mkdir(parents=True, exist_ok=True)
            (root / path).write_bytes(data)

        # Isolate the temporary tag, Git config and CI environment from the caller.
        tag = "v" + re.search(r"^## Version: (\S+)", game[toc].decode(), re.M)[1]
        env = dict(PATH=os.environ["PATH"], HOME=str(root), GIT_ALLOW_PROTOCOL="file",
                   GITHUB_ACTIONS="true", GITHUB_EVENT_NAME="push", GITHUB_REF_TYPE="tag",
                   GITHUB_REF="refs/tags/" + tag, GITHUB_REF_NAME=tag, GITHUB_OUTPUT=str(root / "output"))

        def run(*command):
            result = subprocess.run(command, cwd=root, env=env, capture_output=True,
                                    encoding="utf-8", errors="replace", timeout=60)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

        run("git", "init", "-q")
        run("git", "add", ".")
        run("git", "-c", "user.name=Test", "-c", "user.email=test@example.invalid", "commit", "-qm", "Fixture")
        run("git", "tag", tag)
        (root / ".release-notes.md").touch()
        cli = (sys.executable, "-X", "utf8", Path(GAZETTE).resolve() / "tools/gazette")
        options = ("--packager", "bigwigs", "--toc", toc, "--name", "Skycoat", "--tag", tag)
        run(*cli, "validate", *options)
        run(sys.executable, ROOT / "dev/release/package_links.py", "--pin")
        sha = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=root).strip()
        for guide in ("Skycoat/README.md", f"{adapter}/README.md", f"{flare}/README.md"):
            game[guide] = game[guide].replace(b"/main/", b"/" + sha + b"/")
        game["Skycoat/LICENSE"] = (root / "LICENSE").read_bytes()
        run("bash", Path(PACKAGER).resolve() / "release.sh", "-d", "-e", "-l", "-u", "-n", "Skycoat")
        archive = Path(".release/Skycoat.zip")
        original_size = (root / archive).stat().st_size
        run(sys.executable, ROOT / "dev/pipeline/compress_weather.py")
        self.assertLess((root / archive).stat().st_size, original_size)
        run(*cli, "verify-zip", ".release/*.zip", *options, "--require-folder", "Skycoat_Palettes",
            "--require-folder", adapter, "--require-folder", preview, "--require-folder", flare,
            "--locale", "enUS", "--locale", "deDE", "--github-output", "digests")
        run(sys.executable, ROOT / "dev/release/curseforge.py", "verify")

        digests = json.loads((root / "digests").read_text().removeprefix("archive-digests="))
        self.assertEqual(digests, {str(archive): hashlib.sha256((root / archive).read_bytes()).hexdigest()})
        with zipfile.ZipFile(root / archive) as package:
            self.assertEqual({i.filename: package.read(i) for i in package.infolist() if not i.is_dir()}, game)


if __name__ == "__main__":
    unittest.main()
