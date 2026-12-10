# PlayerFrame S02 und S04 · Variante 01

Refs #5

| Feld | Stand |
| --- | --- |
| Profil | `player`, `UI-HUD-UnitFrame-Player-PortraitOn` |
| Effekt | S02, `snow` · S04, `snowlip` |
| Referenz | WoW Forever 1.60.1, Build 71346, 3840 × 2160, effektive UI-Skala 0,640, Studio-Vorschau 100 % |
| Anker | `PlayerFrame.PlayerFrameContainer.FrameTexture`, 198 × 71 UI-Einheiten |
| Leinwand | 256 × 128 px, in WoW 198 × 99 UI-Einheiten, TOPLEFT bei (0, +12) relativ zum Anker |
| Kontaktflächen | Oberer Porträtbogen und obere waagerechte Rahmenkante. Schneeüberhang nach oben. S04 sitzt am rechten Ende der Oberkante. |
| Schutzflächen | Porträt, Name, Stufenanzeige, Lebens- und Ressourcenleisten, Symbole und native Klickflächen |
| S02 Aufbau und Ruhe | Leer bei Menge 0, danach 12 Wachstumsstufen einschließlich Vollbild. Das Vollbild bleibt bei gehaltenem Schnee stehen. |
| S02 Tauen | 12 Stufen einschließlich desselben Vollbilds. Kleine, zunehmend dunklere Schneereste gehen in leer über. |
| S04 Bruch-ID | S04 V01. Fünf Wachstumsbilder, intakte Schneelippe, angerissene Schneelippe, passendes Fragment und haftender Rest. Die intakte Pose ist ab dem bruchbereiten Mengenbereich verfügbar. |
| Auslöser | Bestehender Wind- oder Sturmauslöser der Klasse `snowlip` nach aufgebauter Auflage. |
| Bahn | Von der oberen rechten Kante 32 UI-Einheiten nach rechts und 8 nach unten, 0,72 s mit 0,21 s Ausblendung. Rest und Fragment starten im Ursprung der intakten Auflage. |
| Anschluss | Der Rest bleibt am Ansatz. Zwei Restbilder folgen der sinkenden Belagsmenge und verschwinden bei null. |
| Export | `Skycoat_Palettes/Media/PlayerFrame`, RGBA-TGA, 32 Bit, gemeinsamer Ursprung |
| Client-Abnahme | V01 vor der Verfeinerung sichtbar, laut Testbericht maximal 0,1 % CPU im Test, Resize auf 150 % und 200 % sichtbar. Verfeinerte Version mit S04 im Client offen. |

Der RGBA-Master enthält die gemalte Oberfläche der ersten Variante. Die registrierten Phasen und die Bruchbilder sind daraus auf derselben Leinwand abgeleitet. Mess-JSON, Originalaufnahme und Vorschau auf der Originalaufnahme bleiben lokal.

Mit aktiviertem **Skycoat Weather Palettes** am normalen PlayerFrame per `/skycoat test night snow heavy` und `/skycoat temperature cold` bis zur vollen Auflage warten. `/skycoat weather wind` löst die Schneelippe. Danach per `/skycoat weather clear` und `/skycoat temperature mild` den Abbau prüfen. Bei zwei Größen den Ansatz, das Ablösen, die freie Bahn, den haftenden Rest und einen weiteren Wetterwechsel prüfen. `/skycoat live` beendet die Vorschau.

## Optionale Bruchstellen mit Drehung

Zwei vorbereitete Möglichkeiten sind in [Bruchoptionen.json](S04-Portraetbogen-P1/Bruchoptionen.json) beschrieben. Jede trägt Bilder für intakte Auflage, Bruchkante, Fragment, Rest und tauenden Rest sowie eine Bewegung relativ zum Anker. Die Drehung verwendet den Mittelpunkt des jeweiligen Fragments als Bezug. Positive Winkel sind im Uhrzeigersinn eingetragen. Die Bewegungswerte sind auf dem Original geprüft.

- **Punkt 1 am linken Porträtbogen** löst das linke Ende der durchgehenden S02-Auflage. Das Fragment löst sich zunächst seitlich von der Kontaktkante, dreht sich beim Abgang und fällt links am Rahmen vorbei. Die übrige Auflage bleibt am Anker.
- **Rechte Oberkante** hat zusätzlich eine vorbereitete Drehbewegung für die dort bereits getestete Schneelippe.

Für diese beiden Möglichkeiten gibt es noch keine Auswahl im Spiel. Ein späteres Ereignis kann keine Bruchstelle oder eine passende Bruchstelle wählen. Die bisherige rechte Testwiedergabe in der installierten Palette verwendet weiter die native geradlinige Translation. `prepareFlight` in `Skycoat/ProfilePlayback.lua` bindet bisher nur Translation und Ausblendung. Die Drehung um einen individuellen Mittelpunkt und die vorbereiteten Bahnabschnitte sind für diese Vorschau in der Produktionspalette beschrieben.

## Konzeptvorlage für neue Ableitungen

Die [Mastermotiv-Konzeptvorlage](Mastermotiv-Konzeptvorlage.png) beschreibt den Aufbau der Produktionsdateien. Die tatsächliche Kontaktkontur und Platzierung kommen aus der WoW-Originalaufnahme und dem Studio-Mess-JSON.

| Geplante Quelldatei | Aufgabe |
| --- | --- |
| `material.png` | Gemalte RGBA-Vollauflage. Alle Ableitungen einer Variante verwenden ihr Material und dieselbe transparente Leinwand. |
| `growth-mask.png` | Graustufen geben die Reihenfolge des Aufbaus vor. Dunkle Bereiche erscheinen zuerst, helle später. |
| `thaw-mask.png` | Eigene Graustufenfolge für den Abbau. Dunkle Bereiche tauen zuerst, helle bleiben länger als Rest sichtbar. Die Tausequenz beginnt mit derselben Vollauflage. |
| `master.json` | Leinwand, UI-Anker, Ebenen, Phasenfolge und Verweise auf die optionalen Bruch- und Bewegungsdaten. |

Kontaktkante und Ursprung bleiben in allen Wachstums- und Taubildern fest. Der Kontaktbogen zeigt 25 %, 50 %, 75 % und 100 % als Kontrollpunkte innerhalb der feineren Zwölf-Stufen-Folgen für S02. Die Masken steuern die Entwicklung der sichtbaren Masse innerhalb des Masters.

Bei Bewegungsbildern teilen Bruchkante, Fragment und haftender Rest zunächst die Leinwand und den Ursprung der Ausgangsphase. Am Ablösepunkt ergänzen Fragment und Rest die angerissene Auflage pixelgenau. Danach bewegt sich das Fragment entlang der vorbereiteten Bahn und dreht sich um seinen eigenen Drehpunkt. Die Restkante bleibt verankert und geht in ihre eigene Taufolge über. Die Bruchstellen bleiben mögliche Übergänge für eine spätere Ereignisauswahl.
