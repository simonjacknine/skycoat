# Minimap · Runder Standardring

Refs #5

[Referenzdaten für die Palettenarbeit](reference.json) · [Unveränderter Forever-UI-Studio-Export](studio-export.json)

| Bezug | Erfasste Daten |
| --- | --- |
| Skycoat | Ziel `minimap`, Layout `UI-HUD-Minimap-Frame` |
| Forever UI Studio | `minimap.cluster`, „Runde Minimap · Gesamtansicht“, fester Kompass |
| Aufnahme | WoW Forever 1.60.1, Build 71346, 3840 × 2160 px, Vorschau 100 %, effektive UI-Skala 0,640 |
| Originalaufnahme im WoW-Ordner | `_forever_/Screenshots/WoWScrnShot_121026_201335.jpg` |
| Anker für die spätere Palette | `MinimapCompassTexture` im `MinimapBackdrop`, 253 × 253 UI-Einheiten |
| Gemessene Kartenscheibe | `mapViewport`, 198 × 198 UI-Einheiten, in der Studio-Vorschau gerundet 358 × 358 px |

Der [Minimap-Adapter](../../../Skycoat/ProfileMinimap.lua) verwendet die Box der Ringtextur als Bezug. Diese umfasst transparente Pixel. Die 358 × 358 px im Messbild gehören zur zentrierten Kartenscheibe. Studio liefert dafür die Positionsdaten. Das Kartengelände fehlt in der isolierten Vorschau, wie der Export unter `sample.omissions` ausweist. Die Alpha-Kontur des Rings ist offen. Der Studio-Export meldet für `previewResolution.width` 3841, während die Bilddateien und `screenResolution.width` 3840 px ergeben. Die Rohwerte sind unverändert erhalten.

Für die spätere Palette sind Kartenscheibe und feste Kompassmarke freizuhalten. Die im Studio exportierten Button-Bounds dienen der Dokumentation. Skycoat hält die Bedienbarkeit der nativen Buttons aufrecht und verwendet sie weder als Masken noch für Kollisionen. Drehende Karte und C60-Artwork benötigen eigene Referenzen.

## Original-Screenshots

Unveränderte WoW-Forever-Aufnahmen aus dem Screenshot-Ordner (3840 × 2160, grüner Studio-Hintergrund). Die Originaldateien sind JPEGs und nicht für die verlustfreie Alpha-Rekonstruktion gedacht.

- [WoWScrnShot_121026_201335.jpg](WoWScrnShot_121026_201335.jpg)
