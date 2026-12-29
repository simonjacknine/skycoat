# Classic · Elite, Rare und Rare Elite

[Aufnahmen und Studio-Messungen](../README.md) · [Master V01](master.json) · [Kontaktlinien](contacts.json) · [Exporter](../../../../dev/export_bbf_materials.mjs)

## Ausrichtung

Für die Layouts `BetterBlizzFrames-Player-*` und `BetterBlizzFrames-Target-*` dient die sichtbare BBF-Region `ClassicFrame.Texture` als Anker. Der Ausschnitt der 256 × 128 großen Quelldatei umfasst die Spalten 24 bis 255 und die Zeilen 0 bis 99. Die Zielseite verwendet diesen Ausschnitt direkt. Der Spieler spiegelt die gesamte Wetterauflage einschließlich der Übergänge und des nassen Sandes. Die Studio-Aufnahmen messen beide Seiten unabhängig voneinander.

Die editierbare Quelle besteht aus dem Master, den numerischen Konturen und dem Ebenencode im Exporter. Alle RGBA-Ebenen haben 512 × 256 Pixel bei zwei Pixeln pro UI-Einheit. Der Ursprung liegt 12 Einheiten links und 14 oberhalb der Ecke der sichtbaren 232 × 100 großen Textur. Der Export übernimmt das in WoW als `TOPLEFT` mit Versatz `(-12, +14)`. Skycoat skaliert alle Ebenen gemeinsam mit dem Rahmen.

Die Messung verwendet den Übergang bei Alpha 128 der Original-PNGs von BetterBlizzFrames 2.2.5. Einträge in `contacts` bezeichnen erste und letzte Spalte, das vertikale Suchfenster und die Stärke der Auflage. Der Exporter glättet die Schneeoberkante stärker als die Kontaktlinie. Flügel und einzelne Zacken tragen getrennte Auflagen. Die mitgelieferten Spieldateien enthalten ausschließlich das Wettermaterial.

## Zustände

| Ebene | Zustände | Verhalten |
| --- | ---: | --- |
| R03 | 4 | Wasserfilm und kleine Tropfen |
| I02 | 4 | Eisglanz auf geraden Leisten |
| I01 | 6 | Eis an Leisten und Außenkontur |
| I03 | 7 | Eiszapfen unter der gemeinsamen geraden Kante. Bei belegtem Zielbereich ausgeblendet. |
| D02 und D03 | je 8 | Trockener und nasser Sand bei gleicher Materialmenge |
| S02 | 10 | Schnee auf den jeweils tragenden Flächen |

Die Reihenfolge im Master bestimmt die Ausgabe. Die vorhandene Simulation steuert die Menge. Bei null bleibt die Ebene unsichtbar, bei abnehmender Menge läuft die Folge rückwärts. Die Auflagen haben keine eigenen Bruchphasen. Niederschlag und Wind nutzen die bestehenden Bewegungsfolgen. Die getrennten HD- und Retail-Verzierungen haben andere Anker und behalten ihre bisherigen Profile.

## Reproduktion und Sichtprüfung

Vom Projektstamm aus ausführen. Für die erneute Messung und die Vorschau wird ImageMagick 7 benötigt. Für den Export reichen die gespeicherten Kontaktlinien und Node.js.

```powershell
node dev/measure_bbf_classic.mjs "C:\Games\World of Warcraft\_forever_\Interface\AddOns\BetterBlizzFrames\media\classicTextures\Original"
node dev/export_bbf_materials.mjs
node --test tests/assets/bbf_materials.mjs
node dev/previews/preview_bbf_classic.mjs .cache/BBF-Dragon --motion
```

Die Bögen `elite.png` und `rare.png` zeigen die Originalaufnahme, drei Winterstufen, Eis, Sand und Regenfilm. `contrast.png` zeigt dieselben Flächen vor Weiß und Schwarz. `growth.gif` zeigt einen verkürzten Aufbau- und Tauzyklus. Diese Offline-Vorschauen enthalten die Auflagen ohne laufende Partikel und Porträtanimationen. Für Rare Elite liegt eine eigene Alpha-Messung am BBF-Bild vor. Eine separate Studio-Aufnahme fehlt.

Im Client mit `/skycoat test night snow heavy` Spieler und Ziel vergleichen, die Zielart wechseln und die Leisten bei eingeblendeten Auren und Zaubern prüfen. Mit `/skycoat test day rain heavy` die Tropfen kontrollieren und mit `/skycoat live` die Simulation beenden.
