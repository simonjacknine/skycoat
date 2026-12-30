# TargetFrame · Winter V01–V04

Refs #5 · Refs #12 · Die vier Schneedecken für den normalen C60-Zielrahmen sind im Testbuild verfügbar und offline geprüft. Die Abnahme in WoW Forever ist offen.

## Motiv und Referenz

Das Profil `target` / `UI-HUD-UnitFrame-Target-PortraitOn-C60` legt eine flache Schneebank über den Namen. Am linken Leistenende und zum Porträt hin wird die Decke dicker. Rechts folgt der Überhang dem Porträtbogen. Die Schneetaschen an der Unterkante, die Zapfen und der vereiste linke Abschluss haben eigene Wachstumsphasen. Die [gemeinsame Schneekontur](../../WinterHarmony/UnitContacts.md) bestimmt die obere Decke. Die [Materialvorlage](../../PlayerFrame-Winter/material.png) liefert die Struktur der unteren Schneetaschen. Anker, Bögen, Aussparungen und Abrisskanten sind für das Ziel neu angelegt.

Die [Originalaufnahme](../WoWScrnShot_121026_201627.jpg) und der [Studio-Export](../studio-export.json) stammen aus WoW Forever 1.60.1, Build 71346, 3840 × 2160, effektive UI-Skala 0,640, Vorschau 100 %. Der [Adapter](../../../../Skycoat/Profiles/Blizzard/ProfileTarget.lua) bindet das 194 × 68 große `TargetFrame.TargetFrameContainer.FrameTexture` im 232 × 100 großen Container. Die linke obere Ecke liegt in der Aufnahme bei (1743,60 / 1010,70) px. Das entspricht 1,8 px je UI-Einheit. Im [Master](master.json) zählt Y nach unten. Beim Export nach Lua wird das Vorzeichen umgekehrt.

Die Porträtmaske hat den Mittelpunkt (157,5 / 32,5) und den Radius 28,5. Der sichtbare Stufenring unten rechts, der Name und die sichtbaren Balken sind ausgespart. Studio lieferte drei geschützte Teilregionen nicht. Die sichtbaren Kanten stammen aus der Aufnahme. Für die endgültige Konturprüfung fehlen ein belegtes Porträt und echte Statusanzeigen. Die Vorschau lässt das Porträt leer. The [elite and rare ornaments](../Elite/README.md) use separate gold, winged gold and winged silver weather contours. The silver projection still needs native visual verification.

## Vier Schneedecken

| Master | Seed für den ersten Schneefall | Silhouette | Freie Kante und Endversatz in WoW-Einheiten |
|---|---:|---|---|
| [V01](master.json) | 6257 | Flache Mitte und kräftige rechte Schulter | [Porträtbogen rechts, 47°–79°](S04-path-ui.json) · (+25,73 / −40,92) |
| [V02](V02/master.json) | 6258 | Hohe linke Wechte, Lücke über dem Namen, schmaler Bogen | [Linkes Leistenende](V02/S04-path-ui.json) · (−20,25 / −42,61) |
| [V03](V03/master.json) | 6264 | Zwei flache Kuppen über der Leiste und eine hohe Schulter am Porträt | [Porträtbogen rechts, 40°–68°](V03/S04-path-ui.json) · (+25,73 / −45,98) |
| [V04](V04/master.json) | 6269 | Breite Decke mit hoher Auflage am Übergang zum Porträt | [Linkes Leistenende](V04/S04-path-ui.json) · (−27,84 / −49,78) |

Die drei zusätzlichen Master übernehmen Anker, Schutzflächen, Zeichenreihenfolge und Zustandsraster von V01. Je Variante liegen sechs ausgerichtete Ebenen mit 512 × 256 px vor. Unter `crown` steuert `banks` die Leiste und `arc` den Porträtbogen. Beide bilden eine zusammenhängende Kontur mit einem abgerundeten Überhang links. `lip` definiert die Bruchstelle. Der Export spiegelt bei der linken Kante nur die Richtung der Flugparameter. Beide linken Bahnen führen an der Eisplatte vorbei. Die Platte hat ihren eigenen Auslöser bei Tauwetter.

