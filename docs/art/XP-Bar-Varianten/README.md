# XP-Leiste · Mastervorlagen

15. Dezember 2026 · Refs #5 · [Übersicht](Uebersicht.png) · [Maße und Quelldateien](master.json)

Die XP-Leiste bleibt in allen vier Aufnahmen durchgehend sichtbar. Die Auswahl der **Wetterfläche** folgt der Belegung über der Leiste. Türkis markiert die freie Kante für Schnee und Reif. Orange markiert die reservierte Hälfte sowie die Umrisse von Fortschrittsanzeige und Tasten. Die helle Mittellinie trennt die beiden Hälften.

| Eingeblendete Zusatzleiste | Vorlage | Wintermotiv in Pixeln | Messung |
| --- | --- | --- | --- |
| Keine | [Volle Breite](XP-Full.svg) | 0 bis 1023 | [Messbild](Full/measurement.png) · [JSON](Full/studio-export.json) |
| 2 links | [Rechte Hälfte](XP-Right.svg) | 512 bis 1023 | [Messbild](Right/measurement.png) · [JSON](Right/studio-export.json) |
| 3 rechts | [Linke Hälfte](XP-Left.svg) | 0 bis 511 | [Messbild](Left/measurement.png) · [JSON](Left/studio-export.json) |
| 2 und 3 | [Beide Seiten belegt](XP-Covered.svg) | Keine XP-Auflage | [Bildkontrolle](Covered/WoWScrnShot_121526_102719.jpg) |

![Die vier Belegungen im Vergleich](Uebersicht.png)

## Im Ebeneneditor

Die SVGs zusammen mit ihren Bildordnern und dem Nachbarordner `ActionBar-Winter` öffnen. Jede Ansicht zeigt denselben 2000 × 200 px großen Ausschnitt ab (960, 735) im 4K-Original. Die Positionsangaben in der SVG gleichen die unterschiedlichen Beschnitte der Messbilder aus. Die Quelldateien bleiben unverändert.

- **01–04** enthalten die verfügbaren Studioaufnahmen auf Grün, Schwarz und Weiß sowie das Messbild. Für einen Vergleich die gewünschte Ebene über dem grünen Original einschalten.
- **05–06** zeigen optional den vorhandenen Reif I01 oder Schnee S02 aus V01. Zum Betrachten die Ebenen 08 und 09 ausblenden.
- **07** enthält die leere, auf die freie Kante begrenzte Zeichenebene. Das gemeinsame Motiv in der Vollansicht anlegen. Die beiden Hälften behalten ihre Position und werden an der Mitte geteilt. Nur eigenes Wetter auf transparentem Grund exportieren.
- **08–09** kennzeichnen Schutzflächen, die Projektion des Spielrahmens und das freie Band. Füllstand, alle 19 Teilstriche, Fortschrittstext, Tasten und Tooltips frei halten.

Die vierte Ansicht hat nur Vergleichs- und Hilfsebenen. Ihre Hilfslinien stammen aus den beiden Einzelansichten. Die untere Tastenreihe stimmt in allen drei Aufnahmen positionsgenau überein. Für die Kombination liegt aus dieser Serie kein eigener JSON-Export vor.

## Messgrundlage

Forever UI Studio · `actions.modular` · WoW Forever 1.60.1 · Build 71427 · 3840 × 2160 · Vorschau 100 % · UI-Skala 0,640. Studio kennzeichnet den Build als unbestätigt.

Der ausgewählte Hintergrund `xpTrack` misst 1189 × 14 UI-Einheiten. Der im Studio gestreckte Rahmen `xpFrame` misst 1192 × 17. Skycoat bindet das Wetter an die zentrierte Textur `BarFrameTexture` des aktiven XP-Containers. Der im Export enthaltene Atlas `UI-HUD-ExperienceBar-Frame` misst **1020 × 13**. Die beiden Hälften sind je 510 UI-Einheiten breit.

| Vorlage | Versatz des Messbilds zum Original in px | Bereich von xpTrack im Original in px | Berechneter Atlasursprung in px |
| --- | --- | --- | --- |
| Voll | +4, +2 | [1141, 2771) × [806, 826) | (1258,276 / 807,716) |
| Rechts | +1, +1 | [1141, 2771) × [822, 842) | (1258,276 / 824,152) |
| Links | +81, +82 | [1141, 2771) × [822, 842) | (1258,276 / 824,152) |

Für ganzzahlige Grenzen gilt `captureRange`. Bei der 4K-Simulation ergibt sich die ungerundete Bildschirmposition aus `previewOriginPx + previewPx × simulation.fitScale`. Der Faktor 0,76093757 führt zu rund 1,36969 Bildpixeln je UI-Einheit. Den Atlas auf die Mitte von `xpFrame` legen. Sein Ursprung liegt im Studio 86 UI-Einheiten rechts und 2 unterhalb der linken oberen Rahmenecke.

In den Vorlagen wächst Y nach unten. Das 1024 × 16 px große Wintermotiv liegt relativ zum Atlas zwischen Y = −5 und −1,25. Die Fortschrittsfläche beginnt bei −1. Der Abstand beträgt 0,25 UI-Einheiten. Die halben Motive sind echte Ausschnitte von je 512 × 16 px. Die Schneebänke laufen zur Mitte auf eine dünne Schicht aus. Bei unverändert 16.384 Bildpunkten pro Vollmotiv stehen für die Höhe jetzt doppelt so viele Zeilen zur Verfügung.

Bei einer im Spiel auf **1192 × 17** gestreckten `BarFrameTexture` belegt jede Hälfte 596 UI-Einheiten. Die Vorlage zeigt das Quellmotiv von Y = −3 bis +0,75 relativ zur oberen Rahmenkante. Skycoat hält die Kontaktkante bei +0,75 fest und zeichnet Schnee 14, Reif 6 und Schneefall 38 UI-Einheiten weit nach oben. Die Füllung beginnt bei +1. Die [Animationsvorlage](../WinterHarmony/master.json) enthält für jede freie Breite einen eigenen Flockenverlauf.

Bei sichtbarer XP-Leiste bleibt in allen vier Varianten nur die Hauptleiste (Leiste 1) wetterfrei. Die Zusatzreihen 2 und 3 tragen jeweils eigenes Wetter. Sind beide sichtbar, pausiert das XP-Wetter.

## Prüfstand

Für die beiden Einzelreihen liegen schwarze und weiße JPEGs vor, für die volle und die gemeinsam belegte Ansicht jeweils Grün und Weiß. Die JPEGs eignen sich für den Positionsvergleich. Verlustfreie Alphakonturen und die Bestätigung der Atlasposition im normalen HUD bei UI-Skala 0,75 und 1,00 bleiben offen.

Die Projektion folgt dem vorhandenen Wintermaster und der XP-Bindung. Im Repository prüft `node --test tests/assets/xp_reference.mjs` Quellen, Positionen, Ausschnitte und die inaktive Kontrollansicht. Die Vorlagen bleiben außerhalb der Addon-Ordner.
