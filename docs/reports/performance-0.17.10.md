# Skycoat 0.17.10 · Wetter- und Lichtperformance

> Historical snapshot · [2026-12-08](../Archive.md) · See the archive for current guidance.

## Vergleich mit 0.17.9

Beide Builds wurden aus ihren ZIP-Dateien mit Lua 5.1 im gleichen simulierten HUD ausgeführt. Minimap, Blizzard-Questtracker, Spieler, Ziel und Hauptaktionsleiste waren sichtbar. Alle Szenen verwenden Seed 1729, Effektstufe 3, normale Bewegung und 120 simulierte Bilder pro Sekunde. Die Schneeläufe verwenden dasselbe starke Live-Wetter. Beim Wischtest bewegt sich der Zeiger reproduzierbar über den Tracker.

Nach zehn simulierten Sekunden Aufwärmzeit folgten je Version sieben Durchgänge zu 30 Sekunden. Die Reihenfolge der Builds wechselte nach jedem Durchgang. Die Tabelle gibt die Mediane der sieben Mittelwerte, 95. Perzentile und Einzelspitzen in Millisekunden pro simuliertem Bild an. Diese Zeiten schließen ruhende Bilder und die Testumgebung ein. Die letzte Spalte stammt aus einem gesonderten Lauf mit pausierter Garbage Collection und misst die Lua-Speicherzunahme in KiB/s.

| Szene | Mittel vorher → nachher (ms) | P95 vorher → nachher (ms) | Spitze vorher → nachher (ms) | Lua vorher → nachher (KiB/s) |
| --- | ---: | ---: | ---: | ---: |
| Klares Wetter | 0,0070 → 0,0063 | 0,0523 → 0,0508 | 0,7223 → 0,5595 | 55,76 → 1,82 |
| Starker Schnee | 0,1045 → 0,0966 | 1,1178 → 1,0352 | 1,8334 → 1,6350 | 82,16 → 7,08 |
| Starker Schnee mit Wischen | 0,2834 → 0,2405 | 1,4045 → 1,2167 | 2,0581 → 1,8080 | 213,84 → 7,92 |

Im regulären Schneetest sank die mittlere Zeit pro Frame um 7,6 %, beim Wischen um 15,1 %. Beim Wischen blieben beide Builds in allen 3.600 Frames aktiv. Der Unterschied entsteht durch die Arbeit je Frame. Eine zweite Serie mit demselben Ablauf ergab für Schnee 0,1040 → 0,0965 ms und für Wischen 0,2844 → 0,2406 ms.

Die Startparameter einer Schneeflocke und die Normalen fester Schneeablagerungen bleiben bis zur nächsten Änderung von Seed, Stationszahl oder Geometrie verfügbar. Flugphase, Wind und Clipping werden bei der Darstellung ausgewertet. In 20 Zeichendurchläufen entfielen so 180 wiederholte Normalenabfragen und 220 erneute Abfragen der festen Flugparameter. Eine eigenständige Wiedergabe von 230.000 Kollisionsabfragen verkürzte sich von 62,88 auf 58,06 ms. Alle Entscheidungen waren identisch. Weitere 250.000 künstliche Tangential-, Rechteck- und Scheibentests deckten die Grenzfälle ab.

Die Speicherwerte der Einzeltests betreffen bereits vorbereitete Arbeitsbereiche. Neu sichtbare Widgets, die erstmalige Bereitstellung einer Effekttextur und die Erweiterung von Puffern können weiterhin Speicher beanspruchen. Der Lua-Test misst dabei auch simulierte Widget-Methoden. Die Alphaschwelle und der Aufwärmzustand wirken sich auf die Anzahl sichtbarer Regionen aus.

## Vergleich nach 60 Sekunden Aufwärmzeit

Eine weitere Serie mit sieben Läufen pro Build erfasste die länger laufende Szene. Die Speicherzunahme sank bei klarem Wetter von 52,95 auf 1,63 KiB/s, bei Schnee von 77,33 auf 2,16 KiB/s und beim Wischen von 211,02 auf 2,49 KiB/s. Der Wischtest lag im Mittel bei 0,2785 → 0,2393 ms pro Frame, sein P95 bei 1,4018 → 1,2102 ms. Die mediane Einzelspitze sank von 1,9839 auf 1,7788 ms. Ein separater Einzellauf der neuen Version enthielt einen Wisch-Frame mit 4,1449 ms. Die Zeit eines einzelnen Frames kann auch durch den Testprozess und das Betriebssystem beeinflusst werden.

