# H02 · Nebel und Dunst V01

Refs #5 · Testfassung für WoW Forever 16001 · Ingame-Abnahme offen

Die erste Variante folgt den fünf bereits vermessenen Außenkanten. Das [Manifest](master.json) führt Layout, Anker, UI-Maße und Referenz je Oberfläche. Die [Konturen](../IceWind/master.json) liefern die jeweilige Box in UI-Einheiten und die Pixelmaße einer Zelle. Der Export dreht das Vorzeichen von Y für den WoW-Anker TOPLEFT um. Die acht Phasen liegen in zwei Zeilen mit je vier Zellen auf einem transparenten RGBA-Blatt. Der Pixelversatz bleibt immer (0, 0). Die drei Tiefen der Schwaden werden vorab zusammengeführt. Bruch und Ablagerung entfallen.

| Oberfläche | Sichtbare Kontur | Schutzflächen |
|---|---|---|
| PlayerFrame, TargetFrame C60 | Oberkante und Porträtbogen des jeweiligen Rahmens | Gesicht, Stufe, Name, Gesundheit und Ressource |
| Minimap | Außenbogen | Karte und Nordmarkierung |
| Minimap-Kopf | Oberkante | Zonenname ab Y 5 |
| Questtracker | Oberkante des Hauptkopfs | Titel, Schalter und Folgezeilen ab Y 9,6 |

Ein nativer FlipBook pro Fläche spielt die acht Phasen in 2,3 bis 2,8 Sekunden ab. Die Klasse `fog` folgt dem Modellwert `mist` in 32 Helligkeitsstufen. Bei null stoppt die Schleife. Die Nebelprobe nutzt die gewählte Modellstärke. Bei Regen, Schnee, Gewitter und Sandsturm beträgt der Zielwert 13, 16, 23 bzw. 65 Prozent der jeweiligen Stärke. Der Client liefert kein eigenes Nebel-Enum.

## Reproduktion

```sh
node dev/export_fog.mjs
node --test tests/fog_assets.mjs
python tests/run.py
node dev/preview_sand.mjs /tmp/skycoat-weather --transitions
```

Der Standardexport liest die fünf bearbeitbaren PNG-Blätter und erzeugt TGA und FogData.lua. `--fit` berechnet die PNGs aus den Konturen neu und überschreibt lokale Maländerungen. Die Tests prüfen die transparenten Ränder jeder Zelle, die Schutzflächen, den Übergang von Bild acht auf eins sowie Ein- und Ausblenden in allen drei Profilen.

Die Vorschau liefert ein Overlay, einen Kontaktbogen auf Studio-Grün und eine 20-sekündige MP4 mit vorgegebenen Materialwerten. Die UI stammt aus den Studio-Aufnahmen. Die native Abspieluhr wird nachgebildet. Der Film zeigt den Wechsel zu Sand, einen Richtungswechsel und das Nasswerden und Abtragen der Auflage in verkürzter Zeit.

Im Client mit `/skycoat test day fog heavy` beginnen, anschließend `/skycoat weather clear` wählen. Bei normaler Simulationsgeschwindigkeit sollte der Dunst nach rund 14 Sekunden verschwunden sein. Lesbarkeit, Schleifenübergang und Ausblenden bei UI-Skala 0,75 und 1,00 prüfen. Mit `/skycoat live` zurückkehren.
