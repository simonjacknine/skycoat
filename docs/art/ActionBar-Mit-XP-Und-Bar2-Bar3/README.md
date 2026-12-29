# ActionBar · EXP-Leiste mit ActionBar 2 links und ActionBar 3 rechts

Refs #5

[Referenzdaten](reference.json) · [Forever-UI-Studio-Originalexport](studio-export.json)

Im Studio stehen beide horizontalen Zusatzleisten nebeneinander über der durchgehenden EXP-Leiste. Aufgenommen in WoW Forever 1.60.1, Build 71346, bei 3840 × 2160 px, 100 % Vorschau und UI-Skala 0,640. Die Originale `WoWScrnShot_121026_203148.jpg` und `WoWScrnShot_121026_203228.jpg` im Ordner `_forever_/Screenshots` sind bytegleich. Die angehängte Messaufnahme zeigt zusätzlich den Hinweis „Screen Captured“.

| Bezug | Erfasste Daten |
| --- | --- |
| Studio-Gesamtbox | 2590 × 218 px, gleiche Maße wie bei jeweils einer Zusatzleiste |
| Rahmen der Hauptleiste | 572 × 56 UI-Einheiten |
| EXP-Rahmen in Studio | 1192 × 17 UI-Einheiten |
| ActionBar 2 links | `MultiBarBottomLeft`, 12 Plätze auf 562 × 45 UI-Einheiten |
| ActionBar 3 rechts | `MultiBarBottomRight`, 12 Plätze auf 562 × 45 UI-Einheiten |

Maße und Koordinaten der Slots und ihrer Rahmen entsprechen den Einzelaufnahmen für [ActionBar 2 links](../ActionBar-Mit-XP-Und-Bar2-Links/README.md) und [ActionBar 3 rechts](../ActionBar-Mit-XP-Und-Bar3-Rechts/README.md). Der [ActionBar-Adapter](../../../Skycoat/Profiles/Blizzard/ProfileActionBars.lua) verwendet für jede Zusatzleiste das Layout `Blizzard-ActionBar-Horizontal` mit ihrem eigenen Anker. Die [EXP-Bindung](../../../Skycoat/Engine/ProfileBindings.lua) bestimmt den aktiven Ausschnitt im Client separat. Die volle EXP-Leiste in der Studio-Ansicht belegt nur den gezeigten Vorschauzustand.

Die Alpha-Konturen und die native Abnahme bleiben offen.

## Original-Screenshots

Unveränderte WoW-Forever-Aufnahmen aus dem Screenshot-Ordner (3840 × 2160, grüner Studio-Hintergrund). Die Originaldateien sind JPEGs und nicht für die verlustfreie Alpha-Rekonstruktion gedacht.

- [WoWScrnShot_121026_203148.jpg](WoWScrnShot_121026_203148.jpg)

`WoWScrnShot_121026_203228.jpg` ist mit der verlinkten Datei bytegleich.
