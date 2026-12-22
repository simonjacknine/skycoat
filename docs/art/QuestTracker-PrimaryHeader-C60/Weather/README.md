# All Objectives · Wetter V01

Refs #5 · Die [native Ansicht](../studio-export-native.json) und die [geöffnete Ansicht](../studio-export-one-line.json) zeigen den Primärkopf von WoW Forever 1.60.1, Build 71346. Der Anker bleibt `ObjectiveTrackerFrame.Header.Background` mit 300 × 40 UI-Einheiten. Die Höhe der Questliste spielt keine Rolle. Die Registrierung verwendet die Profil-IDs `UI-QuestTracker-Primary-Objective-Header-C60` und `UI-QuestTracker-Primary-Objective-Header`. Für die zweite Atlasdatei ist die Freigabe am Client noch offen.

Die Kontaktlinien verlaufen von X = 12 bis 281 bei Y = 7 und 34,25 ab der oberen linken Ecke. Das Band von Y = 9,6 bis 31,8 bleibt für Titel, Filter und Minimieren frei. Die längsten Spitzen enden vor Y = 47 und damit vor dem Text der nächsten Zeile. Der Schutz gilt auch für die Filmbilder.

| Motiv | Auslöser | Phasen |
| --- | --- | --- |
| I01, I03 | Trockene Kälte oder Eis | Vier Reifstufen an beiden Kanten und sieben Stufen für kurze Eiszapfen unten |
| S02, R05 | Liegenbleibender Schnee und Tauwetter | Neun Stufen mit eigenen Taubildern |
| S01, W02 | Schneefall und ab Stufe 2 verwehter Schnee | Je 32 vorbereitete Bilder |
| R01, R03, R04 | Regen, Wasserfilm und Schmelzwasser | Acht Bilder für Regen und 32 für Schmelzwasser, vier Stufen für den Wasserfilm |
| W01 | Vereinzelte Eiswindböe | Ein Durchlauf aus der bestehenden Windpalette |

[Material und Masken](master.json) lassen sich mit `node dev/export_tracker_weather.mjs` exportieren. Nur `--fit` berechnet die PNG-Ebenen aus dem vorhandenen [Wintermaterial](../../PlayerFrame-Winter/material.png) neu. Die Masken kodieren Aufbau, Tauverzögerung, Nässe und Deckung in RGBA. Die [Registrierung](../../../../Skycoat_Palettes/TrackerWeather.lua) verbindet 39 lokale Texturen mit der Eiswindpalette, den [Schneeböen](../../StormGusts/README.md) und der [Regenpalette](../../Rain/README.md). Der Film `Ledge` sitzt auf beiden Kontaktlinien. Die geprüften Metallkanten von QuestTargets nutzen dieselben Streifen. Freistehende Kompasse verwenden die runden Motive mit eigenen Abständen.

`node --test tests/tracker_weather.mjs` prüft Schutzflächen, Texturformat, Filmzellen und die sichtbare Fläche der Phasen. `python tests/run.py` prüft die tatsächliche TOC, den Profilwechsel und das Ausblenden der Schichten. Offen bleibt die Sichtprüfung im Spiel bei beiden UI-Skalierungen, besonders mit eingeblendeten Minimap-Koordinaten, aktivem Filter und beim Wechsel der Questliste. Die kurzen Eisspitzen sind fest mit der Unterkante verbunden. Längere Bruchanimationen würden über die nächsten Texte laufen.