## Abgleich mit der Entwicklungsanweisung

| Paket | Umsetzung und Prüfung |
| --- | --- |
| A.1 · Wischkollision | Die Innenflächen berechnen das Rechteck des Maussegments und den jeweiligen Skalierungsfaktor einmal je Strich. Nur überlappende, sichtbare Effektflächen durchlaufen die genaue Texelprüfung. Acht Striche außerhalb der bemalten Bereiche lösten vormals 264 Detailprüfungen aus, jetzt keine. |
| A.2 · Masken und Minimap | `bit.band` beziehungsweise `bit32.band` prüft die Deckungsmaske. Der arithmetische Ersatz findet im Test denselben ersten Texel. Die exakte Entfernung zum Minimap-Rand wird erst nach der Bogen- und Kompassfreigabe berechnet. |
| A.3 · Partikel und Glanz | Eine linear interpolierte Tabelle mit 512 Intervallen bildet die Bewegungshüllkurve ab. Feste Winkel behalten Sinus und Kosinus an der Zeichenposition. Bei 20 Änderungen von Ablagerungen entfielen im Test alle erneuten Winkelberechnungen für feste Minimap-Positionen und Glanzlichter. |
| A.4 · Widget-Aufrufe | Position und Größe werden mit dem zuletzt tatsächlich gesetzten Wert verglichen. Vier kleine Änderungen führten zu je einem `SetPoint` und `SetSize`. Der deterministische Fünf-Sekunden-Loop verwendet exakte Positionen für die nahtlose Wiederholung. Sichtbarkeit wird bei Wischen und Zeichnen im selben Tick geteilt. |
| B.1 · Zeitbudget | Modell-Nachlauf, Layoutabfragen und das Einlesen des lokalisierten Klimakatalogs prüfen eine gemeinsame Frist vor jeder Arbeitseinheit. Sie beträgt 1,5 ms außerhalb des Kampfes und 0,8 ms im Kampf. Bevorzugte Uhr ist `debugprofilestop`, gefolgt von `GetTimePreciseSec` und `GetTime`. Langsame Einzelaufrufe können die Frist überschreiten. Ausstehende Schritte behalten Reihenfolge, Zeitabschnitt und Klima. Im Test kostete ein Modellschritt 0,4 ms. Außerhalb des Kampfes begannen vier Schritte, im Kampf zwei. |
| B.2 · Mausbewegung | Wege unter zwei UI-Einheiten werden zusammengefasst. Der nächste angenommene Strich beginnt am letzten angenommenen Punkt. Die bestehende Grenze von 45 Zeigerabfragen pro Sekunde bleibt wirksam. Ein verdeckter Strich oder ein Maßstabwechsel setzt den Startpunkt neu. Beim ersten sichtbaren Sprühstoß fällt die einmalige Reservierung von 21,19 KiB weg. Der Speicher für höchstens 30 Partikel wird bei aktivem Wischen und normaler Bewegung für die sichtbare Kante vorbereitet. |
| C.1 · Geometrie | Gerade Abschnitte und Windbahnen speichern Länge, Kehrwert, Tangente und Normale. Kreisbögen behalten ihre exakte Kurve. Bei 2.048 Sandwind-Zeichnungen sank die Zahl der Quadratwurzeln von 13.000 auf 2.149. Beide Builds reichten die gleichen 12.522 Vierecke ein. |
| C.2 · Arbeitsspeicher | Clip-Intervalle, Abflusswellen, eintreffende Wasserpakete sowie Windstationen verwenden eigene wiederverwendbare Arbeitsbereiche. Öffentliche Geometrieabfragen liefern unabhängige Ergebnisse. Die Speicherzunahme für 512 aktive Abflussschritte sank von 1.135,45 auf 0,00 KiB. |
| D.1 · Addon-Adapter | Einzelmeldungen, Hindernislisten und pro Anbieter gehaltene Beschreibungen werden wiederverwendet. Verschachtelte Aufrufe, abgemeldete Anbieter und unlesbare Hindernisse sind getestet. 500 aufgewärmte Scans sanken von 492,19 auf 0,00 KiB. Die unabhängigen Beschreibungen kosteten im isolierten CPU-Test rund 3,2 µs zusätzlich pro verschachteltem Scan. |
| D.2 · Einheiten und Leisten | Größen und Frame-Bäume werden bei Layout-, Größen- und Sichtbarkeitsänderungen erneuert. Eine Prüfung des aktuellen Maßstabs je Geometrieabfrage erfasst auch lautlose Änderungen eines übergeordneten Frames. 100 Spieler-/Ziel-Abfragepaare sanken von 1.539,06 auf 0,00 KiB. 100 Prüfungen der Hauptleiste sanken von 4.639,06 auf 0,00 KiB, bei der C60-Endkappe von 500,00 auf 0,00 KiB. 100 vollständige XP-Geometrieabfragen sanken von 2.789,06 auf 0,00 KiB. |
| D.3 · Klima | Der Cache berücksichtigt Karten-ID, Instanz, Zonen- und Unterzonennamen sowie widersprüchliche Instanzsignale. Vier Welt- und Zonenereignisse verwerfen das Ergebnis. 40 stationäre Abfragen sanken von 40 Karten-Metadatenaufrufen auf null. Unvollständige Kartenhierarchien werden erneut gelesen. Während des Nachladens gilt das bisher sichtbare Klima bis zum Zeitpunkt des Wechsels. |

