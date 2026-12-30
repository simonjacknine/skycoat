# Wetter und Licht in Skycoat 0.17.6

> Historical snapshot · [2026-12-08](../Archive.md) · See the archive for current guidance.

Der Vergleich verwendet die Test-ZIPs 0.17.5 und 0.17.6 mit Lua 5.1. Im starken Schneesturm von 0.17.5 liefen im 30-Sekunden-Fenster 4.500 Treiberaufrufe. Jede der neun sichtbaren Außenkanten zeichnete 563-mal. Dazu kamen die Innenflächen von Minimap und Questtracker. Optionen, Sichtbarkeit und Bindung waren bereits zentral organisiert. Unnötige Arbeit entstand innerhalb dieser Zeichnungen und bei der Materialfortschreibung.

## Welche Arbeit entfällt

* Bei 100 Zeichnungen eines unveränderten Questtrackers mit Schnee rief dessen Innenfläche die interne Texturfunktion zuvor 10.400-mal auf. Mit denselben Eingängen waren es null Aufrufe. Licht, Schneekruste, Nässe und Partikel prüfen ihre Eingänge unabhängig. Wischen, Layoutwechsel und Verbergen verwerfen den betroffenen lokalen Zustand.
* Bei 600 identischen Regenzeichnungen auf zwei Außenkanten sanken die Stichproben für Effektvarianten von 20.100 auf 8.100 und die Konturabfragen von 22.500 auf 10.500. Regenauslässe verwenden die vorbereitete Geometrie. Bewegte Tropfen behalten ihre Flugbahn, während sich ein stabiler Belag über seine vorhandenen Texturregionen darstellen lässt.
* In 1.200 klaren Modellschritten wurden zuvor je 48.000 Aufrufe für Wachstum und Abbau auf leeren Standorten gezählt. Beide entfielen. Der Modellvergleich umfasste 684 gespeicherte oder laufende Zustände einschließlich unterbrochener Wetterwechsel, Dämmerung, Temperaturwechsel, Wiedereinlesen und Loop-Vorschau. Die geprüften Werte stimmten mit 0.17.5 überein.
* Das Lichtziel wird bei geänderter Tageszeit oder geändertem Tagesflag neu berechnet. Der Übergang beginnt mit der gerade dargestellten Beleuchtung. Nach dem Einpendeln ruht die Berechnung bis zur nächsten Änderung. Das gemeinsame Materialmodell läuft weiter, wenn einzelne Rahmen verborgen sind.

## Kosten des vollständigen Builds

Je Messpaar starten beide Archive in eigenen Lua-Instanzen, mit wechselnder Reihenfolge, 150 simulierten Clientframes pro Sekunde und zehn Sekunden Aufwärmzeit. Danach werden alle fälligen Addon- und Timeraufrufe für 30 Sekunden gemessen. Die Tabelle zeigt die Mediane aus sechs Paaren pro Szene in einer separaten Messserie nach Abschluss des optischen Vergleichs. Je kleiner der Wert, desto weniger Lua-Rechenzeit benötigt eine Sekunde Spielzeit. Eine frühere Messserie ist im Messpaket ebenfalls enthalten.

| Szene | 0.17.5 (ms/s) | 0.17.6 (ms/s) | Änderung | Schnellere Paare |
|---|---:|---:|---:|---:|
| Schneesturm, Lua | 31,97 | 30,15 | -5,7 % | 6/6 |
| Simulierter Live-Schnee, Lua | 18,30 | 17,32 | -5,4 % | 6/6 |
| Regen | 35,04 | 33,09 | -5,6 % | 5/6 |
| Sand | 24,95 | 23,93 | -4,1 % | 6/6 |
| Reduzierte Bewegung | 12,62 | 11,91 | -5,7 % | 6/6 |
| Klares Wetter | 1,56 | 1,54 | -0,9 % | 5/6 |

## Darstellungsvergleich

In acht Szenen stimmten die vollständigen geprüften Texturzustände in 3.495 Momentaufnahmen mit 1.697.608 sichtbaren Regionszuständen pro Build überein. Dazu gehören Geometrie, Texturausschnitt, Farbe, Alpha und Zeichenzeitpunkt. Enthalten sind auch ein Layoutwechsel, die rotierende Minimap und reduzierte Bewegung. Bei den zusätzlichen Lua-Tracker-Prüfungen waren in beiden Schneeszenen in jedem der 4.500 Frames 10 bis 11 Flocken mit identischen Flugbahnen sichtbar. Der Native-Test prüft den Lebenszyklus nativer Animationsgruppen. Die tatsächliche GPU-Ausgabe und die CPU-Anzeige des Spielclients sind im Spiel zu messen.

## Wiederholung

Das separate CPU-Profil-ZIP enthält die Messskripte, Fixtures, Archiv-Prüfsummen, Einzelmessungen und den Installationsabgleich. Mit Python und `lupa==2.8` lassen sich im entpackten Messordner die beiden Archive mit `python audit.py extract baseline PFAD_ZUM_0.17.5_ZIP` und `python audit.py extract final PFAD_ZUM_0.17.6_ZIP` bereitstellen. Die Zeitmessung startet mit `python audit.py matrix baseline final fixed-snow-lua live-snow-lua live-clear reduced rain sand --pairs 6`.

Im Spiel nach dem Buildwechsel einmal `/reload` ausführen. In `/skybench` bei unverändertem HUD und gleicher Effektgeschwindigkeit drei 60-Sekunden-Läufe in **Mode: Lightweight** starten. **Visible snow → Lua** misst die feste Schneeszene. **Current scene** misst das laufende Spiel. Für jeden Build den Median von **Skycoat total** vergleichen.
