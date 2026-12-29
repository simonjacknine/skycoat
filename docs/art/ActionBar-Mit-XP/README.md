# ActionBar · Hauptleiste mit EXP-Leiste

Refs #5

[Referenzdaten für die Palettenarbeit](reference.json) · [Forever-UI-Studio-Originalexport](studio-export.json)

Die Aufnahme zeigt die Hauptleiste mit EXP-Leiste, beiden Greifen, Mikromenü, Schlüsselbund und Taschen. Zusatzleisten 2 und 3 sind in der Studio-Komposition ausgeschaltet. Aufgenommen in WoW Forever 1.60.1, Build 71346, bei 3840 × 2160 px, 100 % Vorschau und UI-Skala 0,640. Das Original liegt unter `_forever_/Screenshots/WoWScrnShot_121026_202555.jpg`. Der angehängte Mess-Screenshot ist 3839 × 2160 px groß.

| Bezug | Erfasste Daten |
| --- | --- |
| Studio-Gesamtbox | 2590 × 174 px, einschließlich Greifen und Bedienleisten |
| Rahmen der Hauptleiste | 572 × 56 UI-Einheiten, 12 Plätze in einer Reihe, je 45 UI-Einheiten mit 2 Einheiten Abstand |
| EXP-Rahmen in der Studio-Komposition | 1192 × 17 UI-Einheiten, 2147 × 32 px |
| EXP-Anzeige in der Aufnahme | Volle Leistenbreite mit 19 Teilstrichen, zu 47,5 % gefüllt |
| Greifen-Endstücke | Je 154 × 95 UI-Einheiten in der Studio-Komposition |

Der [ActionBar-Adapter](../../../Skycoat/Profiles/Blizzard/ProfileActionBars.lua) verwendet für die gezeigte Rahmenform `MainActionBar.BorderArt` und das Layout `UI-HUD-ActionBar-Frame-Horizontal`. Die [Endstücke](../../../Skycoat/Profiles/Blizzard/ProfileEndCaps.lua) haben je einen eigenen Anker. Der [EXP-Adapter](../../../Skycoat/Engine/ProfileBindings.lua) bindet an die `BarFrameTexture` des aktiven Statusleisten-Containers und prüft dafür die native Atlasgröße. Im Export steht die Atlasgröße 1020 × 13 neben der auf 1192 × 17 gestreckten Studio-Darstellung. Die native Ankergröße und der aktive EXP-Ausschnitt im HUD sind daher noch offen.

Aktionssymbole, Hotkeys, Bedienleisten, EXP-Füllung, Teilstriche und Tooltip bleiben für die Palettenarbeit frei. Die Alpha-Konturen und die native Abnahme sind offen.

## Original-Screenshots

Unveränderte WoW-Forever-Aufnahmen aus dem Screenshot-Ordner (3840 × 2160, grüner Studio-Hintergrund). Die Originaldateien sind JPEGs und nicht für die verlustfreie Alpha-Rekonstruktion gedacht.

- [WoWScrnShot_121026_202555.jpg](WoWScrnShot_121026_202555.jpg)
