# Größe der Effektpaletten

## Installierte Wettertexturen

[Skycoat 1.0.4](https://github.com/simonjacknine/skycoat/tree/v1.0.4) vom 30. Dezember 2026 (`f8fded92`) enthält in `Skycoat_Palettes/Media/` **3.188 TGA- und 1.436 BLP-Dateien**. Der [Formatvergleich](../dev/measure_palette_compression.mjs) erfasst nur diese gemeinsamen Paletten. Für den [Gesamtbestand aller vier Addon-Ordner](Effektbestand.md#medien-und-geladene-dateien) einschließlich der Medien des Hauptaddons und der BBF-Integration dient die zweite Prüfung.

```sh
node dev/measure_palette_compression.mjs --inventory
python dev/pipeline/audit_weather_assets.py
```

Ab Version 1.0.6 bei der manuellen Installation alle fünf Ordner aus derselben ZIP unter `Interface/AddOns` ablegen. Die Ordner `Skycoat`, `Skycoat_Palettes`, `Skycoat_Preview`, `Skycoat_BetterBlizzFrames` und `Skycoat_FlareUI` jeweils vollständig ersetzen, damit keine alten Dateien zurückbleiben.

### Historischer Größenvergleich vom 24. Dezember 2026

Bei der Umstellung auf verlustfreie Lauflängenkodierung (TGA Typ 10) in `12b84310` enthielt der Palettenordner 3.209 TGA-Dateien und 1.595 BLP-Varianten. Eine Folge identischer Pixel benötigt nur einen Zähler und einen BGRA-Wert. Das spart besonders viel Platz in den transparenten Bereichen der Animationsblätter. Die BLP-Varianten blieben im bereits komprimierten BC3-Format.

| Logische Dateigröße | Vorher auf `e957df2` | Mit TGA-RLE |
| --- | ---: | ---: |
| TGA-Wettertexturen | 1.026.630.050 Byte | 135.159.106 Byte |
| BLP-Wettertexturen | 186.523.164 Byte | 186.523.164 Byte |
| Beide Addon-Ordner zusammen | 1.227.692.148 Byte | 336.221.204 Byte |
| ZIP nach der Komprimierung beim Paketbau | 104.972.952 Byte | 101.011.492 Byte |

**Die Installation wurde damals um 891.470.944 Byte (72,61 %) kleiner.** Der Vergleich umfasst 4.888 Dateien aus zwei lokal geprüften Paketen mit denselben Anleitungen. Pillow hat die neuen TGA-Dateien aus der fertigen ZIP dekodiert. Alle 256.643.072 Pixel stimmten in sämtlichen vier Kanälen mit den ursprünglichen Daten überein, einschließlich der Farben unter vollständig transparenten Pixeln. Die übrigen 1.679 Dateien waren bytegleich. Die Texturabmessungen und damit die unkomprimierte Pixelmenge für die Darstellung bleiben gleich.

Der [TGA-Exporter](../dev/pipeline/tga.mjs) begrenzt Pakete auf eine Bildzeile und höchstens 128 Pixel. Für künftige Texturen bleibt Typ 2 zulässig, wenn er kleiner oder gleich groß ist. Der [Atlas-Exporter](../dev/pipeline/atlas.mjs) und der [Python-Export für Schnee](../dev/export_playerframe_snow.py) verwenden denselben Encoder. Vorschauen und Tests lesen beide Typen. Die Kodierung erfordert keinen neuen Lua-Code im Spiel.

```sh
node dev/pipeline/tga.mjs --check
node --test tests/assets/tga.mjs
```

`node dev/pipeline/tga.mjs --write` komprimiert importierte TGA-Dateien in den Medienordnern von `Skycoat_Palettes` und `Skycoat_BetterBlizzFrames`. Die Prüfung vor dem Schreiben vergleicht auch die dekodierten Pixeldaten. Die [WoW-Texturdokumentation](https://warcraft.wiki.gg/wiki/API_TextureBase_SetTexture) nennt RLE-Unterstützung. Die Sichtprüfung in WoW Forever ist offen. Dafür bei UI-Skala 0,75 und 1,00 Schnee, Tauen, Sand, Regen, Nebel und Wind prüfen. Auf fehlende Texturen, grüne Flächen und Übergänge zwischen TGA und BLP achten.

## Verlustfreie Komprimierung beim Paketbau

Nach dem BigWigs-Build prüft [compress_weather.py](../dev/pipeline/compress_weather.py) alle TGA- und BLP-Dateien unter `Skycoat_Palettes/Media/`, `Skycoat/Media/` und `Skycoat_BetterBlizzFrames/Media/`. Pro Datei gewinnt der kleinste Datenstrom aus dem Original, libdeflate auf Stufe 12 und zlib auf Stufe 9. Bei Gleichstand bleibt das Original erhalten. Das ZIP verwendet weiterhin die üblichen Methoden Store und Deflate.

Der historische Vergleich vom 24. Dezember 2026 verwendet [das Paket von `1768ac9`](https://github.com/simonjacknine/skycoat/actions/runs/51560059215) und dieselbe ZIP nach lokaler Komprimierung. Gemessen wurde jeweils die innere `Skycoat.zip` für die Installation.

| Messgröße | BigWigs | Nach der Komprimierung |
| --- | ---: | ---: |
| ZIP in Byte | 111.290.514 | 104.972.952 |
| Medien im ZIP in Byte, ohne Dateiköpfe | 110.211.059 | 103.893.497 |
| Entpackt in Byte | 1.227.692.148 | 1.227.692.148 |
| Dateien | 4.888 | 4.888 |

**Der Download ist 6.317.562 Byte (5,68 %) kleiner.** Bei 4.794 von 4.804 Palettentexturen und allen 14 Medien des Hauptaddons sank die Größe. Zehn Texturen blieben in der ursprünglichen Komprimierung.

Das Skript entpackt jeden Eintrag zum Vergleich im Speicher und ersetzt das Original nur bei identischem Inhalt, gleicher Pfadreihenfolge und kleinerem Archiv. Danach prüfen Gazette und die [Paketprüfung](../dev/release/curseforge.py) die endgültige ZIP. Die Texturformate, Pixel, Animationsphasen und der Speicherbedarf nach der Installation bleiben gleich. Die [lokalen Prüfschritte](Release.md#local-checks-without-credentials) verwenden Python 3.12.

## Ergebnis der Umstellung für Issue #34

[Issue #34](https://github.com/simonjacknine/skycoat/issues/34) · Ausgangspunkt [7583ded](https://github.com/simonjacknine/skycoat/tree/7583dedb657ebcebd92dfa88cd5a4f262db8ea6a) · WoW Forever

Alle 17 horizontalen Profile verwenden für D01 dieselben Texturen in beiden Windrichtungen. Die 68 TGA- und 204 BLP-Dateien für den separaten Westwind sind entfernt. **Das verifizierte BigWigs-ZIP ist um 31,84 MiB (24,15 %) kleiner.** Die native Darstellung in WoW Forever ist noch offen.

Die Messwerte beziehen sich auf die beiden Builds vom 22. Dezember 2026. Der [Medienbestand von 1.0.4](Effektbestand.md#medien-und-geladene-dateien) umfasst auch spätere Ergänzungen.

| Messgröße | Vorher auf `7583ded` | Nachher |
| --- | ---: | ---: |
| Vollständiges ZIP | 138.242.970 Byte | 104.852.391 Byte |
| Dateien in beiden Addons | 5.112 | 4.840 |
| Entpackte Addons | 1.232,93 MiB | 1.121,58 MiB |
| Registrierte Palettenmedien | 5.028 | 4.756 |
| Entpackte Palettenmedien | 1.219,08 MiB | 1.107,73 MiB |
| Grundblätter in `Media/Sand` | 474 | 406 |
| Varianten in `Media/Motion/Sand` | 468 | 264 |

Die entfernten Grafiken belegen zusammen 116.763.320 Byte (111,35 MiB). Der Vergleich beider entpackter Pakete ergab bytegleiche Inhalte für alle verbleibenden Dateien bis auf `ProfilePlayback.lua`, `Sand.lua` und `Motion.lua`. Der erneute Export in einem leeren Ausgabeordner reproduzierte alle 670 Sandtexturen und `SandData.lua` bytegenau. Addon Gazette und die lokale CurseForge-Prüfung bestätigten das Testpaket. Sein SHA-256-Wert lautet `444ee12ec9285fc3c08bdfd58401222bfb76124789bc1533e6d4ee32153d8fcf`.

## Ausgangslage

Gemessen wurde ein lokal mit BigWigs gebautes und verifiziertes Paket von Skycoat 0.19.0. Der Git-Dateibaum von `a6ad16e` ist mit dem Merge `7583ded` identisch. SHA-256 des Testarchivs ist `bb5a4f1a5cc39d4573912ee9d56e3cae9b27d6b372739175fa5835b8bc0fc1e4`.

| Inhalt | Dateien | Entpackt in MiB | ZIP in MiB |
| --- | ---: | ---: | ---: |
| Gesamtes Paket inklusive Verzeichniseinträgen im ZIP | 5.112 | 1.232,93 | 131,84 |
| Davon Palettenmedien | 5.028 | 1.219,08 | 128,91 |
| Davon TGA, Typ 2 mit 32 Bit | 3.261 | 1.010,45 | 89,10 |
| Davon BLP2 mit BC3, Ordner Motion | 1.767 | 208,64 | 39,81 |

1 MiB entspricht 1.048.576 Byte. Entpackt zählt die logische Dateigröße. Pro Mediengruppe zählt die komprimierte Nutzlast ohne ZIP-Verzeichnis und Dateiköpfe. Alle Einträge der Basismessung stimmen mit den Größen im Testarchiv überein. Dateigröße, Grafikspeicher und Lua-Laufzeit sind verschiedene Messgrößen.

Die größten Downloadanteile haben `Motion` mit 39,81 MiB, `Sand` mit 34,81 MiB und `Immersive` mit 10,43 MiB. Motion enthält bereits komprimierte Varianten mehrerer Wetterarten. Die [Medienprüfung](../dev/pipeline/audit_weather_assets.py) findet keine verwaisten Dateien. In elf Gruppen sind 14 weitere Dateien bytegleich. Gemeinsame Pfade würden nur 0,48 MiB installiert und rund 0,04 MiB ZIP-Nutzlast einsparen.

## Vergleich der Verfahren auf dem Ausgangsstand

Die Zeilen sind Alternativen zur selben Ausgangslage. Ihre Einsparungen überschneiden sich. Die beiden ZIP-Versuche betreffen vollständige Archive, die Formatversuche jeweils die Nutzlast der betroffenen Dateien bei gleicher Deflate-Stufe 6.

| Versuch | Betroffene Dateien | Ersparnis installiert | Ersparnis im ZIP | Bewertung |
| --- | ---: | ---: | ---: | --- |
| Westwind separat weglassen | 272 | 111,35 MiB | 31,84 MiB | Umgesetzt, native Darstellung im Client offen |
| ZIP-Stufe 9 statt 6 | 5.112 | 0 | 1,73 MiB | Inhalt bytegleich, einmalig gemessene Packzeit 39 statt 13 Sekunden |
| Indiziertes BLP2 mit separatem 8-Bit-Alpha | 352 | 97,65 MiB | 1,71 MiB | Pixelgenau im eigenen Decoder, Clientunterstützung offen |
| TGA mit Lauflängenkodierung, Typ 10 | 3.261 | 866,24 MiB | 5,46 MiB | Pixelgenau im Offline-Test, Kompatibilität in Forever unbestätigt |
| BLP2 mit BC3 für sämtliche TGA | 3.261 | 754,20 MiB | 59,10 MiB | Verlustbehaftet, für eine pauschale Umstellung ungeeignet |

**ZIP-Stufe 9** ergibt 136.430.703 statt 138.242.970 Byte. Alle 5.112 Dateien wurden nach dem Entpacken bytegenau verglichen. Eine Änderung am Paket müsste vor der ZIP-Prüfung und Digest-Erstellung von Addon Gazette erfolgen. [Die Paketprüfung](../dev/release/curseforge.py) vergleicht die ausgelieferten Dateien mit dem Checkout.

**Indizierte Texturen** sind hier nur für Bilder mit höchstens 256 verschiedenen RGB-Farben berücksichtigt, einschließlich der Farben unter vollständig transparenten Pixeln. Ein Byte je Farbindex und ein Byte je Alpha erhalten alle vier Kanäle. Der Versuch verwendet ein separates, im Arbeitsspeicher modelliertes BLP2-Format. Bei nur 189 der 352 Kandidaten sinken beide Größen strikt. Diese Auswahl spart 92,87 MiB installiert und 1,73 MiB ZIP-Nutzlast.

**TGA-RLE** komprimiert große einfarbige oder leere Bereiche sehr gut. Deflate konnte diese Flächen bereits im damaligen ZIP stark verdichten. Der lokale Rückvergleich per ImageMagick belegte identische BGRA-Daten in allen 3.261 damaligen Bildern. Die [Umstellung vom 24. Dezember 2026](#historischer-größenvergleich-vom-24-dezember-2026) umfasste auch die Leser für die Vorschau und die Tests.

## Native Rückwärtswiedergabe

Der [frühere Export](https://github.com/simonjacknine/skycoat/blob/7583dedb657ebcebd92dfa88cd5a4f262db8ea6a/dev/sand_material.mjs#L200-L201) verwendete für Westwind `(1 - t) % 1`. Zelle `i` entspricht damit der Zelle `(16 - i) % 16` auf dem gemeinsamen Blatt. Vor und nach der Umstellung wurden alle 4.352 Zellen verglichen. Die Header, BGRA-Zeilen der TGAs und 4×4-BC3-Blöcke der BLPs stimmen überein.

Das [Sandprofil](../Skycoat_Palettes/Blizzard/Sand.lua) aktiviert `loop.reverseWest=true` für die horizontalen Schichten. Dazu gehören Spieler- und Zielrahmen, Minimap und Kopfzeile, Tracker, Chat, Aktionsleisten einschließlich der Köpfe vertikaler Leisten, Greifen, Wyvern und die volle sowie beide halben XP-Leisten. Die Variante bleibt beim Drehen erhalten. Die drei seitlichen Fallbahnen und die neun Abwurfspuren laufen unter Schwerkraft weiter nach unten. Die trockene und nasse Auflage D02/D03 bleibt unverändert.

### Start, Windwende und Pause

[ProfilePlayback](../Skycoat/Engine/ProfilePlayback.lua) nutzt [AnimationGroup:Play(reverse, offset)](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleAnimGroupAPIDocumentation.lua#L276-L304). Beim Weststart setzt es den Versatz bei Tempo 1 auf 15/16 der Dauer plus eine kleine Rundungsreserve. Das Offline-Modell interpretiert den Versatz als bereits zurückgelegte Zeit. So beginnt die Folge mit **0, 15, 14, …, 1**. Nach der ersten Zelle überschreitet der native Zeitgeber bereits die Blattgrenze. Erst der nächste `OnLoop` löst die Motivwahl aus. Damit bleibt das erste Westmotiv **17 statt 16 Bildintervalle** aktiv. Beim PlayerFrame sind das bei 100 % ohne zufällige Tempoabweichung rund 102 ms mehr. Die Bilder laufen währenddessen weiter. Danach folgen reguläre 16er-Zyklen.

Bei einer Windwende ändert `Play(reverse)` die Laufrichtung der gemeinsamen Uhr beider FlipBooks. Beide Texturen bleiben geladen und die 280-ms-Überblendung läuft weiter. Die Fortsetzung einer pausierten Gruppe verwendet keinen Startversatz. Bei 0 % Effektgeschwindigkeit blendet der [Treiber](../Skycoat/Engine/ProfileDriver.lua) fliegende Körner aus und startet sie beim Wiedereinblenden neu. Die Änderung benötigt keine neue Lua-Schleife pro Bild.

### Offline-Prüfungen

| Prüfung | Ergebnis |
| --- | --- |
| [Wiedergabe](../tests/engine/profile_westwind.lua) | Alle 17 Profile mit 2×8- und 4×4-Rastern, beide Richtungen, jeweils zwei Motivwechsel bei 25, 100 und 150 % und Skalierung 0,75 und 1,00. Die pausierte Erstansicht und der Wechsel zwischen den Rastern sind separat geprüft. |
| [Ladeverhalten](../tests/engine/profile_palette_residency.lua) | Bei warmen und verzögert geladenen Bildern erfordert eine reine Windwende keine zusätzliche Texturzuweisung oder Ladeprüfung. Die Schwerkraftspuren behalten ihre Richtung. |
| [Zustandswechsel](../tests/engine/profile_sand_balance.lua) | Bei konstanter Dichte reagiert der Treiber auf die Richtung. Der Ausklang behält sie über 36 Seeds bei. Bei 0 % und deaktivierter Klasse verschwinden die fliegenden Körner. |
| [Vorschau](../dev/previews/preview_sand.mjs) | Zehn getrennte Flugspuren durchlaufen in je 96 Westwind-Aufnahmen alle 16 Zellen. Zwischen zwei Aufnahmen liegt höchstens ein Schritt rückwärts, auch am Übergang von 0 auf 15. Die Übergangsvorschau synchronisiert die schnelle Wetterabfrage mit 24 Bildern/s. Der Standard im Addon bleibt 15 Hz. |
| Zusätzlicher Durchlauf bei 15 Hz | Zehn Flugspuren mit konstanter Dichte wechselten nach drei und sechs Sekunden die Richtung. Bei 15, 24, 30, 60 und 120 Bildern/s im Offline-Modell wurde keine Zelle übersprungen. |

### Noch in WoW Forever prüfen

1. Mit normaler Bewegung und laufender Simulation aus dem Live-Modus `/skycoat seed 6257` und `/skycoat test day sandstorm heavy` aufrufen. Bei frischem Wetterzustand erzeugt der Seed Westwind. Für die Gegenrichtung mit `/skycoat live` zurückkehren und den Test mit Seed 24 wiederholen.
2. Bei UI-Skala 0,75 und 1,00 Kaltstart, Reload und mindestens zwei Umläufe je Richtung prüfen. Über `/skycoat speed 25`, `/skycoat speed 100` und `/skycoat speed 150` die Geschwindigkeiten vergleichen. Auf falsche Startzellen, Richtungsumkehr nach dem ersten Umlauf, Flackern und Sprünge bei Dichtewechseln achten. Mit `/skycoat speed 0` ausblenden und wieder auf 100 stellen. Mit `/skycoat test day clear` den Ausklang prüfen.
3. Beide XP-Hälften, Umschalten der Aktionsleisten, vertikale Köpfe und Chatfokus kontrollieren. Für den Vergleich mit dem ursprünglichen Paket den gleichen Seed und dieselbe Szene verwenden. Die [CPU-Zeit im Spiel](effect-architecture.md#ingame-messen) je Stand 30 Sekunden lang mit einem externen Addon wie Addon Profiler messen. Danach Einstellungen wiederherstellen und mit `/skycoat live` beenden.

## Qualitätsgrenzen für BC3 auf dem Ausgangsstand

Der Versuch verwendet den [vorhandenen BC3-Exporter](../dev/onboarding_blp.mjs) mit einem Bildniveau ohne Mipmaps und den [Projektdecoder](../dev/motion_blp.mjs). Jede TGA hat durch vier teilbare Maße. Auf Hintergrundwerten 12 und 240 wird je Pixel der größte absolute Kanalfehler nach Alpha-Mischung gemessen. Der Nenner umfasst Pixel, die vorher oder nachher Alpha größer null haben. Der Schwellenwert 8 von 255 dient der Auswertung und ist keine Freigabegrenze.

| Teilmenge | TGA | Ersparnis im ZIP | Pixel mit Fehler über 8 | Zuvor sichtbare Pixel mit neuem Alpha 0 |
| --- | ---: | ---: | ---: | ---: |
| Gesamter TGA-Bestand | 3.261 | 59,10 MiB | 7,72 % | 2,71 % |
| D01 Sandflug beider Richtungen | 136 | 20,72 MiB | 0,44 % | 1,87 % |
| Davon Spieler- und Zielrahmen | 16 | 3,22 MiB | 0,007 % | 0,23 % |
| D01 lokaler Sandabwurf | 54 | 0,15 MiB | 7,60 % | 19,67 % |
| D02 und D03 Sandauflagen | 272 | 1,72 MiB | 24,30 % | 1,44 % |

Über alle TGA wurden 742.838 zuvor zumindest leicht sichtbare Pixel vollständig transparent. Der größte gemessene Kanalfehler beträgt 112 bei `Immersive/HUD/MinimapStreams.tga`. Eine Sichtprüfung muss auch bilineare Filterung, Bewegung und die Übergänge zwischen Zellen berücksichtigen. Der Offline-Vergleich erfasst einzelne Texel.

**Als weiterer Versuch** kommt eine selektive BC3-Umstellung für D01 am Spieler- und Zielrahmen infrage. Die acht verbliebenen Grundblätter könnten zusätzlich 11,99 MiB installiert und 1,61 MiB im Download einsparen. Die [Variantenbildung](../Skycoat_Palettes/Blizzard/Motion.lua) entfernt aktuell nur `.tga` vor dem Anhängen von `V2.blp`. Diese Zuordnung muss vor einer Umstellung angepasst werden. Sandabwurf, D02/D03 und pixelgenaue Schnee- und Bruchkanten bleiben zunächst verlustfrei. V01 dient auch als Quelle für Folgeexporte.

## Messung wiederholen

Die Messung verwendet Node 24, ImageMagick 7.1.1-43 und Info-ZIP 3.0. Die Formate werden im Speicher verglichen. Der Bericht prüft die Liste und SHA-256-Werte aller Ausgangsdateien sowie das zum aktiven Sandprofil passende Zellenraster.

```sh
python dev/pipeline/audit_weather_assets.py
node dev/measure_palette_compression.mjs > /tmp/skycoat-paletten.jsonl
node dev/measure_palette_compression.mjs --report /tmp/skycoat-paletten.jsonl
node --test tests/assets/palette_compression.mjs tests/assets/motion_assets.mjs tests/assets/sand_assets.mjs
```

Das Feld `inventory` enthält den untersuchten Ordner `Skycoat_Palettes/Media`, die Anzahl der TGA- und BLP-Dateien und deren Summe. `saved` und `zipSaved` geben die eingesparten Bytes für die jeweilige Teilmenge an. Die getrennte Prüfung der früheren Westwind-Texturen braucht einmalig Zugriff auf den historischen Git-Stand. Sie entpackt die Dateien außerhalb des Addons.

```sh
reference=$(mktemp -d)
git archive 7583ded -- 'Skycoat_Palettes/Media/Sand/*D01West*.tga' 'Skycoat_Palettes/Media/Motion/Sand/*D01West*.blp' | tar -xf - -C "$reference"
node dev/measure_palette_compression.mjs --verify-west "$reference/Skycoat_Palettes/Media"
node dev/previews/preview_sand.mjs /tmp/skycoat-wechsel --transitions
```

Für die vollständigen ZIP-Proben im leeren Testordner den verifizierten Build entpacken und dieselbe Dateireihenfolge, Zeitstempel und Rechte beibehalten.

```sh
unzip -Z1 Skycoat.zip > entries.txt
unzip -q Skycoat.zip -d payload
(cd payload && zip -qX6 ../level6.zip -@ < ../entries.txt)
(cd payload && zip -qX9 ../level9.zip -@ < ../entries.txt)
```
