# Publishing Skycoat on GitHub and CurseForge

The [release workflow](../.github/workflows/provider-generate.yml) uses [BigWigs Packager 2.7.0](https://github.com/BigWigsMods/packager/tree/01e8631a69c69d7654c788d152630d5fed9e3812) to build a WoW Forever ZIP. It lists Addon Gazette as an optional dependency on CurseForge and excludes development files.

Install all five folders side by side under `Interface/AddOns`. Both integrations load on demand. BetterBlizzFrames and FlareUI are optional. Keep `Skycoat_BetterBlizzFrames` installed because the FlareUI integration reuses its portrait and rank textures.

| Folder | Manifest |
| --- | --- |
| `Skycoat/` | [Skycoat.toc](../Skycoat/Skycoat.toc) |
| `Skycoat_Palettes/` | [Skycoat_Palettes.toc](../Skycoat_Palettes/Skycoat_Palettes.toc) |
| `Skycoat_Preview/` | [Skycoat_Preview.toc](../Skycoat_Preview/Skycoat_Preview.toc) |
| `Skycoat_BetterBlizzFrames/` | [Skycoat_BetterBlizzFrames.toc](../Skycoat_BetterBlizzFrames/Skycoat_BetterBlizzFrames.toc) |
| `Skycoat_FlareUI/` | [Skycoat_FlareUI.toc](../Skycoat_FlareUI/Skycoat_FlareUI.toc) |

| Trigger | Result |
| --- | --- |
| Push to `main` | Build and test a candidate. The artifact includes the original ZIP and a blank review record with the run ID. |
| Manual branch build | Produce a test ZIP. Only a successful push build from `main` can supply a release. |
| Manual tag run | Recheck a valid approval and its original artifact while it is available. No uploads. |
| First push of a new approved `vX.Y.Z` tag | Publish the approved ZIP on GitHub, notify Discord and, when enabled, upload the same bytes to CurseForge. |

## One-time setup

Configure **GitHub → Settings → Secrets and variables → Actions** in `simonjacknine/skycoat`.

| Section | Name | Value |
| --- | --- | --- |
| Secrets | `DISCORD_PATCHNOTES_WEBHOOK` | Discord webhook for the release announcement |
| Secrets | `CF_API_TOKEN` | [CurseForge API token](https://authors.curseforge.com/account/api-tokens) with Skycoat upload permissions |
| Variables | `CURSEFORGE_PROJECT_ID` | Numeric **Skycoat** project ID on CurseForge |
| Variables | `CURSEFORGE_ENABLED` | Leave empty until ready to publish. Set to `true` just before the release. |

Store the CurseForge token only as a secret. Only the final upload step receives it. Candidate verification uses read access to repository contents and Actions artifacts. Only the isolated GitHub release job requests `contents: write`. The CurseForge switch controls that service alone.

Protect `v*` tags to limit creation to release managers and prevent updates and deletions. The tagger attests to the human decisions. Automated checks cannot assess the quality of that evidence. Keep a single CurseForge deployment active to avoid duplicate publications.

## Preparing a release

1. **Choose a new version.** Preserve the six imported Gazette entries through `0.19.0`. The first public release, `1.0.0`, has ID 7. The provider serves only the installed version in English and German. Release entries are written by hand.
2. **Update both changelogs.** Add matching `## [X.Y.Z] - YYYY-MM-DD` headings to [CHANGELOG.md](../CHANGELOG.md) and [CHANGELOG.de.md](../CHANGELOG.de.md). Move released items out of the unpublished sections.
3. **Update all five manifests.** Set the same WoW Forever interface and `## Version: X.Y.Z` without the leading `v` in each TOC listed above.
4. **Update Gazette.** Run `python dev/release/gazette.py update` with the [pinned generator](../README.md#release-builds-with-addon-gazette-bigwigs-and-curseforge). It assigns sequential IDs and maintains schema 1. The [Gazette integration for BigWigs](https://github.com/simonjacknine/addongazette/blob/b569b31f01bc26790e0e7d14327e9489aa2a23f9/docs/BIGWIGS.md) validates this schema and the archive contents.
5. **Commit the release files together.** Include both changelogs, all five TOCs, `.gazette/Skycoat.json` and `Skycoat/GazetteProvider.lua`.
6. **Check the build.** Use the successful push build from `main`. Download `Skycoat.zip` and `verification.json` from the same `Skycoat-<Version>` artifact. Check out the recorded commit. With Gazette installed, run `/gazette check Skycoat`.
7. **Test in game.** Install all five folders from the ZIP. Check native weather with both host add-ons disabled. Enable each host separately and check its layouts. With FlareUI 7.4.11 or later, confirm automatic startup and follow the [FlareUI checks](architecture/flareui-weather-matrix.md#in-game-checklist). Confirm that `Skycoat_Preview` stays unloaded during live play and setup. Start `/skycoat demo`, switch to a manual test, then return with `/skycoat live`.
8. **Verify the candidate.** Follow the [candidate checklist](architecture/runtime-reliability.md#candidate-checklist). Keep the Actions artifact files `Skycoat.zip` and `verification.json` together under `.release/`. Complete the review record and require `python dev/release/readiness.py check` to return **Release Ready** before creating the tag.
9. **Create the approved tag.** Check [Git identity](Contributing.md#git-identity) first. Match the version in all five TOCs and the latest Gazette entry. Replace `vX.Y.Z` below with the actual version. Run the commands in order and stop on any error.

```sh
python dev/release/readiness.py check
python dev/release/readiness.py attest
git tag -a vX.Y.Z -F .release/tag-message.json HEAD
git push origin refs/tags/vX.Y.Z
```

Only `tag-message.json` is intended for publication. It contains the run ID, build identity, test list and per-stage approvals with SHA-256 fingerprints of the private records. Keep the completed `verification.json`, reviewed ZIP and evidence together privately. Never paste the original review into a tag. Enable CurseForge before pushing if desired, then disable it after a one-time publication.

## Release checks

BigWigs always runs with `-d`. Skycoat then [compresses textures losslessly](Palettenkomprimierung.md#verlustfreie-komprimierung-beim-paketbau) before Gazette checks the packaged manifests and provider and computes the archive digest. Bilingual tag notes stay outside the game ZIP. The provider supplies the in-game text.

The tag workflow checks the annotated tag and fetches the original artifact from the recorded successful push run on `main` at that exact commit. It verifies the original blank record, approved ZIP digest and installed test list, then reruns the installation tests. Expired artifacts require a new main candidate and fresh approval. Skycoat compares every packaged file in all five folders byte for byte with the build checkout. Both the build and the upload reject missing manifests and mismatched versions or interfaces. The upload uses the exact WoW Forever version from the five TOCs.

GitHub publication verifies the tag object and both file digests, creates a draft and attaches `Skycoat-X.Y.Z.zip`. Publication requires the hosted asset name and SHA-256 to match. The [Discord workflow](../.github/workflows/discord-patchnotes.yml) runs directly after success because GitHub suppresses release events created with its built-in workflow token. A manual Discord dispatch sends a test message.

The CurseForge upload job rechecks the tag and both SHA-256 digests for the ZIP and Markdown. Interface `16001` maps to game version `1.60.1` with version type `88568`. The file ID in the log confirms CurseForge accepted the upload. Approval may follow later.

**If an upload fails**, check GitHub for a draft or published release and CurseForge for an accepted file first. Compare the hosted ZIP with the approved digest before any manual recovery. The workflow never retries a timed-out POST. Manual runs, reruns and moved tags do not upload. Adding secrets later does not publish an existing tag. Keep published tags intact and prepare a corrected version if needed.

## Local checks without credentials

Use Python 3.12, Node.js 24 and the [Gazette environment in the README](../README.md#release-builds-with-addon-gazette-bigwigs-and-curseforge). The BigWigs test needs separate checkouts of Gazette and the packager.

```sh
git clone https://github.com/simonjacknine/addongazette.git ../skycoat-gazette-action
git clone https://github.com/BigWigsMods/packager.git ../skycoat-packager
export SKYCOAT_GAZETTE_ACTION_DIR=../skycoat-gazette-action
export SKYCOAT_PACKAGER_DIR=../skycoat-packager
git -C "$SKYCOAT_GAZETTE_ACTION_DIR" checkout --detach b569b31f01bc26790e0e7d14327e9489aa2a23f9
git -C "$SKYCOAT_PACKAGER_DIR" checkout --detach 01e8631a69c69d7654c788d152630d5fed9e3812
python -m pip install --only-binary=:all: --require-hashes -r dev/pipeline/compression-requirements.txt
python tests/release_readiness.py
python tests/publication.py
python tests/weather_zip.py
python tests/gazette_workflow.py
python tests/bigwigs_workflow.py
python tests/curseforge_workflow.py
```

For a full checkout with pinned guide links and a fresh compressed ZIP, install Lupa 2.x and run `python dev/release/readiness.py prepare`. This verifies the file set and runs the installation cases before writing the review record. Keep older review records with their own archives.

The BigWigs smoke test builds and compresses a small fixture in a temporary Git repository. The upload test uses a mock CurseForge API.

Run `python dev/pipeline/compress_weather.py` to compress a local BigWigs archive at `.release/Skycoat.zip` before verification. Supply a different ZIP path as an argument if needed. The hash-pinned dependencies support Linux and Windows on x86-64. Verify the final file and use its digest for delivery.
