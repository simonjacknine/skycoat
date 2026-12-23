# H02 · Nebel und Dunst

Refs #5 · WoW Forever 16001 · Offline geprüft, Sichtprüfung im Client offen

Das [Manifest](master.json) beschreibt 21 Konturen. Sie verwenden die [gemessenen Windpfade](../IceWind/master.json) oder die im Manifest angegebenen lokalen Pfade. Die Position zählt von der linken oberen Ecke der Ankerregion in UI-Einheiten nach rechts und unten. Der Export dreht das Vorzeichen von Y für den WoW-Anker TOPLEFT um. Die Pixelmaße einer Zelle stehen in `cell`. Für alle Phasen gilt derselbe Ursprung mit Nullversatz.

## Oberfläche und Schutzflächen

| Oberfläche | H02-Konturen | Begrenzung |
|---|---|---|
| Spieler und Ziel C60 | Player, Target | Die Schwaden laufen vor Porträt, Name, Stufe und Werten weich aus. |
| Minimap und Kopf | Ring, Header | Kartenscheibe, Nordmarkierung und Zonenname bleiben frei. |
| Questtracker | Tracker, TrackerLower | Zwei getrennte Bänder am Hauptkopf. Zwischen Y 9,6 und 31,8 bleiben Titel und Schalter frei. Der Nebel greift nicht auf variable Questzeilen über. |
| Aktionsleisten | Main, Grid, Head, Flank | Die Rasteranpassung folgt vollen und gestuften Reihen sowie senkrechten Spalten. Die schmale Kante der Hauptleiste bleibt zwischen XP und Tasten. Menü und Taschen nutzen sie in Immersive. |
| Endstücke | Left, Right, WyvernLeft, WyvernRight | Eigene Konturen für die vier Skulpturen. |
| XP | XP | Nur der freie Abschnitt erhält eine Auflage. Bei zwei darüberliegenden Leisten übernehmen deren Kanten den Nebel. |
| Chat 1–10 | Sill, Chat | Obere Kante und freie rechte Schiene, angedockt und frei. Beim Tippen ruhen beide. |
| Optionales QuestTargets | NextWindow, NextH, NextV, Compass und verkleinerte Sill | Unterer Metallrand, waagerechte und senkrechte Leiste, Kompass und Auswahlkopf. |

Die Referenzen stehen pro Profil im Manifest. Für die [vertikale Leiste](../ActionBar-Vertikal/README.md) gilt weiterhin das technische Raster. Eine Bestätigung anhand einer eigenen Studio-Aufnahme steht aus.

## Bewegung

Drei Tiefen bilden einen weichen Grundschleier, eine rollende Bank und einen helleren Kamm. Die Dichte folgt weiterhin `mist`. Zonenwerte, Niederschlagsstärken und die Zeiteinstellungen des Spielers bleiben unverändert. Nebel hinterlässt keine Ablagerung und hat keine Bruchphase.

Jedes Motiv enthält 128 Phasen in acht Spalten und 16 Zeilen. Der native FlipBook läuft bei 100 % Effektgeschwindigkeit nominell 6,2–7,5 Sekunden mit höchstens 3 % Geschwindigkeitsabweichung. Die drei Varianten treffen sich an beiden Enden mit gleichem Bewegungsverlauf. Im gemeinsamen Ladepuffer blendet Skycoat die Varianten über 0,65 Sekunden und neue Dichtestufen innerhalb desselben Blatts über 0,18 Sekunden ineinander. Die Kategorie `gentle` steuert die Abtastung der Dichte. Die Einzelbilder spielt der Client unabhängig davon ab.

## Reproduktion

```sh
node dev/export_fog.mjs --fit --motion
node --test tests/fog_assets.mjs tests/motion_assets.mjs
python tests/run.py
node dev/preview_fog.mjs dist/fog
```

Der normale Export liest die editierbaren PNG-Blätter und erzeugt die TGA-Dateien in `Skycoat_Palettes/Media/Fog` sowie `FogData.lua`. `--fit` berechnet die PNGs neu und überschreibt Maländerungen. `--motion` erzeugt die Varianten V02 und V03 als BC3 unter `Media/Motion/Fog`. Die Tests prüfen auch die dekodierten Varianten, Schutzflächen, Transparenz am Zellrand, Phasenübergänge und alle Wechsel über die Schleifengrenze.

Die Vorschau verwendet die Studio-Originale und das erste Motiv bei voller Dichte. Sie liefert einen Kontaktbogen und eine MP4 mit nominellem Tempo. Mit `--still` entfällt das Video.

Im Spiel bei UI-Skala 0,75 und 1,00 mit `/skycoat test day fog heavy` mindestens zwei Schleifen beobachten. Chatfokus, Klassen-Aus, XP-Aufteilung und Leistenwechsel prüfen. Über `/skycoat weather clear` ausblenden und mit `/skycoat live` zum aktuellen Wetter zurückkehren.
