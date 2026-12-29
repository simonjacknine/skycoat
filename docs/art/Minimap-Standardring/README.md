# Minimap · Runder Standardring

Refs #5

[Referenzdaten für die Palettenarbeit](reference.json) · [Unveränderter Forever-UI-Studio-Export](studio-export.json)

| Bezug | Erfasste Daten |
| --- | --- |
| Skycoat | Ziel `minimap`, Layout `UI-HUD-Minimap-Frame` |
| Forever UI Studio | `minimap.cluster`, „Runde Minimap · Gesamtansicht“, fester Kompass |
| Aufnahme | WoW Forever 1.60.1, Build 71346, 3840 × 2160 px, Vorschau 100 %, effektive UI-Skala 0,640 |
| Originalaufnahme im WoW-Ordner | `_forever_/Screenshots/WoWScrnShot_121026_201335.jpg` |
| Anker der Winterpalette | `MinimapCompassTexture` im `MinimapBackdrop`, 253 × 253 UI-Einheiten |
| Gemessene Kartenscheibe | `mapViewport`, 198 × 198 UI-Einheiten, in der Studio-Vorschau gerundet 358 × 358 px |

Der [Minimap-Adapter](../../../Skycoat/Profiles/Blizzard/ProfileMinimap.lua) verwendet die Box der Ringtextur als Bezug. Diese umfasst transparente Pixel. Die 358 × 358 px im Messbild gehören zur zentrierten Kartenscheibe. Studio liefert dafür die Positionsdaten. Das Kartengelände fehlt in der isolierten Vorschau, wie der Export unter `sample.omissions` ausweist. Die Alpha-Kontur des Rings ist offen. Der Studio-Export meldet für `previewResolution.width` 3841, während die Bilddateien und `screenResolution.width` 3840 px ergeben. Die Rohwerte sind unverändert erhalten.

Die Winterpalette hält Kartenscheibe und feste Kompassmarke frei. Die im Studio exportierten Button-Bounds dienen der Dokumentation. Skycoat hält die Bedienbarkeit der nativen Buttons aufrecht und verwendet sie weder als Masken noch für Kollisionen. Drehende Karte und C60-Artwork benötigen eigene Referenzen.

## Winterpalette am festen Standardring

Die [Winterpalette](Winter/README.md) setzt die fünf Wettersituationen der [Konzeptgrafik](../concepts/skycoat_minimap_concept.jpg) mit vier Schneesilhouetten um. Die obere Gebietsleiste nutzt die separat vermessene Grafik `ui-hud-minimap-header-button` mit 152 × 23 UI-Einheiten und erhält das passende Motiv. Der Gebietsname bleibt frei. Wind kann die äußere Schneelippe links oder rechts lösen. Die lange Eisspitze löst sich unten und die Eisscholle rutscht am rechten Außenbogen ab. [Ebenenmaster und Zustandsraster](Winter/master.json) · [Lua-Profile](../../../Skycoat_Palettes/Blizzard/MinimapWinter.lua). Offline geprüft, Sicht- und Bedienprüfung im Spiel offen.

## Lose Schneepartikel

Die [erste Partikelpalette](particles.json) nutzt zwei vorbereitete Bahnen an den Außenseiten des festen Rings. Die Kompassmarke und Kartenscheibe bleiben frei. [Export, Steuerung und Prüfschritte](../particles.md). Die Prüfung im Client ist offen.

## Original-Screenshots

Unveränderte WoW-Forever-Aufnahmen aus dem Screenshot-Ordner (3840 × 2160, grüner Studio-Hintergrund). Die Originaldateien sind JPEGs und nicht für die verlustfreie Alpha-Rekonstruktion gedacht.

- [WoWScrnShot_121026_201335.jpg](WoWScrnShot_121026_201335.jpg)
