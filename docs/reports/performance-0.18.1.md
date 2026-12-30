# Skycoat 0.18.1 im Vergleich

> Historical snapshot · [2026-12-08](../Archive.md) · See the archive for current guidance.

Im starken Schneefall halbierte sich die P95-Zeit des Lua-Replays gegenüber dem in der Spezifikation genannten Ausgangsbuild `28e3615`. Die mittlere Zeit pro Bild stieg von 0,1060 auf 0,1749 ms. Gegenüber dem unmittelbar vorherigen Testbuild 0.18.0 sank die Zahl der Treiber-OnUpdates im selben Szenario von 1.800 auf 1.336, die mittlere Zeit stieg um 6 %. Der Build erreicht damit einen Teil des Leistungsziels.

## Messaufbau

Vier gepackte Builds liefen auf demselben Rechner in einem Lua-5.1-Testclient. Der feste HUD-Aufbau enthielt Spieler, Ziel, Aktionsleiste und Questtracker. Seed 1729, Immersive, beide Geschwindigkeiten bei 100 %, 19:30 Uhr und 120 simulierte Bilder/s waren für alle Builds gleich. Im Wischtest folgte der Zeiger derselben Bahn am Questtracker. Nach zehn Sekunden Aufwärmzeit wurden jeweils 15 Sekunden gemessen. Die Reihenfolge der Builds wechselte über fünf Durchläufe. Die Tabelle zeigt den Median der jeweiligen Messwerte. [Replayskript](../../dev/profile_frames.py)

Mittel, P95 und Spitze beziehen sich auf die Lua-Laufzeit pro simuliertem Bild einschließlich Leerlauf. Bei P95 lagen 95 % der Bilder eines Durchlaufs unter dem angegebenen Wert oder gleichauf. In einem separaten Speicherlauf wurde die Garbage Collection während des Messfensters pausiert. Die Allokationsrate beschreibt das Wachstum während dieses Fensters. Der Nettowert ist die Differenz des belegten Lua-Speichers nach vollständiger Collection an beiden Grenzen. Die OnUpdate-Spalte zählt Aufrufe des zentralen Treibers. Timer-Aufrufe fließen in die Zeitmessung ein.

| Szene | Build | Mittel (ms) | P95 (ms) | Spitze (ms) | Allokation (KiB/s) | Netto (KiB/15 s) | OnUpdate |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Klar | `28e3615` | 0,0064 | 0,0516 | 0,5887 | 1,68 | 0,09 | 146 |
| Klar | `ffb4baa` | 0,0066 | 0,0530 | 0,6003 | 1,68 | 0,09 | 146 |
| Klar | 0.18.0 | 0,0064 | 0,0552 | 0,5453 | 1,67 | 0,06 | 146 |
| Klar | **0.18.1** | **0,0129** | **0,0631** | **0,6854** | **2,04** | **0,06** | **623** |
| Schnee | `28e3615` | 0,1060 | 1,1704 | 1,6793 | 10,63 | 128,09 | 492 |
| Schnee | `ffb4baa` | 0,1257 | 1,4098 | 1,9553 | 10,85 | 131,24 | 492 |
| Schnee | 0.18.0 | 0,1650 | 0,5623 | 2,3140 | 11,74 | 135,98 | 1.800 |
| Schnee | **0.18.1** | **0,1749** | **0,5713** | **1,6956** | **11,97** | **136,12** | **1.336** |
| Schnee mit Wischen | `28e3615` | 0,2723 | 1,3986 | 1,8987 | 11,69 | 143,47 | 1.800 |
| Schnee mit Wischen | `ffb4baa` | 0,4113 | 1,6582 | 2,4031 | 10,60 | 127,44 | 1.800 |
| Schnee mit Wischen | 0.18.0 | 0,3183 | 1,6616 | 2,4900 | 11,38 | 130,04 | 1.800 |
| Schnee mit Wischen | **0.18.1** | **0,3314** | **1,7506** | **2,4154** | **11,38** | **130,04** | **1.800** |

Beim Wischen liegt 0.18.1 im Mittel 19 % unter dem letzten Cloud-Build `ffb4baa` und 22 % über `28e3615`. Das klare Abendwetter enthält in 0.18.1 sichtbar animierte Sterne. Bei stabiler, trockener Oberfläche aktualisiert der Treiber dafür die Opazität der Reflexionen. Der Regressionstest zählt dabei null Aufrufe des Abflussrenderers und prüft, dass einsetzender Schnee ihn wieder weckt. [Test für klare Nächte](https://github.com/simonjacknine/skycoat/blob/e0f08cbb49a7a331b380c7f0a199a5d8ba2d42cf/tests/clear_night_cadence.lua)

Im Lua-Profil des Schneetests entfielen wiederholt Instruktionsstichproben auf die Platzierung der Flocken, die Prüfung der sichtbaren Kontur und das Setzen der Texturgeometrie. Die mockbasierte Messung umfasst die Arbeit des Lua-Add-ons und der nachgebildeten UI. GPU-Zeichnung, tatsächliche WoW-Framezeiten und die CPU-Anzeige im Spiel benötigen einen Lauf im Spielclient.

## Geprüftes Paket

`Skycoat-0.18.1-benchmark.zip` enthält Skycoat und das optionale Benchmarkmodul. SHA-256 `7cad19f36bee9863f46f4ab0de44f1e011075c24d541f416ee77887dc1bc4237`. Alle 1.047 Paketdateien wurden nach der Installation mit dem ZIP verglichen. 112 Lua-Testprogramme bestanden. Die Bildprüfung bestätigte 900 sichtbare Varianten und die zugehörigen Treffermasken. [Abnahme der fünf Aufgaben](../superpowers/specs/2026-12-08-weather-effects-design.md)
