# ActionBar · EXP-Leiste und ActionBar 3 rechts

Refs #5

[Referenzdaten](reference.json) · [Forever-UI-Studio-Originalexport](studio-export.json) · [Vergleichsansicht mit ActionBar 2 links](../ActionBar-Mit-XP-Und-Bar2-Links/README.md)

Die Studio-Komposition zeigt ActionBar 3 als rechte horizontale Zusatzreihe oberhalb der durchgehenden EXP-Leiste. ActionBar 2 ist ausgeschaltet. Aufgenommen in WoW Forever 1.60.1, Build 71346, bei 3840 × 2160 px, 100 % Vorschau und UI-Skala 0,640. Das Original liegt unter `_forever_/Screenshots/WoWScrnShot_121026_202944.jpg`.

| Bezug | Erfasste Daten |
| --- | --- |
| Studio-Gesamtbox | 2590 × 218 px, gleiche Maße wie bei ActionBar 2 links |
| Rahmen der Hauptleiste | 572 × 56 UI-Einheiten |
| EXP-Rahmen in Studio | 1192 × 17 UI-Einheiten |
| Raster der ActionBar 3 | 562 × 45 UI-Einheiten, 12 Plätze mit je 45 UI-Einheiten und 2 Einheiten Abstand |
| Studio-Box der einzelnen Slot-Rahmen zusammen | 568 × 51 UI-Einheiten |

Der [ActionBar-Adapter](../../../Skycoat/Profiles/Blizzard/ProfileActionBars.lua) verwendet für die horizontal angeordnete Zusatzleiste das Layout `Blizzard-ActionBar-Horizontal` mit `MultiBarBottomRight` als Anker. In Studio beginnt die rechte Reihe 584 UI-Einheiten weiter rechts als ActionBar 2 in der Vergleichsansicht. Die [EXP-Bindung](../../../Skycoat/Engine/ProfileBindings.lua) bestimmt den aktiven Ausschnitt im Client separat. Die volle EXP-Leiste in der Studio-Ansicht belegt nur den gezeigten Vorschauzustand.

Die Alpha-Konturen und die native Abnahme bleiben offen.

## Original-Screenshots

Unveränderte WoW-Forever-Aufnahmen aus dem Screenshot-Ordner (3840 × 2160, grüner Studio-Hintergrund). Die Originaldateien sind JPEGs und nicht für die verlustfreie Alpha-Rekonstruktion gedacht.

- [WoWScrnShot_121026_202944.jpg](WoWScrnShot_121026_202944.jpg)
