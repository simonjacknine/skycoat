# ChatFrame1 · Rechte Außenkante

Refs #5

[Referenzdaten für die Palettenarbeit](reference.json) · [Forever-UI-Studio-Originalexport](studio-export.json)

| Bezug | Erfasste Daten |
| --- | --- |
| Skycoat | Ziel `chat`, natives `ChatFrame1` |
| Forever UI Studio | `frame.ChatFrame1.native`, „Original vermessen“ |
| Aufnahme | WoW Forever 1.60.1, Build 71346, 3840 × 2160 px, Vorschau 100 %, effektive UI-Skala 0,640 |
| Originalaufnahmen unter `_forever_/Screenshots` | `WoWScrnShot_121026_202244.jpg` und `WoWScrnShot_121026_202313.jpg`, bytegleich |
| Studio-Messbox „Gesamtes Element“ | 882 × 338 px einschließlich der linken Bedienelemente |
| Nativer Nachrichtenrahmen | 430 × 170 UI-Einheiten |
| Anker für [Winter V01](Winter/README.md) | `ChatFrame1RightTexture`, 16 × 171 UI-Einheiten in der Aufnahme, Studio-Messbox 30 × 308 px |

Der [Chat-Adapter](../../../Skycoat/Profiles/Blizzard/ProfileChat.lua) bindet Effekte an die rechte Außenkante. Ihre Höhe folgt der Fenstergröße. Nachrichten, Links, Tabs, Eingabezeile, Caret und Bedienelemente sind Schutzflächen. Die Aufnahmen zeigen das Chatfenster ohne sichtbare Eingabezeile. Andockzustand und Eingabefokus lassen sich aus den erfassten Daten nicht bestätigen. Die Zuordnung zu `Blizzard-Chat-Docked` oder `Blizzard-Chat-Undocked` und die Referenz für die jeweilige Eingabevariante bleiben offen.

Die Alpha-Kontur und die native Abnahme sind offen. Die Bilddateien sind 3840 px breit. Der gerundete Vorschauwert 3841 unter `previewResolution.width` ist im Studio-Originalexport erhalten.

## Original-Screenshots

Unveränderte WoW-Forever-Aufnahmen aus dem Screenshot-Ordner (3840 × 2160, grüner Studio-Hintergrund). Die Originaldateien sind JPEGs und nicht für die verlustfreie Alpha-Rekonstruktion gedacht.

- [WoWScrnShot_121026_202244.jpg](WoWScrnShot_121026_202244.jpg)

`WoWScrnShot_121026_202313.jpg` ist mit der verlinkten Datei bytegleich.
