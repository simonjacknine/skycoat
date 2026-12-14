# Winter harmony · Refs #5

Build 71346. Offline reference pass for the active native profiles. In-game verification pending at 0.75 and 1.00. No release approval.

| Profile and measurement | Concept in ../concepts | Production pass |
| --- | --- | --- |
| PlayerFrame-Winter and TargetFrame-PortraitOn-C60, PortraitFrost apertures | skycoat_playerframe_concept.jpg | I01 patchy, clear eyes and level, 12 growth and thaw stages. S01 flurries around the portrait and rail. |
| Minimap-Standardring, header and three measured controls | skycoat_minimap_concept.jpg | S01 on the top arc, top lip and buttons. Leave dial, time, counters and labels clear. |
| ActionBar-Winter and ActionBar-Vertikal | skycoat_actionbar_concept.jpg | S01 on main, grid heads, exposed columns, end caps and XP spans. Keep off keys and icons. |
| [Horde end caps](../ActionBar-Horde-Wyvern/README.md) | skycoat_actionbar_concept.jpg | S01 over five separate contacts per side. Keep the wings open. |
| QuestTracker-PrimaryHeader-C60, Next and ChatFrame1-RightRail | skycoat_questtracker_concept.jpg | S01 over the title edge, compass, side and sill. Chat lower edge from ChatFrame1BottomTexture in studio-export.json, 439 × 16 at (2, 164) for the 430 × 170 owner. Keep within y 6.25–15.75, exclude controls and hide sill on edit. |

One continuous S01 loop per existing contact, native FlipBook and seeded gust offsets. No fracture on the new precipitation or glass. Existing I04, I05 and S04 releases keep their contact poses. Use soft white ridges over blue shadows, clear circular faces and gravity-aligned tips from concepts 01–04. Chat, Next and Target use the corresponding family for material direction, not as a substitute for their own anchors. Vertical bars reuse the existing provisional grid. Source captures stay out of packages.

The S01 reference travels at 24 UI units per second at 100% effect speed. Each of the 29 sheets uses 32 cells over a nominal 2.4 seconds. Binding adjusts the duration for rendered height and scale. The phase and horizontal drift are independent of vertical speed. The player S02 banks, S04 fragments and R05 thaw sequence share a baked white highlight curve. All 490 exported player textures retain the previous alpha masks.
