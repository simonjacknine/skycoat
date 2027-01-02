# PlayerFrame · Winter V01

Historischer Auftrag [#5](https://github.com/simonjacknine/skycoat/issues/5) · produziert und offline geprüft · Ingame-Abnahme offen

Die [Konzeptzeichnung](../concepts/skycoat_playerframe_concept.jpg) zeigt fünf Situationen. Im leichten Frost zeichnet sich die Kontur ab. Kompakter Schnee liegt auf dem Porträtbogen und sammelt sich in den beiden Ecken der Namensleiste. Unter Tiefschnee hängen mehrere ungleich lange Zapfen in Gruppen. Wind bewegt losen Pulverschnee diagonal über die Kanten. Bei Wärme weichen die Auflagen auf und Schmelzwasser tropft an der Unterkante ab.

Die tatsächlichen Kontakte folgen der [Originalaufnahme](../PlayerFrame-S02/WoWScrnShot_121026_150811.jpg) und dem [S02-Master](../PlayerFrame-S02/master.json). WoW Forever 1.60.1, Build 71346, 3840 × 2160, effektive UI-Skala 0,640, Vorschau 100 %. Das Layout `UI-HUD-UnitFrame-Player-PortraitOn` von `player` verwendet `PlayerFrame.PlayerFrameContainer.FrameTexture` mit 198 × 71 UI-Einheiten. Die Oberkante beginnt im Screenshot bei (1718,4 / 855,35) px. Eine UI-Einheit entspricht hier 1,8 px. Die Karten im [Master](master.json) messen nach rechts und unten. Der Export dreht das Vorzeichen von Y für den WoW-Anker TOPLEFT um.

Die [Partikelbahnen](../particles.md) ergänzen den Porträtbogen, die rechteckige Kante und die Eiszapfen ab Effektstufe 2. Die [Emissionsdaten](particles.json) sind Teil des Masters. Sie steuern auch die fallenden Flocken und das Tauwasser.

## S01 V02 · Flocken über der Schneekante

Für den sichtbaren Standardrahmen mit Porträt dient Bild 02 „Kompakter Winterschnee“ der Konzeptzeichnung als Vorbild. Die Flocken ziehen in lockeren Gruppen schräg auf den Rahmen zu. Zwischen den Gruppen bleibt Luft. Vorn drehen sich einzelne helle, unregelmäßig verzweigte Flocken. Dahinter liegen kleinere, weichere Flocken und kurze durchscheinende Spuren aus Schnee. Sie verschwinden am Porträtbogen früher als an der flacheren Namensleiste. Die Verwehungen bei Sturm bleiben W02 vorbehalten.

Der [Ebenenmaster](particles.json) nutzt den oben vermessenen Anker. S01 darf links und rechts je 13 und oben 28 UI-Einheiten überstehen. Nach unten endet die Leinwand 12 Einheiten unter der Ankeroberkante. Porträt, Stufe, Name, Lebens- und Ressourcenleisten bleiben frei. Alle Ebenen teilen sich Ursprung, Raster und die [Schutzflächen](master.json). Jede Flocke blendet ein, driftet seitlich und verblasst an der Schneekante. Beim Ende des Schneefalls verschwindet S01. Die Auflage S02 behält ihre eigene Masse. Bruch ist für S01 nicht anwendbar.

Der [Export](../../../dev/player_flurries.mjs) zeichnet die drei Ebenen aus `sheets.S01.planes` in Listenreihenfolge. Für jede der 36 Bahnen stehen dort Eintrittszeit, Startposition X, seitliche Geschwindigkeit und Radius. Der gemeinsame Pinsel `flake` liefert die Farben und die Fallgeschwindigkeit von 24 UI-Einheiten pro Sekunde. Die Kurve `rim` bestimmt die Ausblendhöhe. Die Zufallsfolge für das Taumeln bleibt bei jedem Export gleich.

Jede Dichtestufe kombiniert die drei Ebenen in einem Raster mit 4 × 16 Zellen zu je 512 × 64 Pixeln. Bei voller Stärke laufen die 64 Bilder in 2,4 Sekunden. Bei leichtem Schnee verlangsamt Skycoat den Ablauf bis auf rund 68 % des Grundtempos. Die Spalte `firstDensity` im [Ebenenmaster](particles.json) gibt für jede Bahn die erste sichtbare Stufe an. Die Auswahl erfolgt nach der Berechnung von Phase und Drehung. So bleiben alle laufenden Bahnen bei dichterem Schnee erhalten.

| Stärke im Test | Bahnen pro Umlauf | Textur in `Skycoat_Palettes/Media/PlayerFrame/Winter` |
|---|---:|---|
| 1–20 % | 10 | `S01D1.tga` |
| 21–40 % | 16 | `S01D2.tga` |
| 41–60 % | 22 | `S01D3.tga` |
| 61–80 % | 29 | `S01D4.tga` |
| 81–100 % | 36 | `S01.tga` |

Der Befehl `node dev/export_playerframe_winter.mjs --snowfall-only` erzeugt die vier Teilmengen. Die Vollstufe bleibt beim Einzelexport unverändert. Die native Animation verwendet für den Wechsel dieselbe Zeitbasis und blendet die Texturen über. Die [Partikeltests](../../../tests/assets/particles.mjs) prüfen alle Zellen, die Verteilung über den Umlauf und den Erhalt der Bahnen. Die Abnahme im Forever-Client steht noch aus.

Der S03-Export übernimmt ausschließlich das gemalte Material. Die zusätzlichen weißen Zufallspixel entfielen in allen 13 Aufbau-, Voll- und Taubildern.

## Gemeinsame Winterpalette

| Effekt | Klasse | Sichtbarer Zustand |
| --- | --- | --- |
| S02 / S04 | `snow`, `snowlip` | [Fünf bestehende Konturen](../PlayerFrame-S02/README.md) mit je zwölf Stufen und gemeinsamer kühler Tönung. Ein Motiv bleibt bis zum Abtauen. Wind kann die vorbereitete linke Lippe lösen. |
| I01 | `ice` | Fünf Stufen Raureif, auch auf trockenen Kanten |
| I03 | `icefringe` | Sieben Stufen, 17 Spitzen wachsen in Gruppen am Porträtbogen und an der Unterkante. Die Kontaktlinie verbindet den äußeren Ring mit der Leiste und lässt die Mitte frei. Bei trockener Kälte bildet dichter Reif die vollständige Eiskante. Gefrorene Nässe und Schnee können den Aufbau beschleunigen. |
| S03 | `snow` | Sieben Stufen für Ecken, Seitensäume, leichte Überhänge und kleine gefrorene Spitzen |
| S01 | `snowfall` | 64 native Bilder in 2,40 s für Pulverschnee, seitlich driftende Flocken und nahe Kristalle |
| [W02](../StormGusts/README.md) | `snowdrift` | Drei Böen mit je 32 Bildern und 1,93 s Grunddauer ab Effektstufe 2. Die Verwehung setzt kalten Schnee voraus. Bei starkem Schneefall bleibt sie schwach, bei Wind oder Sturm kann sie volle Stärke erreichen. |
| R04 | `meltwater` | 32 native Bilder in 2,40 s mit acht zeitlich versetzten Tropfenbahnen |
| I03Tip / I04 | `icicle` | Ab Effektstufe 2 wächst eine weitere Spitze in zehn Stufen an einem von drei Ansätzen. Der Seed legt den Ansatz fest. |

Jeder Belag hat eine eigene Taureihe. Die höchste Stufe teilen sich Wachstum und Tauen. Die Schichten folgen der vorhandenen Materialsimulation. Bei unveränderter Kälte bleiben erreichte Auflagen erhalten. Die Last des langen Eiszapfens und die Ablösung einer losen Schneelippe haben eigene Auslöser. Die Atmosphäre folgt dem Niederschlag und der Windstärke. Ein verbliebener Tropfen kann nach dem Wiedergefrieren noch ablaufen.

### Bruch und Anschluss

Der lange Zapfen hängt am Bogen (44 / 63,5), links unter dem Balken (85 / 56) oder rechts (187 / 56). Die Position bezieht sich auf die obere Mitte seiner Leinwand. Die drei Ansätze teilen genau eine Bruchform. Bei neuer `icicleBreaks`-Seriennummer und zuvor voll sichtbarer Spitze bleiben `I04Rest` und das Fragment der ersten Zelle am gleichen Ursprung. Körper und Fragment ergeben das [Rissbild](I04Crack.png). Die ersten drei Zellen halten die Naht, danach fällt die Spitze mit Eissplittern um 64 Rasterpixel nach unten und einen nach rechts. Das sind 32 und 0,5 UI-Einheiten. Der Einmalclip umfasst 16 Zellen in 0,65 s, die letzten 0,19 s mit Ausblendung.

Die Restkante entspricht pixelgenau `I03TipGrow1`. Bei anhaltendem Frost wächst die Spitze auch ohne Niederschlag aus dem Ansatz nach. Bei Wärme bleibt ein frisch abgebrochener kurzer Rest bis zum Verbrauch der Restlast verankert. Ein längerer Zapfen schrumpft über seine Taubilder. Ein gespeicherter Bruch startet beim Laden keinen neuen Flug. Die ältere S04-Schneelippe behält ihren eigenen Restpfad.

## Quellen, Export und Prüfung

- [material.png](material.png) ist die transparente Materialvorlage aus ImageGen. Die gleichnamigen Ebenenpaare je Belag bestehen aus RGBA-Motiv und Maske mit rotem Wachstumskanal und grünem Taukanal. Das [Manifest](master.json) enthält Zeichenreihenfolge, Kontaktlinien, Schutzflächen, Varianten, Bewegungsdaten und Zustandsraster. Die Atlaszellen der Bewegungsfolgen werden mit festen Seeds vorab erzeugt.
- Der normale Export liest die bearbeiteten Ebenen, schreibt 62 TGA-Dateien einschließlich der vier zusätzlichen S01-Dichtestufen in `Skycoat_Palettes/Media/PlayerFrame/Winter` und erzeugt `PlayerFrameWinterData.lua`. Nur mit `--fit` werden die bearbeitbaren Motiv- und Maskendateien aus dem Material neu aufgebaut und überschrieben. Der Export kontrolliert die Deckung der Stufen, alle geschützten Pixelzentren, alle drei Flugbahnen und die exakte Zusammensetzung des Bruchs vor hellem und dunklem Grund.
- Die TOC lädt zuerst die fünf S02-Konturen, danach die Winterdaten und die gemeinsame Registrierung. Ab Version 1.0.6 für die manuelle Installation alle fünf Ordner aus derselben [Release-ZIP](https://github.com/simonjacknine/skycoat/releases/latest) gemeinsam unter `Interface/AddOns` aktualisieren. Dazu gehören `Skycoat`, `Skycoat_Palettes`, `Skycoat_Preview`, `Skycoat_BetterBlizzFrames` und `Skycoat_FlareUI`.
- Werkzeuge für die Offline-Prüfung sind Node.js 20+, ImageMagick 7, Python mit `lupa.lua51`, DejaVu Sans und für die MP4 FFmpeg mit libx264. Alle Befehle im Repository-Stamm ausführen.

```sh
node dev/export_playerframe_winter.mjs
node dev/export_particles.mjs
node --test tests/assets/particles.mjs
python3 tests/run.py
node dev/previews/preview_playerframe_winter.mjs /tmp/skycoat-winter 6257 --movie
```

Der 20-Sekunden-Clip verwendet absichtlich beschleunigte Modellzustände, den Lua-Treiber und die ausgelieferten TGA-Dateien. Die Vorschau emuliert die native Bildauswahl und das Ende des Fluges. Im Studio-Foto bleibt die UI erhalten, der äußere grüne Hintergrund wird für die Übersicht ersetzt. `Overlay.png` zeigt den Ausschnitt mit Originalhintergrund. Die drei Kontaktbögen zeigen die fünf Schneeformen, die Zustände und beide Pfade ab dem Bruch. Das sind Offline-Belege. Die tatsächliche Filterung, Stapelung und CPU-Last in WoW müssen im Client geprüft werden.

## Ingame-Abnahme

Bei sichtbarem Standardporträt auf UI-Skala 0,75 und 1,00 mit Effektstufe 2 oder 3 testen. Für eine reproduzierbare Szene `/skycoat seed 6257`, `/skycoat test night snow heavy` und `/skycoat temperature cold` setzen. Name, Stufe, Porträt, Ressourcen, Klicks, die drei Ansätze über verschiedene Seeds sowie die Ränder beim Abbrechen prüfen. Bei `/skycoat weather clear` und fortdauernder Kälte muss die Auflage bleiben. Für Wind `/skycoat weather wind` wählen. Für Tauen zu klarem Wetter und `/skycoat temperature mild` wechseln. Beide Geschwindigkeiten separat auf 0 % setzen und wiederherstellen, Klassen aus- und einschalten und Reload testen. Mit `/skycoat live` zurückkehren. Die native Performanceanzeige in gleicher Szene mit identischer Effektstufe vergleichen.