## Darstellung und Sicherheit

Neun Szenarien umfassten Tageslicht, Schnee, Tauwetter, Regen, Sturm, Sandsturm, Schmiedehitze, Klimawechsel und den Loop. An 36 Zeitpunkten wurden die öffentlichen Modellzustände und die sichtbaren Effekttexturen des alten und neuen Builds verglichen. 12.596 sichtbare Einträge stimmten bei Anzahl, Zuordnung und Textur überein. Die größte Abweichung bei Position oder Abmessung betrug gerundet 0,04997 lokale UI-Einheiten. Die maximale Alphaabweichung lag bei 1/4096, der größte numerische Unterschied im gespeicherten Modell bei 2,22 × 10⁻¹⁶. Ein zusätzlicher Geometrievergleich prüfte 61.532 Werte in 150 Layouts. Die größte numerische Abweichung lag dort bei 6,4 × 10⁻¹⁴.

Die Tests prüfen außerdem verdeckte Kanten, gedrehte Minimap, geänderten UI-Maßstab, gesperrte Frames, geheime Werte, Edit Mode und das Wiedererscheinen von Zielen im Kampf. Bei ausschließlich aktiviertem Zielrahmen und fehlendem Ziel blieb der Haupttreiber im 30-Sekunden-Test ohne Aufrufe. Für verschobene oder neu sichtbare UI-Elemente werden die jeweiligen Schutzflächen erneut geprüft.

97 Lua-5.1-Testprogramme bestanden. Der Forever-Linter meldete in den 33 Lua-Dateien beider Addons null Fehler. Seine sechs Warnungen betrafen dieselben vier globalen Namen wie in 0.17.9, darunter optionale FrameXML-Funktionen und die vom Hauptaddon bereitgestellte Benchmark-Schnittstelle. Beide TOC-Dateien wurden für Interface 16001 geprüft. Alle 141 Dateien im ZIP und im installierten AddOn stimmen byteweise mit den Paketquellen überein.

## Nachstellen

Aus dem Repository mit Python und installiertem `lupa` ausführen.

```powershell
python tests/run.py
python dev/profile_frames.py ../dist/Skycoat-0.17.9-benchmark.zip ../dist/Skycoat-0.17.10-benchmark.zip --seconds 30 --runs 7
```

Für die Gegenprobe in WoW nach der Installation einmal `/reload` ausführen und `/skybench` öffnen. **Current scene** erfasst den aktuellen Zustand samt Wischen. **Run all three** startet die drei Tracker-Schneerenderer mit sichtbarem Schnee. **WoW Skycoat memory** meldet die Nettoänderung einschließlich Garbage Collection. **WoW Skycoat CPU in window** meldet die native Addon-CPU-Zeit, wenn Script-Profiling aktiv ist und der Client die Zähler bereitstellt. Beide Werte werden nur an den Grenzen des Messfensters gelesen. Die tatsächliche Auslastung und der Bildeindruck in WoW Forever sind Teil des Spieltests.
