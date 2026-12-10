# Skycoat 0.19.0 · Schneepalette im Lua-Replay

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

Für die sichtbare Stärke erfasst der Vergleich 15 Bilder pro Sekunde. Er zeichnet Schneeablagerungen und Flocken oberhalb der Trackerüberschrift mit ihren gemessenen Positionen, Abmessungen, Ausschnitten und Deckkräften in einen 512 × 32 UI-Einheiten großen Streifen. Überlappungen fließen durch Alpha-Compositing ein. Die Summe der Pixeldeckkräfte entspricht einer Fläche in vollständig deckenden Pixeln. [Auswertung](../dev/compare_profiles.py)

| UI-Skalierung | Wetter | Kontur (Pixel²) | Testpalette (Pixel²) |
| ---: | --- | ---: | ---: |
| 0,75 | Schnee | 137,32 | 140,83 |
| 1,00 | Schnee | 235,73 | 250,52 |
| 0,75 | Schnee → klar | 31,34 | 58,24 |
| 1,00 | Schnee → klar | 50,99 | 103,51 |

Der alte Tracker zeichnete im anhaltenden Schnee durchschnittlich 174,43 sichtbare Regionen einschließlich Innenflächen, Beleuchtung und Eis. Die Testpalette enthält zwei Regionen mit drei vorbereiteten Ablagerungsphasen und acht Flockenbildern. Beim Übergang blieb auf dem Teststreifen deutlich mehr Schnee sichtbar. Die Übergangswerte dokumentieren den Aufwand beider Verläufe bei unterschiedlicher sichtbarer Stärke. Formtreue, geschützte Inhalte und gleichwertige Darstellung über das gesamte HUD benötigen die freigegebenen Profile aus #5 und die Prüfung auf WoW Forever. [Produktionsmatrix](Skycoat-Wetterpaletten-Matrix.md)

## Reproduktion

Aus dem Repository mit Python ab 3.11, `lupa.lua51`, Pillow und Git starten. Das Skript extrahiert den alten Kern aus Commit `02fd794082238657e481d35039b8e99667d5f89f` in ein temporäres Verzeichnis. Jeder Lauf startet eine neue Lua-VM mit demselben Testclient. Die Reihenfolge der beiden Renderer wechselt. [Lua-Replay](../dev/compare_profiles.lua) · [Testclient](../tests/client.lua)

```sh
python dev/compare_profiles.py --runs 5 --seconds 10
```

Beide Läufe verwenden Seed 1729, 19:30 Uhr, starken Schnee, kalte Luft, Effektstufe 3, normale Bewegung, beide Geschwindigkeiten bei 100 % und 60 simulierte Bilder/s. Nach zehn Sekunden Vorlauf misst ein Lauf weiter Schnee, der andere wechselt bei Messbeginn auf klar. Beim Altstand ist ausschließlich der Tracker als Wetterziel aktiv. Im Palettenlauf folgt der Streifen einem eigenen, nicht interaktiven Frame des optionalen Benchmark-Add-ons. Seine Texturen stammen aus den Schnee-Quads des alten Trackers bei Skalierung 1,0. Sie lassen sich mit `python dev/compare_profiles.py --export-strip /tmp/skycoat-teststreifen` erneut ausgeben. [Testprofil](../Skycoat_Benchmark/SnowScene.lua)

## A/B-Abnahme auf WoW Forever

1. Jeweils Kern und Benchmark-Addon desselben Builds installieren. Clientbuild, CPU-Anzeige mit ihrem Bezugswert, Profiling-Einstellung, übrige Add-ons, Auflösung, Bildratenlimit, UI-Layout und Standort protokollieren. Für den nativen CPU-Fensterwert `scriptProfile` einschalten und die UI neu laden. Falls die CPU-Schnittstelle im Client fehlt, den Eintrag `unavailable` protokollieren. Native CPU, Callback-Zeit und Client-Bildintervalle als getrennte Messgrößen führen.
2. Für den **Streifentest** auf 0,75 und 1,00 im Altstand den sichtbaren Blizzard-Questtracker als einziges Wetterziel aktivieren. Bei Effektstufe 3 und beiden Geschwindigkeiten auf 100 % `/skycoat seed 1729`, `/skycoat test 19:30 snow heavy` und `/skycoat temperature cold` verwenden. Nach zehn Sekunden Vorlauf **Current scene** für zehn Sekunden starten. Im neuen Build erzeugt **Test snow strip** in `/skybench` die vorbereitete Probe mit zehn Sekunden Vorlauf. Beide Messmodi prüfen während des Streifentests die Sichtbarkeit beider Schneeschichten und kennzeichnen einen unterbrochenen Lauf im Bericht.
3. Für die **Produktionsabnahme** dieselben nativen und unterstützten Addon-Flächen mit freigegebenen Grafiken einstellen. Bei festem Seed 1729 und gleichem Wetter die sichtbare Belegung und Bewegung an denselben Stellen per Bildpaar prüfen. Nach identischem Vorlauf `/skybench` → **Current scene** verwenden. Auf beiden Skalierungen mehrere gleich lange leichte Läufe abwechselnd aufzeichnen, zusätzlich einen Lauf im normalen Spielbetrieb. Die 1–2 % in der zuvor verwendeten CPU-Anzeige mit identischem Bezugswert ablesen. Der Prozentwert des neuen Benchmarkberichts bezieht sich ausdrücklich auf die verstrichene Zeit des Messfensters.
4. Für den Übergang die starke Schneeszene jedes Mal neu aufbauen. Nach derselben Vorlaufzeit `/skycoat benchmark 10` und `/skycoat weather clear` mit demselben Tastendruck auslösen. CPU-Fensterwert, P95 und längstes **Client-Bildintervall**, Anzahl langer Bilder sowie sichtbaren Abbau getrennt vom stabilen Schneefall protokollieren. In einem weiteren Detaillauf Modellschritte, Profilauflösungen, Wiedergabeaufrufe und tatsächliche Texturwechsel erfassen. Der Detail-Sampler prüft zusätzlich die Sichtbarkeit der Benchmark-Regionen. [Messcode](../Skycoat_Benchmark/Profiler.lua)
