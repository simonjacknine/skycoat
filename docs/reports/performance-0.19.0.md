# Skycoat 0.19.0 · Schneepalette im Lua-Replay

> Historical snapshot · [2026-12-10](../Archive.md) · See the archive for current guidance.

Bei starkem Schnee sank die mittlere CPU-Zeit pro simuliertem Bild von 0,149–0,151 ms für den alten Questtracker auf rund 0,0025 ms für einen vorbereiteten Teststreifen. Im zehnsekündigen Messfenster rief der alte Renderer 1.682 UI-Geometriemethoden auf. Der neue Renderer kam beim Abspielen mit 151 Texturwechseln und ohne Geometrieabfragen aus. Die sichtbare Schneemenge an der oberen Kante lag beim Teststreifen je nach Skalierung um 2,6 bzw. 6,3 % höher. Die Abnahme des vollständigen HUD und des Richtwerts von **1–2 % Skycoat-CPU im Spiel** steht aus. [Abnahmekriterien in #7](https://github.com/simonjacknine/skycoat/issues/7)

## CPU und Spitzen pro simuliertem Bild

Jede Zeile enthält 600 simulierte Bilder. Gemessen wurde die Prozess-CPU für den Treiber einschließlich fälliger Timer und Leerlaufbilder. P95 und Maximum geben die **verstrichene Zeit der Callback-Verarbeitung** pro Bild auf dem Testrechner an. Die Tabelle zeigt für jede Kennzahl den Median aus fünf Läufen. Das Übergangsfenster beginnt mit dem Befehl für klares Wetter und enthält dessen Verarbeitung.

| UI-Skalierung | Wetter | Renderer | CPU-Mittel (ms) | Callback P95 (ms) | Callback-Maximum (ms) |
| ---: | --- | --- | ---: | ---: | ---: |
| 0,75 | Schnee | Kontur | 0,14922 | 0,44956 | 0,66544 |
| 0,75 | Schnee | Testpalette | 0,00243 | 0,00575 | 0,02808 |
| 1,00 | Schnee | Kontur | 0,15149 | 0,45357 | 0,89598 |
| 1,00 | Schnee | Testpalette | 0,00247 | 0,00580 | 0,04077 |
| 0,75 | Schnee → klar | Kontur | 0,10106 | 0,31376 | 0,48357 |
| 0,75 | Schnee → klar | Testpalette | 0,00242 | 0,00607 | 0,04693 |
| 1,00 | Schnee → klar | Kontur | 0,10059 | 0,31189 | 0,40976 |
| 1,00 | Schnee → klar | Testpalette | 0,00245 | 0,00602 | 0,03196 |

## UI-Aufrufe und sichtbare Schneemenge

Ein separater Lauf zählt direkte Aufrufe an die nachgebildeten UI-Objekte. Die Geometriespalte enthält Größen-, Positions-, Anker-, Skalierungs-, Eltern- und Kindabfragen. Die zweite Spalte mit Lesezugriffen enthält Sichtbarkeits- und Alphaabfragen. Die Schreibspalte enthält Änderungen an Frames und Texturen einschließlich der separat ausgewiesenen `SetTexture`-Aufrufe. Die pro Messfenster ermittelten Zähler waren auf beiden Skalierungen gleich.

| Wetter | Renderer | Geometrieabfragen | Sichtbarkeit/Alpha gelesen | UI-Schreibaufrufe | Davon `SetTexture` |
| --- | --- | ---: | ---: | ---: | ---: |
| Schnee | Kontur | 1.682 | 4.104 | 53.237 | 207 |
| Schnee | Testpalette | 0 | 0 | 151 | 151 |
| Schnee → klar | Kontur | 1.664 | 3.873 | 22.502 | 33 |
| Schnee → klar | Testpalette | 0 | 0 | 144 | 118 |

Für die sichtbare Stärke erfasst der Vergleich 15 Bilder pro Sekunde. Er zeichnet Schneeablagerungen und Flocken oberhalb der Trackerüberschrift mit ihren gemessenen Positionen, Abmessungen, Ausschnitten und Deckkräften in einen 512 × 32 UI-Einheiten großen Streifen. Überlappungen fließen durch Alpha-Compositing ein. Die Summe der Pixeldeckkräfte entspricht einer Fläche in vollständig deckenden Pixeln. [Auswertung](https://github.com/simonjacknine/skycoat/blob/cd8f5195bc01a518b5599d56b2e99a949f19635f/dev/compare_profiles.py)

| UI-Skalierung | Wetter | Kontur (Pixel²) | Testpalette (Pixel²) |
| ---: | --- | ---: | ---: |
| 0,75 | Schnee | 137,32 | 140,83 |
| 1,00 | Schnee | 235,73 | 250,52 |
| 0,75 | Schnee → klar | 31,34 | 58,24 |
| 1,00 | Schnee → klar | 50,99 | 103,51 |

Der alte Tracker zeichnete im anhaltenden Schnee durchschnittlich 174,43 sichtbare Regionen einschließlich Innenflächen, Beleuchtung und Eis. Die Testpalette enthält zwei Regionen mit drei vorbereiteten Ablagerungsphasen und acht Flockenbildern. Beim Übergang blieb auf dem Teststreifen deutlich mehr Schnee sichtbar. Die Übergangswerte dokumentieren den Aufwand beider Verläufe bei unterschiedlicher sichtbarer Stärke. Formtreue, geschützte Inhalte und gleichwertige Darstellung über das gesamte HUD benötigen die freigegebenen Profile aus #5 und die Prüfung auf WoW Forever. [Produktionsmatrix](../Skycoat-Wetterpaletten-Matrix.md)

## Historische Reproduktion

Die Messung verwendet den [Testaufbau des damaligen Checkouts](https://github.com/simonjacknine/skycoat/blob/cd8f5195bc01a518b5599d56b2e99a949f19635f/docs/performance-0.19.0.md#reproduktion). Für das heutige HUD gilt die [Abnahme mit einem externen Profiler](../effect-architecture.md#ingame-messen).