Der bestehende Renderer wählt mit `snowCoverSalt=2261` einmal je Ablagerung aus den vier Formen. Der erste Schneefall mit Seed 6257 behält V01. Nur die aktive Form wird gezeichnet. I01–I05, S01, S03, lose Partikel, Wind und Tauwasser bleiben gemeinsame Schichten. Die Entscheidung, ob die Schneelippe im Live-Modus abbricht, erfolgt separat. Im manuellen Test löst eine ausreichende Böe den Bruch bei aktivierten Schaltern für jede Form aus.

## Schichten und Bruchstellen

| Schicht | Phasen und Steuerung |
|---|---|
| S01, W02, S04Slide | Fallende Flocken, verwehter Pulverschnee und abrutschende Körner links am Leistenende und rechts am Bogen. Je 32 Zellen im nativen FlipBook. Die drei [W02-Böen](../../StormGusts/master.json) liegen direkt unter den Schmelzwassertropfen. |
| S02, S03, R05 | Neun Stufen auf der oberen Leiste und am Bogen, fünf für die Ecken. Eigene Taumasken auf derselben Leinwand. Die Decke hält bei trockener Kälte. |
| S04 | Ab 75 % Auflage kann eine anschließende Böe bei Wind oder Sturm Schnee lösen. Stufen 7–9 haben pro Motiv eine eigene Riss- und Restkante. Der einmalige FlipBook-Clip umfasst 16 Zellen in 0,84 s. Die ersten drei liegen bei Nullversatz. |
| I01, I02, I05 | Je fünf Stufen Reif und Glasur. Bei einsetzendem Tauen kann sich die linke Scholle lösen. Vier Risszellen bei Nullversatz, dann Flug und Splitter. Die [Bahn](I05-path-ui.json) umfasst 24 Zellen in 1 s bis (−13,125 / −36,25). |
| I03, I04 | 16 Spitzen in sieben Wachstumsstufen. Bei belegter Unterkante übernimmt I03Compact dieselbe Stufe. Der [einzelne lange Zapfen](../../PlayerFrame-Winter/master.json) hängt bei (22 / 53,5) und übernimmt zehn Stufen, Rest und 16 Fallzellen in 0,65 s. Kleine Eissplitter haben eine eigene 32-Zellen-Folge. |
| R03, R04 | Die [Regenpalette](../../Rain/master.json) liefert vier Stufen Wasserfilm an der waagerechten Leiste und elf Ablaufbahnen für Porträt und Seiten. Ein zusätzliches Schmelzwasser-FlipBook mit 32 Zellen führt Wasser an acht vorbereiteten Stellen ab. |

Der Seed und die gemeinsame Ablagerung bleiben bei einem Zielwechsel erhalten. Ein bereits ausgelöster Bruch hinterlässt die zugehörige Restkante. Für S04 und I05 gibt es jeweils drei Reparaturbilder bei erneutem Aufbau sowie einen getrennten Weg bis zum vollständigen Abtauen. Ein neuer Bruch derselben Auflage wird beim Wechsel des Ziels oder Wetters nicht nachgeholt.

Die freie Unterkante trägt die lange Eiskante. Bei Auren unter der Leiste, sichtbarer Zauberleiste, eingeblendetem Ziel des Ziels oder unlesbarer Belegung wechselt der [Treiber](../../../../Skycoat/Engine/ProfileDriver.lua) auf `I03Compact`. Bis X = 130 bleibt die kurze Variante oberhalb von Y = 58. Am Porträt reichen einzelne Spitzen bis knapp vor Y = 72. Die lange Einzelspitze, ihr Fall, Splitter und Tropfen pausieren. Auren oberhalb des Rahmens lassen die Unterkante frei.

Größen- und Sichtbarkeitsereignisse steuern den Wechsel. Beide Konturen verwenden dieselbe Texturregion und dieselbe Wachstums- oder Taustufe. Schnee und andere Animationen laufen dabei weiter. Skycoat liest keine einzelnen Auren aus. Im Kampf kann ein vorbereiteter Zielrahmen bei unverändertem Layout weiterlaufen.

