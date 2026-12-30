"""Run the workflow publication steps with isolated GitHub and Discord doubles."""

from contextlib import chdir
import hashlib
import http.client
from io import StringIO
import json
import os
from pathlib import Path
import subprocess
import tempfile
from textwrap import dedent
import unittest
from unittest.mock import patch

WORKFLOWS = Path(__file__).resolve().parents[1] / ".github/workflows"


def step(workflow, title):
    source = (WORKFLOWS / workflow).read_text()
    block = source.split("      - name: " + title + "\n", 1)[1].split("        run: |\n", 1)[1]
    return dedent(block.split("\n\n  ", 1)[0])


class Publication(unittest.TestCase):
    def github(self, bad="", success=False):
        script = step("provider-generate.yml",
                      "Verify the tag, upload one ZIP and check the draft before publishing")
        # No live credentials. Reject any unexpected gh invocation.
        fake = r"""
        gh() {
          case "$1 $2" in
            "api repos/example/project/git/ref/tags/v1.2.3")
              if [[ "$BAD" == tag ]]; then echo changed; else echo "$TAG_OID"; fi ;;
            "api repos/example/project/releases")
              [[ "$*" == *"draft=true"* ]] || return 1
              echo 42 ;;
            "release upload")
              [[ "$3" == v1.2.3 && "$4" == Skycoat-1.2.3.zip ]] || return 1
              cmp "$4" expected.zip ;;
            "api repos/example/project/releases/42")
              if [[ "$*" == *"draft=false"* ]]; then touch published; return; fi
              digest="$ZIP_SHA256"
              if [[ "$BAD" == hosted ]]; then digest=bad; fi
              printf '{"draft":true,"assets":[{"name":"Skycoat-1.2.3.zip","digest":"sha256:%s"}]}' "$digest" ;;
            *) return 1 ;;
          esac
        }
        """
        with tempfile.TemporaryDirectory() as folder, chdir(folder):
            Path(".release").mkdir()
            Path("expected.zip").write_bytes(b"archive")
            Path(".release/Skycoat.zip").write_bytes(b"changed" if bad == "zip" else b"archive")
            Path(".release/release-notes.md").write_bytes(b"changed" if bad == "notes" else b"notes")
            env = dict(PATH=os.environ["PATH"], BAD=bad, TAG_OID="123", GITHUB_REF_NAME="v1.2.3",
                       GITHUB_REPOSITORY="example/project", ZIP_SHA256=hashlib.sha256(b"archive").hexdigest(),
                       NOTES_SHA256=hashlib.sha256(b"notes").hexdigest())
            result = subprocess.run(["bash", "-c", fake + script], env=env, capture_output=True)
            self.assertEqual(result.returncode == 0, success, result.stderr)
            self.assertEqual(Path("published").exists(), success)

    def test_publishes_verified_draft(self):
        self.github(success=True)

    def test_stops_before_publication(self):
        for fault in ("tag", "zip", "notes", "hosted"):
            with self.subTest(fault=fault):
                self.github(bad=fault)

    def test_automated_discord_notification(self):
        source = (WORKFLOWS / "discord-patchnotes.yml").read_text()
        body = dedent(source.split("python3 - <<'PY'\n", 1)[1].split("\n          PY", 1)[0])
        release = dict(draft=False, prerelease=False, tag_name="v1.2.3",
                       html_url="https://github.com/simonjacknine/skycoat/releases/tag/v1.2.3",
                       body="## English\n\nNotes\n\n## Deutsch\n\nDeutsch")
        with tempfile.TemporaryDirectory() as tmp, patch.object(http.client, "HTTPSConnection") as https, \
                patch.dict(os.environ, clear=True, EVENT_NAME="push", GITHUB_REF_NAME="v1.2.3",
                           RUNNER_TEMP=tmp, WEBHOOK_URL="https://discord.com/api/webhooks/0/" + "dummy"):
            response = https.return_value.getresponse.return_value
            response.status = 200
            response.read.return_value = b'{"id":"123"}'
            path = Path(tmp, "published.json")
            path.write_text(json.dumps(release))
            with patch("sys.stdout", new=StringIO()):
                exec(body, {})
            for key, value in (("tag_name", "v1.2.4"), ("draft", True), ("prerelease", True)):
                path.write_text(json.dumps({**release, key: value}))
                with self.assertRaises(SystemExit):
                    exec(body, {})
            https.return_value.request.assert_called_once()
            sent = json.loads(https.return_value.request.call_args.args[2])
            self.assertEqual(sent["content"], f"**Skycoat v1.2.3**\n{release['html_url']}\n\nNotes")
            self.assertEqual(sent["allowed_mentions"], {"parse": []})


if __name__ == "__main__":
    unittest.main()
