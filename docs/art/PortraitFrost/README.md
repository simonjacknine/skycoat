# Eisblumen auf dem Porträtglas · I01

Refs #5 · Testfassung V01 für WoW Forever 1.60.1, Build 71346. Die Studio-Aufnahmen verwenden UI-Skala 0,64 und Vorschau 100 %. Die Freigabe im Spiel steht aus.

| Profil | Referenz | Anker und Fläche in UI-Einheiten |
| --- | --- | --- |
| [Spieler](Player/master.json) · `UI-HUD-UnitFrame-Player-PortraitOn` | [Original](../PlayerFrame-S02/WoWScrnShot_121026_150811.jpg) · [Rahmenmaße](../PlayerFrame-Winter/master.json) | `PlayerFrame.PlayerFrameContainer.FrameTexture` 198 × 71, Ursprung des Glasbilds (6, 5) |
| [Ziel](Target/master.json) · `UI-HUD-UnitFrame-Target-PortraitOn-C60` | [Original](../TargetFrame-PortraitOn-C60/WoWScrnShot_121026_201627.jpg) · [Studio-Messung](../TargetFrame-PortraitOn-C60/studio-export.json) | `TargetFrame.TargetFrameContainer.FrameTexture` 194 × 68, Ursprung (127,5, 2,5) |

Beide Bilder messen 60 × 60 UI-Einheiten. Der Ursprung liegt relativ zur linken oberen Rahmenecke, Y zählt im Master nach unten. Beim Ziel ist der sichtbare Glasausschnitt gegenüber der kreisförmigen Maske leicht versetzt. Die Eisblumen folgen dem inneren Metallrand. Die Mitte und die Stufenanzeige bleiben vollständig klar. Die Schutzflächen der bisherigen Außenmotive bleiben unverändert.

## Darstellung und Steuerung

Jedes Profil hat drei per Seed ausgewählte Muster mit unterschiedlich großen, vollständig freien Bögen. Jedes Muster besteht aus einer transparenten RGBA-Ebene und einer gleich großen Maske mit 128 × 128 Pixeln. Rot steuert den Aufbau, Grün das Tauen, Blau die nassen Stellen und Alpha die Deckung. Die höchste Deckung eines einzelnen Pixels beträgt 128 von 255. Bei vollem Frost liegt die mittlere Deckung im Glas bei 7,5 bis 8 %. Die Einträge in `patches` bestimmen Dateiname, Seed-Versatz und die Position und Breite der vereisten Bögen in Grad.

| Zustand | Bild | Auslöser |
| --- | --- | --- |
| Frei | ausgeblendet | Materialmenge null |
| Aufbau | Grow1 bis Grow11 | Zunehmende Menge der Klasse `ice`, auch bei trockener Kälte |
| Stabil | Full | Oberste Stufe |
| Abbau | Thaw11 bis Thaw1 | Die Oberfläche taut. Der aktuelle Materialstand bestimmt die Stufe auch bei erneutem Frost. |

Der Bildversatz bleibt immer (0, 0). Bruch und fallende Teile gehören zu den vorhandenen äußeren Eisschichten. Die inneren Motive hängen am vorhandenen Schalter **Ice and frost** und belegen je eine zusätzliche Textur am sichtbaren Profil. Sie brauchen keine eigene Uhr und keine neue Geometrieabfrage.

## Export und Prüfung

- `node dev/export_portrait_frost.mjs` liest die editierbaren PNGs und schreibt 138 TGAs nach `Skycoat_Palettes/Media/PortraitFrost` sowie die [Lua-Daten](../../../Skycoat_Palettes/Blizzard/PortraitFrost.lua). Nur `--fit` ersetzt die Master aus den hinterlegten Parametern und dem [Wintermaterial](../PlayerFrame-Winter/material.png).
- `node --test tests/assets/portrait_frost.mjs` prüft die Abstände, Deckung und Phasen. `python tests/run.py` prüft die Registrierung, Skalierung, Sichtbarkeit, Zielwechsel, den Klassenschalter und 1.200 stabile Abfragen.
- `node dev/previews/preview_portrait_frost.mjs <Ausgabeverzeichnis>` erstellt den Vergleich und einen zehnsekündigen Zeitraffer mit den echten Lua-Phasen. Die Spalten zeigen den freien Zustand, Aufbau, vollen Frost und Abtauphase. Die originale C60-Studio-Aufnahme zeigt einen leeren Porträtausschnitt. Der separate lokale Vergleich mit Gesicht verwendet eine Spielaufnahme des Nutzers und bleibt außerhalb des Pakets.
- Offen bleiben Lesbarkeit, Klicks, Zielwechsel und Übergänge im Client bei UI-Skala 0,75 und 1,00. Der Test gilt für die normalen runden Porträts. Eliteverzierungen, alternative Layouts und Fahrzeugrahmen haben eigene Geometrien.
