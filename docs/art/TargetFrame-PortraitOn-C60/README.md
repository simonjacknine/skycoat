# TargetFrame · Standardrahmen mit Porträt (C60)

Refs #5

[Winterpaletten V01–V04 und Prüfablauf](Winter/README.md) · [Referenzdaten für die Palettenarbeit](reference.json) · [Unveränderter Forever-UI-Studio-Export](studio-export.json)

| Bezug | Erfasste Daten |
| --- | --- |
| Skycoat | Ziel `target`, Layout `UI-HUD-UnitFrame-Target-PortraitOn-C60` |
| Forever UI Studio | `target.native`, „Nativer Gesamtzustand“ |
| Aufnahme | WoW Forever 1.60.1, Build 71346, 3840 × 2160 px, Vorschau 100 %, effektive UI-Skala 0,640 |
| Originalaufnahme im WoW-Ordner | `_forever_/Screenshots/WoWScrnShot_121026_201627.jpg` |
| Anker der Winterpalette | `TargetFrame.TargetFrameContainer.FrameTexture`, 194 × 68 UI-Einheiten |
| Studio-Messbox „Gesamtes Element“ | 368 × 140 px, `TOPLEFT` bei (1736,40 / 1010,70) px |

Der [TargetFrame-Adapter](../../../Skycoat/Profiles/Blizzard/ProfileTarget.lua) ordnet den erfassten Atlas `UI-HUD-UnitFrame-Target-PortraitOn` über die Texturdatei-ID `8036209` dem C60-Layout zu. Die Rahmen-Textur ist nativ im 232 × 100 UI-Einheiten großen Container zentriert. Die Studio-Messbox umfasst zusätzlich sichtbare Teilregionen bis zur Stufenanzeige. Ihre Pixelwerte beschreiben die Position in der Aufnahme.

Studio konnte in der Vorschau je eine Region der Lebens- und Ressourcenleiste sowie eine kontextabhängige Region wegen geschützter Clientwerte nicht erfassen. Das runde Porträt bleibt in der Aufnahme leer. Die Alpha-Kontur und die native Abnahme sind offen. Die Bilddateien und `screenResolution.width` ergeben 3840 px. Der gerundete Vorschauwert `previewResolution.width` von 3841 bleibt im Originalexport erhalten.

## Original-Screenshots

Unveränderte WoW-Forever-Aufnahmen aus dem Screenshot-Ordner (3840 × 2160, grüner Studio-Hintergrund). Die Originaldateien sind JPEGs und nicht für die verlustfreie Alpha-Rekonstruktion gedacht.

- [WoWScrnShot_121026_201627.jpg](WoWScrnShot_121026_201627.jpg)
