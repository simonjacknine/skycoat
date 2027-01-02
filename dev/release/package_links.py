"""Check packaged guides. In the build checkout, pin their web links to the source commit."""
import argparse
from pathlib import Path
import re
import subprocess
from urllib.parse import unquote, urlsplit

PREFIX = "https://github.com/simonjacknine/skycoat/blob/main/"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pin", action="store_true", help="rewrite guides before packaging")
    args = parser.parse_args()
    root = Path.cwd()
    guides = {}
    count = 0
    for folder in ("Skycoat", "Skycoat_Palettes", "Skycoat_Preview", "Skycoat_BetterBlizzFrames", "Skycoat_FlareUI"):
        for guide in Path(folder).rglob("*.md"):
            content = guide.read_text(encoding="utf-8")
            guides[guide] = content
            for link in re.findall(r"\]\(([^)]+)\)", content):
                if link.startswith(PREFIX):
                    target = root / unquote(urlsplit(link[len(PREFIX):]).path)
                    count += 1
                elif link.startswith("#") or urlsplit(link).scheme:
                    continue
                else:
                    target = guide.parent / unquote(urlsplit(link).path)
                    if not target.resolve().is_relative_to(root / folder):
                        raise SystemExit(f"{guide} links outside its package: {link}")
                if not target.is_file():
                    raise SystemExit(f"{guide} has a missing link target: {link}")
    if args.pin:
        commit = subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()
        for guide, content in guides.items():
            if PREFIX in content:
                guide.write_text(content.replace(PREFIX, PREFIX.replace("/main/", f"/{commit}/")), encoding="utf-8")
    print(f"Checked {len(guides)} packaged guides including {count} repository links.")


if __name__ == "__main__":
    main()
