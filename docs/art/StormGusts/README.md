# W02 · Blowing snow

Refs #5 · A, B and C · local trial · in-game review pending

The December 13 recording at 19:39 showed diagonal streaks below the player
frame while the weather was set to heavy snow. The old player sheet occupied
224 × 112 UI units around 198 × 71 artwork and repeated every 1.52 s.
The W02 replacement uses a 209 × 45 corridor along the snow bank. W01 in
the original player master was the old drift. **Light ice wind** in the
current pack is a separate, occasional one-shot.

## Contacts and review order

[Storm master](master.json) inherits the sampled paths, control points,
UI origins and pixel dimensions in the [breeze master](../IceWind/master.json).
The boxes are offsets to the upper left of the named artwork in UI units,
with positive y down. Cell dimensions are in pixels. The compiler changes
the y sign at export. Each named PNG holds the 32 editable RGBA cells on
one fixed canvas for a single contact and variant.

| Artwork in review order | Profile or native reference | Exclusions and fit |
| --- | --- | --- |
| Player | [Player portrait](../PlayerFrame-Winter/master.json) | Left arc into upper rail. Protect face, badge, name and bars. |
| Target | [Right portrait C60](../TargetFrame-PortraitOn-C60/Winter/master.json) | Upper rail into right arc, with its own face and label guards. |
| Ring | [Fixed compass](../Minimap-Standardring/Winter/master.json) | Upper arc, lifted over the north marker. Feather the map and marker boundaries. |
| Header, Button | [Zone and stock controls](../Minimap-Standardring/studio-export.json) | Stay on the zone strip and on the upper rims of tracking, calendar and addon indicator. |
| Main, Grid | [Horizontal bars](../ActionBar-Winter/master.json) | Inset main rim and outer grid edge, including partial rows. |
| Head, Flank | [Vertical grids](../ActionBar-Vertikal/master.json) | Head owns the corners. The two sides use separate draws inside the fitted widths. |
| Left, Right, XP | [End caps and experience](../ActionBar-Winter/master.json) | Measured gryphon contacts and whole or split experience spans. Keep the buttons clear. |
| WyvernLeft, WyvernRight | [Horde C60 end caps](../ActionBar-Horde-Wyvern/README.md) | Follow the separate wing and crest paths. Protect the face, page control and first slot. |
| Tracker | [All Objectives](../QuestTracker-PrimaryHeader-C60/Weather/master.json) | Primary and C60 upper rails, above the title. |
| Chat, Sill | [Docked and floating chat](../ChatFrame1-RightRail/reference.json) | Right metal strip and lower lip on chat 1–10. Suspend motion while typing. |
| NextWindow | [Next! quest window](../../../Skycoat_Palettes/TrackerWeather.lua) | Metal bottom below the text. |
| NextH, NextV, Compass | [Next! objective strip](../../../Skycoat/ProfileNext.lua) | One gust for the run, including bare rows of compasses. A single compass uses its own arc. |

## Motion and runtime

The master lists the fronts as normalized birth, death, start position and
end position. A has three fronts. B travels backwards with four. C has four
staggered fronts and a short final wake. Each plume has its own drift and
curvature. Soft powder, two filaments and loose grains blend before the
final distance mask. The opaque area tapers near the contacts and all four
tile edges. No frame samples live UI geometry.

| State | Visible cells | Trigger |
| --- | --- | --- |
| At rest | None | Insufficient wind or snow, thaw, disabled class or lowest tier |
| Lift and cross | 1–30 | Heavy snowfall or strong wind over a cold snow deposit |
| Transfer | 31 → 0, transparent | Native loop selects another sheet from the seeded stream for that ledge |
| Pause | Current cell | Effect speed reaches zero |
| Hidden | None | Stop the animation and ignore loop notifications until shown |

[ProfileMotion](../../../Skycoat/ProfileMotion.lua) varies the duration, gain
and quiet passes for each ledge at native loop boundaries. The next motif
loads on a spare region. A late sheet costs a gust. A discarded prefetch
never counts as the last visible motif. The timing and motif streams are
independent. No Lua frame timer is added. Normal S01 snowfall keeps its
mean speed of 24 UI/s at 100% effect speed.

## Rebuild and review

Run from the repository root with Node, ImageMagick and FFmpeg available.
Use `--fit` on the export only to rebuild the PNG sources from the procedural
layers in the master. The ordinary export reads the edited PNGs.

```sh
node dev/export_storm_gusts.mjs
node --test tests/storm_gusts.mjs tests/ice_wind.mjs
python tests/run.py
node dev/preview_storm_gusts.mjs ../dist/wind-review
```

The Studio contact sheet and seven-second movie show settled snow on the left
and the same UI with W02 gusts on the right. The movie uses a dark backing,
full drift opacity and a fixed tour of A/B/C for comparison. The client
chooses the order and rate per ledge. The recording and previews stay out
of the addon ZIP.

For the client check, use Balanced or Immersive with Blowing snow enabled.
Run `/skycoat test night snow heavy` and `/skycoat temperature cold`.
Let the snow build after login. At 100% and 75% UI scale check the two
portrait arcs, north marker, narrow chat lip, partial grids and both Next!
orientations. Toggle Blowing snow, pause and resume Effect speed, hide a
frame and return to it. Return to `/skycoat live` when done.
