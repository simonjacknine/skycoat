# ActionBar · EXP-Leiste und ActionBar 2 links

Refs #5

[Referenzdaten](reference.json) · [Forever-UI-Studio-Originalexport](studio-export.json) · [Vergleichsansicht mit EXP-Leiste](../ActionBar-Mit-XP/README.md)

Die Studio-Komposition zeigt ActionBar 2 als linke horizontale Zusatzreihe oberhalb der durchgehenden EXP-Leiste. ActionBar 3 ist ausgeschaltet. Aufgenommen in WoW Forever 1.60.1, Build 71346, bei 3840 × 2160 px, 100 % Vorschau und UI-Skala 0,640. Das Original liegt unter `_forever_/Screenshots/WoWScrnShot_121026_202706.jpg`.

| Bezug | Erfasste Daten |
| --- | --- |
| Studio-Gesamtbox | 2590 × 218 px, 44 px höher als in der Ansicht mit EXP-Leiste ohne Zusatzreihe |
| Rahmen der Hauptleiste | 572 × 56 UI-Einheiten |
| EXP-Rahmen in Studio | 1192 × 17 UI-Einheiten |
| Raster der ActionBar 2 | 562 × 45 UI-Einheiten, 12 Plätze mit je 45 UI-Einheiten und 2 Einheiten Abstand |
| Studio-Box der einzelnen Slot-Rahmen zusammen | 568 × 51 UI-Einheiten |

Der [ActionBar-Adapter](../../../Skycoat/Profiles/Blizzard/ProfileActionBars.lua) verwendet für die horizontal angeordnete Zusatzleiste das Layout `Blizzard-ActionBar-Horizontal` mit `MultiBarBottomLeft` als Anker. Die größere Studio-Box entsteht durch die einzelnen Slot-Rahmen. Die [EXP-Bindung](../../../Skycoat/Engine/ProfileBindings.lua) bestimmt den aktiven Ausschnitt im Client separat. Die volle EXP-Leiste in der Studio-Ansicht belegt nur den gezeigten Vorschauzustand.

Die Alpha-Konturen und die native Abnahme bleiben offen.

## Original-Screenshots

Unveränderte WoW-Forever-Aufnahmen aus dem Screenshot-Ordner (3840 × 2160, grüner Studio-Hintergrund). Die Originaldateien sind JPEGs und nicht für die verlustfreie Alpha-Rekonstruktion gedacht.

- [WoWScrnShot_121026_202706.jpg](WoWScrnShot_121026_202706.jpg)