## Reproduktion

Die PNGs hier sind editierbare RGBA-Ebenen. Der Rotkanal der Materialmasken steuert den Aufbau, Grün die Taurückstände und Blau die Nässe. Das [Zustandsraster](master.json) enthält Zeichenreihenfolge, feste Anker, Bewegungsbahnen und Auslöser. `--fit` am Exporter erzeugt die Ebenen neu und überschreibt manuelle Änderungen. Der normale Export liest die vorhandenen Ebenen. Die 215 eigenen Spieltexturen (103 aus V01, 13 für die kurze Kante und je 33 pro zusätzlichem Motiv) liegen in [PortraitOnC60](../../../../Skycoat_Palettes/Media/Target/PortraitOnC60/). [Daten](../../../../Skycoat_Palettes/Blizzard/TargetWinterData.lua) und [Registrierung](../../../../Skycoat_Palettes/Blizzard/TargetWinter.lua) gehören zum Zusatzaddon `Skycoat_Palettes`.

Aus dem Projektverzeichnis mit Node, ImageMagick, Python mit `lupa.lua51` und FFmpeg ausführen.

```sh
node dev/export_target_winter.mjs
node --test tests/assets/*.mjs
python tests/run.py
node dev/previews/preview_target_winter.mjs /tmp/skycoat-target 6257 --movie
node dev/previews/preview_target_winter.mjs /tmp/skycoat-target 6258 --variants --clips
```

Der Export prüft die Rissbilder mit Rest und Fragment auf hellem und dunklem Grund. Die [Texturtests](../../../../tests/assets/target_winter.mjs) prüfen alle sichtbaren Zellen und die gemeinsamen Zapfengrafiken. Der [Lua-Test](../../../../tests/profiles/profile_target_winter.lua) deckt beide Skalierungen, Modul- und Klassenschalter, Taktwechsel, beide Geschwindigkeiten bei 0 %, Zielverlust, Auren, Kampf, Bruch und Wiederaufbau ab. Die Vorschau verwendet die vom Lua-Treiber ausgegebenen Posen und beschleunigte Wetterwerte. Der direkte Vergleich verzweigt vom selben Rest in Neuschnee und Tauwetter.

Der [Variantentest](../../../../tests/profiles/profile_target_variants.lua) prüft 300 Seeds im Live-Modell, alle zwölf Bruchzustände auf beiden Skalen und den echten Befehlsweg des Addons im Lua-Testclient. `--variants` legt Kontaktbögen auf der Studioaufnahme und mit neutralem Hintergrund an. `--clips` ergänzt zwei Videos. Das erste zeigt alle vier Wetterabläufe gleichzeitig. Das zweite stellt für jeweils zwei Motive Neuschnee und Tauwetter gegenüber. Die Szenen wechseln nach 14 Sekunden.

## Historische Messung außerhalb von WoW

### Erster Stand mit V01

Vergleich mit `Skycoat-Minimap-Winterfinal-Testbuild.zip` (SHA-256 `bd7b031ce2c61bb89be4662338828c2248589417569e4ff5ffbe8726c3a69c13`). Mit dem [heutigen Lua-Werkzeug](../../../../dev/replay_playerframe.py) lässt sich der Arbeitsstand mit dem lokalen Basispaket im aktuellen Verzeichnis vergleichen.

```sh
python dev/replay_playerframe.py Skycoat-Minimap-Winterfinal-Testbuild.zip --with-minimap --with-target
```

PlayerFrame, Minimap und Gebietsleiste liefen in beiden Ständen. Der neue Stand zeigte zusätzlich den Zielrahmen mit freier Unterkante. Seed 6257, immersiv, Median aus sieben Läufen mit je 12.000 Modell- und Treiberschritten. Zeiten in µs pro Schritt.

