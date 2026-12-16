# Wetterpartikel

[Winterpaletten im gesamten HUD](WinterHarmony/Winterpaletten.md) · S01 V02 verwendet den Flockenpinsel des Spielerrahmens auf den übrigen Kontaktflächen. Bei S04 geht ein Teil der Schneebüschel in feineren Staub über. Die Bewegungsunschärfe folgt der Bahn und bleibt bei Eissplittern kürzer als bei Schnee.

Refs #5 · erste Fassung für den PlayerFrame mit Porträt und den festen Minimap-Standardring. Offline geprüft. Die Abnahme in WoW Forever ist offen.

## Verhalten

Bei Niederschlag fallen zunächst einzelne Flocken. Ab 20 % Schnee gleiten lose Flockengruppen zusammen mit feineren Körnern am Porträtbogen und über die rechteckige Kante. Am rechten Ende der Leisten runden sie die Ecke und lösen sich weiter unten. An der Minimap laufen zwei versetzte Bahnen über den Außenring. Die volle Sichtbarkeit erreichen die Bahnen ab 72 % Belag bei voller Signalstärke. Die dauerhafte Schneemenge folgt weiterhin dem Wettermodell.

Bei kaltem, ruhigem Wetter stoppt der Transport. Wind und Sturm können auf der vorhandenen Auflage erneut Partikel in Bewegung setzen. Beim Tauen bestimmt der Schmelzwasserfluss die Stärke. Ein warmer Innenraum löst dadurch nur bei ausreichendem Restbelag Rutschbewegungen aus. Der ältere S04-Abriss der linken Schneelippe bleibt ein eigenes Einzelereignis.

Die kleineren Eiszapfen verlieren bei einer gefrorenen Randauflage über 48 % einzelne Splitter. Vier Gruppen sitzen an den Ansätzen der vorhandenen I03-Zapfen. Der Bruch der langen I03-Spitze enthält zusätzlich zwei kurze Stöße aus insgesamt 19 Splittern im einmaligen I04-Clip. Sie hängen direkt an der Ablösung und folgen ihrem gewählten Ansatz. Bild null setzt sich weiterhin exakt mit der Restkante zum Rissbild zusammen.

| Fläche | Motiv | Native Wiedergabe | Geometrie |
| --- | --- | --- | --- |
| PlayerFrame | S01 Flocken V02 | 64 Bilder in 2,40 s | [Drei Tiefenebenen über Porträt und Namensleiste](PlayerFrame-Winter/README.md#s01-v02--flocken-über-der-schneekante) |
| PlayerFrame | S04Arc und S04Rail | je 64 Bilder in 4,00 bzw. 3,65 s | [Porträtbogen und rechte Ecke](PlayerFrame-Winter/particles.json) |
| PlayerFrame | I04Chips | 64 Bilder in 4,30 s | [Unterkante](PlayerFrame-Winter/particles.json) |
| PlayerFrame | I04Fall | 16 Bilder in 0,65 s, einmalig | drei mögliche Ansätze, der Clip enthält den Splitterstoß |
| PlayerFrame | R04 Schmelzwasser | 32 Bilder in 2,40 s | acht Tropfenbahnen |
| Minimap | RingLeft und RingRight | je 64 Bilder in 4,24 bzw. 4,64 s | [253 × 253, fester Kompass](Minimap-Standardring/particles.json) |
| Aktionsleisten | S04Slide an beiden Flanken | je 64 Bilder in 3,9 s, drei Häufigkeitsstufen | [Rahmen, Zusatzleisten und senkrechte Spalten](ActionBar-Schneerutschen/README.md) |
| Greifen | LeftS04Slide und RightS04Slide | je 32 Bilder in 2,6 bzw. 2,8 s | [Außenkontur mit Pulverzerfall](ActionBar-Winter/master.json) |
| Horde-Wyvern | WyvernLeftS04Slide und WyvernRightS04Slide | je 32 Bilder in 2,6 bzw. 2,8 s | [Nacken und äußerer Flügel mit Pulverzerfall](ActionBar-Horde-Wyvern/README.md) |

Die Winterpalette verwendet den [PlayerFrame-Anker](PlayerFrame-Winter/README.md) und die [Minimap-Ringtextur](Minimap-Standardring/README.md) der Studio-Aufnahmen aus Build 71346. Alle Maße sind UI-Einheiten. Die Schutzflächen umfassen Porträt, Stufe, Name, Balken, Kartenscheibe und Kompassmarke. Die Minimap-Buttons bleiben bedienbar. Ihre Position geht weder in die Exportmasken noch in die Laufzeit ein. Andere Skins und drehende Minimap-Layouts erhalten diese Ringgrafik nicht.

## Weitere Wetterereignisse und Flächen

Das optionale Feld `split` des [Offline-Emitters](../../dev/particles.mjs) erzeugt Tochterpartikel. `after` ist die Flugzeit seit dem Ende der Kontaktkurve. Der Export berechnet Ort und Geschwindigkeit des Klumpens zu diesem Zeitpunkt und addiert die Streuung für die einzelnen Körner. Ein eigener Zufallsstrom hält die ursprünglichen Bahnen stabil. Beispiele stehen im [Master der Aktionsleisten](ActionBar-Schneerutschen/master.json).

Eine Quelle lässt sich über `SkycoatWeatherProfiles.RegisterParticleClass` für alle Ziele registrieren. Die Schlüssel von `signals` entsprechen `state.kind`, die Werte sind normalisierte Messgrößen im Wetterzustand. Ein fehlender Eintrag liefert null. Ein optionales `material` verweist auf eine vorhandene Materialklasse. Zwischen `start` und `full` steigt die Deckkraft linear mit ihrer Menge. Mit `thaw=true` ersetzt der Schmelzwasserfluss während der Tauphase das normale Signal. `fragments=true` koppelt die Ebene zusätzlich an den Bruchschalter. Die Material- und Partikelklasse lassen sich in den Wetteroptionen abschalten.

Beispiel für einen eigenen, noch zu zeichnenden Spritzwasser-Atlas bei Regen und Sturm

```lua
SkycoatWeatherProfiles.RegisterParticleClass({
    id="rainSplash", label="Rain splashes",
    signals={rain="rain", storm="rain"},
    material="rainfilm", start=.12, full=.75,
})
```

| Ereignis im Modell | Mögliche Signalquelle |
| --- | --- |
| `snow` | `fall`, `wind` |
| `rain`, `storm` | `rain`, `wind`, bei Sturm auch `charge` |
| `sand` | `blow`, `dust` |
| `fog` | `mist` |
| `wind` | `wind` |
| `frost` | `frost`, `ice` |
| `clear`, `indoors`, sonstige Zustände | z. B. verbliebene Nässe `wet` oder Schmelzwasser `melt` |

Weitere Quellen können beliebige vorhandene numerische Modellfelder auswählen. Die Zuordnung erzeugt keine neuen Wetterereignisse. Für eigene Logik bleiben `RegisterClass` und die regulären Ebenen verfügbar. Die ausgelieferte Grafik beschränkt sich auf Winter und Tauwasser.

1. Pro Layout die verifizierte Referenz, Schutzflächen und Bahnen im Ebenenmaster festhalten. `box` enthält links, oben, Breite, Höhe. Y zeigt in der Quelle nach unten. `size` ist die Zellgröße in Pixeln. `loop` enthält Spalten, Zeilen, Bildanzahl und Sekunden. Alle Zellen teilen sich den gleichen Ursprung.
2. In [particles.json](PlayerFrame-Winter/particles.json) legt `path` den Emissionspunkt oder eine kubische Bézierkurve aus Start, zwei Kontrollpunkten und Ende fest. `slide` gibt die Kontaktzeit vor. Danach bestimmen `velocity`, `spread` und `gravity` die freie Flugbahn. `at`, `duration`, `count`, `life`, `scatter`, `spin` und `radius` steuern Beginn, Emissionsdauer, Anzahl, Lebenszeit, Streuung, Drehung und Größe. Der feste Seed pro Bahn macht die Ausgaben reproduzierbar. [Pinsel](../../dev/particle_brushes.json) bestimmen Farbverlauf, Form und Facetten.
3. [Offline-Export](../../dev/export_particles.mjs) und [Emitter](../../dev/particles.mjs) verpacken die Bewegung in transparente TGA-Atlanten. Einen weiteren Masterordner in die Exportliste aufnehmen. Das Profil bindet die vorbereitete Ebene mit `palette.emitter("ID")` ein. Die TOC lädt die generierten Daten vor der [Registrierung](../../Skycoat_Palettes/Particles.lua).
4. Für einzelne Ereignisse die Partikel direkt in die Zellen des bestehenden Bruchclips zeichnen. Der [I04-Export](../../dev/export_playerframe_winter.mjs) nutzt die gleiche Berechnung ohne Schleifenperiode.

## Prüfung und Kosten

Der Treiber wertet eine Partikelklasse einmal pro Modellabfrage aus. WoW übernimmt alle Zellenwechsel als natives FlipBook. Die fünf zusätzlichen Schleifen belegen zusammen rund 12 MiB als unkomprimierte TGA-Dateien. Der PlayerFrame benötigt dafür maximal drei zusätzliche Texturen, der Ring zwei. Die Effekte ab Stufe 2 teilen den vorhandenen Geschwindigkeitsregler. Eine pausierte Simulation hält die Materialmengen fest. Die Effektgeschwindigkeit 0 pausiert die Bewegung. Ausblenden, Klassen-Aus und Layoutwechsel stoppen die betreffenden Schleifen.

Befehle im Repository-Stamm mit den [Werkzeugen der Winterpalette](PlayerFrame-Winter/README.md)

```sh
node dev/export_playerframe_winter.mjs
node dev/export_particles.mjs
python3 tests/run.py
node --test tests/particles.mjs
node dev/preview_particles.mjs /tmp/skycoat-particles --movie
```

Die Vorschau verwendet die echten Palettendateien und die Ausgaben des Lua-Treibers mit beschleunigten Wetterzuständen und emulierter nativer Wiedergabe. Die Studio-Aufnahme enthält kein Minimap-Gelände. `Overlay.png` behält den grünen Studio-Hintergrund. Die zusammengesetzte Vorschau zeigt beide Referenzen zur Kontrolle nebeneinander und in unterschiedlichen Vergrößerungen.

Für die Ingame-Abnahme bei UI-Skala 0,75 und 1,00 mit `/skycoat effect immersive`, `/skycoat test night snow heavy` und `/skycoat temperature cold` starten. Bei klarem kaltem Wetter die unveränderte Auflage prüfen, anschließend Wind und mildes Wetter testen. Auch Klassenwechsel, `/skycoat fractures off`, beide Geschwindigkeiten bei 0 %, Reload und Klicks auf der Minimap prüfen. Zuletzt `/skycoat fractures on` und `/skycoat live` verwenden. Die tatsächliche CPU- und Grafiklast lässt sich nur im Client vergleichen.