| Szene | Mittel vorher → nachher | P95 vorher → nachher | Texturwechsel | Sichtbare Regionen am Ende |
|---|---:|---:|---:|---:|
| Schneefall | 16,19 → 16,63 | 20 → 22 | 4.660 → 6.990 | 26 → 37 |
| Gefrorene Ruhe | 13,04 → 12,91 | 13 → 13 | 0 → 0 | 15 → 21 |
| Ausgeblendet | 1,58 → 1,59 | 2 → 2 | 0 → 0 | 0 → 0 |

Nach dem Binden gab es im Messpfad keine Geometrie- und UV-Aufrufe. Die unkomprimierten sichtbaren Texturdaten der letzten Schneepose stiegen von 29,32 auf 37,60 MiB. GPU, Texturcache, native Animationen, Zielwechsel und WoW-FPS erfasst dieser Lauf nicht.

### Vier Varianten gegenüber V01

Ein eigener Durchlauf vergleicht den V01-Testbuild `Skycoat-TargetFrame-Winter-Testbuild.zip` (SHA-256 `51771e418754364e364c5e5d2e09f72d955d09f3732b12f8a4a7ecdfdd9ce9e3`) mit V01–V04. Gleicher Befehl wie oben mit diesem ZIP als Basis. Der Zielrahmen war in beiden Ständen aktiv. Mit Seed 6257 wurde jeweils dieselbe V01 gezeichnet.

| Szene | Mittel V01 → vier Varianten in µs | P95 in µs | Texturwechsel | Sichtbare Regionen am Ende |
|---|---:|---:|---:|---:|
| Schneefall | 15,83 → 15,82 | 21 → 21 | 6.990 → 6.990 | 37 → 37 |
| Gefrorene Ruhe | 12,65 → 12,55 | 13 → 13 | 0 → 0 | 21 → 21 |
| Ausgeblendet | 1,58 → 1,60 | 2 → 2 | 0 → 0 | 0 → 0 |

Der Unterschied im laufenden Modell liegt im Bereich der Messschwankungen. In beiden Schneeposen blieben 37,60 MiB sichtbare Texturdaten und keine Geometrie- oder UV-Aufrufe nach dem Binden. Die 99 zusätzlichen TGAs erhöhen den entpackten Platzbedarf der Zielgrafiken von 37,35 auf 91,35 MiB. Neu sind auch drei vorbereitete Schichten und ihre Fluggruppen beim Binden. Die damalige Messung erfasste weder diese Einrichtung noch den Speicherbedarf des WoW-Clients.

## Abnahme im Client

1. Bei 0,75 und 1,00 ein normales Ziel ohne Ornament wählen. Mit `/skycoat module target on`, `/skycoat effect immersive`, `/skycoat fractures on`, `/skycoat seed 6257`, `/skycoat test night snow heavy` und `/skycoat temperature cold` starten. Name, Stufe, Porträt, Ressourcen, Statussymbole und Klicks prüfen.
2. Die volle Auflage mit `/skycoat weather wind` belasten. An der jeweiligen Außenkante auf den Riss, einen freien Abgang und den verbleibenden Rand achten. Bei `/skycoat weather clear` die Decke kalt halten. Erst mit `/skycoat temperature mild` die linke Platte, Reste, Tropfen und das Trocknen prüfen.
3. Im zweiten Lauf aus dem Rest mit `/skycoat temperature cold` und `/skycoat test night snow heavy` neu aufbauen. Zwischen normalen, Elite-, seltenen und leeren Zielen wechseln. Auren, Zauberleiste und Ziel des Ziels ein- und ausblenden. Bei Kampfende, Reload und Klassenschaltern auf verwaiste Schichten oder einen zweiten Abriss achten.
4. Im gleichen HUD mit und ohne Zielpalette die [CPU-Zeit im Spiel](../../../effect-architecture.md#ingame-messen) mit einem externen Addon wie Addon Profiler messen. Die Bildrate separat vergleichen. Zurück mit `/skycoat live`. Nach V01 mit den drei weiteren Seeds aus der Tabelle jeweils aus einer neuen, trockenen Testszene beginnen.
