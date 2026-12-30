# Minimap · Winter am Standardring und an der Gebietsleiste

Refs #5 · Refs #12 · Referenz V01 und drei weitere Testvarianten offline geprüft. Die Abnahme in WoW Forever ist offen.

Die [fünf Wettersituationen](../../concepts/skycoat_minimap_concept.jpg) gelten für alle vier Formen. Puder, kompakter Schnee und Tiefschnee ergeben sich aus der abgelagerten Masse. Wind bewegt den losen Schnee an der Außenkante. Bei Wärme folgen Eisbruch, nasse Reste und ablaufendes Wasser. Während eines Wetterwechsels bleibt dieselbe Kontur verankert.

## Geometrie und Montage

Der [Adapter](../../../../Skycoat/Profiles/Blizzard/ProfileMinimap.lua) bindet das Profil `minimap` / `UI-HUD-Minimap-Frame` an die globale Textur `MinimapCompassTexture` im Elternframe `MinimapBackdrop`. Die [Originalaufnahme](../WoWScrnShot_121026_201335.jpg) und der [Studio-Export](../studio-export.json) stammen aus WoW Forever 1.60.1, Build 71346, 3840 × 2160, effektive UI-Skala 0,640, Vorschau 100 %.

Der Kompass beginnt in der Aufnahme bei (1692,3 / 879,3) px. Seine 253 × 253 UI-Einheiten umfassen transparenten Rand. Die Bildmitte der Kartenscheibe liegt bei (1920 / 1107) px. In 15°-Schritten außerhalb des Nordpfeils gemessen beginnt das sichtbare Metall etwa bei Radius 171–173 px und endet bei 187–188 px. Der Kontakt für die Auflagen liegt bei Radius 103,8 UI-Einheiten. Diese Näherung am grünen JPEG ersetzt keine genaue native Alpha-Messung.

Die Scheibe mit Radius 99 und die Nordmarke zwischen (110 / 7) und (143 / 34) bleiben frei. Die neuen Auflagen sparen zusätzlich einen Filterrand aus. Buttons beeinflussen weder die Kontur noch die Profilwahl. Alle Wetterebenen ignorieren Maus und Mausrad. Die Karte selbst ist in der Studioaufnahme leer. Für die MP4 bleibt diese Fläche dunkel, das Overlay enthält das Originalgrün. Für die drehende Karte und ausdrücklich als C60 ausgewiesene Ringvarianten gelten eigene Layout-IDs.

### Obere Gebietsleiste

Der [zweite Anker](../../../../Skycoat/Profiles/Blizzard/ProfileMinimapHeader.lua) verwendet die Hintergrundtextur `MinimapCluster.ZoneTextButton.StateTexture` im Profil `minimapHeader` mit Atlas `ui-hud-minimap-header-button`. Der gemeinsame Modulschalter ist `minimap`. Die Leiste misst 152 × 23 UI-Einheiten. Der Studio-Versatz (50,5 / −30) zum Kompass gilt nur für die Vorschau. Die Leiste hat im Spiel eine eigene Skalierung. Der Adapter prüft beim Binden die feste Ringform, die obere Position, den Hintergrund und den Anker des Gebietsnamens. Bei einer unteren oder unpassenden Leiste bleibt der Ring unabhängig aktiv. Symbole erhalten keine Effekte und werden weder ausgelesen noch maskiert.

Die Schriftfläche liegt lokal zwischen (8 / 6,5) und (118 / 18,5). Im Master bleibt das Rechteck von (6 / 5) bis (120 / 20) transparent. Die obere Schneeauflage reicht maximal 12 UI-Einheiten über die Leiste. Die acht kurzen Zapfen und ihre Tropfen liegen in zwei seitlichen Gruppen an der Unterkante. Die Tropfen enden spätestens bei Y = 48. Die kurzen Spitzen tauen am Ansatz, ein eigener Bruch ist dafür nicht vorgesehen. Die Winterschichten heißen `HeaderS02` mit `HeaderR05`, `HeaderI01`, `HeaderI03` und `HeaderR04`. Der Wasserfilm nutzt die vier `HeaderR03`-Stufen der [Regenpalette](../../Rain/master.json).

## Vier Schneedecken und Abriss S04

| Master | Seed für die erste Schneeepisode | Form | Freie Außenkante |
| --- | --- | --- | --- |
| [V01](master.json) | 6259 | Kräftigere linke Schulter | Links, 56–78° ab Norden |
| [V02](V02/master.json) | 6257 | Rechte Wechte, Lücke links | Rechts, 54–78° |
| [V03](V03/master.json) | 6258 | Zwei hohe Kronen und eine seitliche Tasche | Links, 59–79° |
| [V04](V04/master.json) | 6261 | Breite Flanken mit flacher Mitte | Rechts, 55–79° |

Die drei Zusatzmaster erben Anker, Schutzflächen, Zeichenreihenfolge und Zustandsraster von V01. Jeder besitzt eigene transparente Ebenen für den oberen Ring und die Gebietsleiste. Beide wählen ihr Motiv mit demselben `snowCoverSalt` aus dem gespeicherten `coverSeed`. Ein unabhängiger Wurf lässt im Live-Modus bei etwa der Hälfte der Ablagerungen einen Abriss zu. Im manuellen Test ist er immer möglich. Die Iconpositionen haben keinen Einfluss.

Ab 75 % Belag kann eine Böe bei Wind oder Sturm ab Stärke 0,4 die äußere Schneelippe lösen. Die Stufen 7, 8 und 9 verwenden dieselbe ausgewachsene Lippe. Für jede gibt es eine eigene anhaftende Restkante und ein passendes Rissbild. Die Masken und Ebenen liegen auf der 512 × 256 px großen S02-Leinwand. `S04Cut` enthält die Trennung in Rot, den Riss in Grün und den Wiederaufbau in Blau. Die ersten drei Zellen des FlipBooks ergänzen die Restkante am ursprünglichen Ort zum Rissbild. Der Test vergleicht die Farben auf hellem und dunklem Grund sowie die Deckkraft mit der vorherigen Wachstumsstufe.

Die [vorbereitete Bahn von V01](S04-path-ui.json) und die entsprechenden Dateien unter V02–V04 enthalten den Versatz in WoW-Einheiten. Das FlipBook hat 16 Zellen à 128 × 256 px und läuft einmal in 0,84 s. Die Lippe dreht sich um 9°, gleitet mit 28 Pulverkörnern 25,31 UI nach außen und 54,38 UI nach unten. Die letzten 0,18 s blenden aus. Auch die bewegten Pixel bleiben außerhalb der Metallkante. Die Gebietsleiste trägt keine bewegliche Schneelippe.

Der Rest bleibt in trockener Kälte erhalten. Beim Tauen folgen die neun Restbilder der verbleibenden Schneemenge. Wächst diese wieder, schließen oberhalb der letzten Stufengrenze (8/9) und des gespeicherten Tiefstands drei Zwischenbilder die Lücke. Ein Reload erhält Tiefstand und Bruchzustand. Erst nach vollständigem Abtauen kann eine neue Schneedecke erneut brechen. **Breakable snow ledges** steuert den Schneebruch unabhängig von I04 und I05.

## Schichten und Bruchstellen

Der [Ebenenmaster](master.json) enthält Zeichenfolge, Bezugssystem, Bögen, Masken, Übergänge, Partikelquellen und Bruchbahn. Alle Angaben außer der Bruchbahn sind in UI-Einheiten relativ zu TOPLEFT angegeben, mit positiver Y-Achse nach unten. Der Export dreht Y für WoW um. Pro Schicht nutzen alle Stufen dieselbe Ausrichtung. Die RGBA-Masken enthalten die Wachstumsschwelle in Rot, die Tauschwellwerte in Grün und die unregelmäßige Inselstruktur in Blau.

| Familie | Umsetzung |
| --- | --- |
| S01 | 32 native FlipBook-Zellen über 2,2 s. Die Flocken fallen über den beiden oberen Bögen. |
| S02 / R05 | Vier Paare aus dem [gemalten Wintermaterial](../../PlayerFrame-Winter/material.png) mit neun Stufen. Bei Wärme ziehen sich die Konturen in acht nassen Zwischenstufen zurück. Im kalten Ruhezustand bleibt die Decke liegen. |
| S03 | Fünf Stufen für seitliche Taschen, Körner und zwei ausgeprägte Überhänge bei fünf und sieben Uhr. Zwei [Partikelbahnen](../particles.json) transportieren losen Schnee nach außen. Ein eigenständiger Abriss der tragenden Schneebank ist für diese Variante nicht vorgesehen. |
| W02 | Drei [Böenvarianten](../../StormGusts/master.json) entlang des oberen Rings mit je 32 Bildern und 2,18 s Grunddauer. Sie liegen direkt unter den Schmelzwassertropfen. Ab Effektstufe 2 steuert `snowdrift` die Stärke bei kalter Auflage. Starker Schneefall erzeugt leichte Verwehungen. Wind und Sturm können volle Stärke erreichen. Bei Wärme, Windstille oder deaktiviertem Schnee ruht die Schicht. |
| I01 / I02 / R03 | Je fünf Stufen für trockenen Reif und gefrorene Nässe. 14 gebogene R03-Bahnen aus der [Regenpalette](../../Rain/master.json) lassen Wasser auch nach dem Ende des Niederschlags ablaufen. |
| I03 / I04 | 16 feste Zapfen an der unteren Kontur mit sieben Stufen. Die lange Spitze bei (108 / 226,5) verwendet zehn Laststufen und den [gemeinsamen Bruchclip](../../PlayerFrame-Winter/README.md) mit 16 Bildern, Splittern und haftendem Ansatz. Der PlayerFrame und der Ring teilen sich das Lastsignal. Beim gleichzeitigen Einsatz können beide Spitzen synchron fallen. |
| I05 | Eigene Eisscholle am äußeren Bogen 99–118° im Uhrzeigersinn ab Norden. Ab 75 % Last löst die erste Erwärmung den Abriss aus. Abschaltbar über **Breakable ice plates**. |
| R04 | Neun zeitversetzte Ablaufstellen am Ring und acht an der Gebietsleiste. Pro Fläche 32 native Bilder über 2,6 s. |

Der Export misst die Höhen der gemalten Vorlage und fasst überlappende Bögen je Winkel zu einem gemeinsamen Schneerücken zusammen. Die [Schattierung](../../../../dev/minimap_snow.mjs) folgt auf Ring, Gebietsleiste und den drei separat vermessenen Knöpfen derselben Lichtrichtung. S03 setzt seitlich erst bei 74° an. So bleiben die obere Krone und die ablösbare Lippe frei. Der Eisfilm I02 folgt dem Ring auch bei fehlendem Schnee. Die ablösbare Eisplatte I05 läuft an beiden Enden weich auf dem Metall aus. Der [Test](../../../../tests/assets/minimap_winter.mjs) prüft beide Übergänge.

Der Export sortiert die Wachstumsschwellen von S02 und S03 nach aufsummierter Deckkraft. Bei mittlerer Schneemenge (0,62) erreicht die sichtbare Alpha-Summe am oberen Ring rund 65–66 % der vollen Decke, an den Taschen 78 % und an der Leiste 64–65 %. Dadurch bleibt bis zum Tiefschnee sichtbarer Zuwachs. Der normale Spielbetrieb liest ausschließlich die vorbereiteten Stufen.

Die I05-Ebenen `Intact`, `Cut`, `Crack`, `Rest` und `Fragment` liegen auf 64 × 128 px mit dem Ursprung (205 / 128) UI. Vor dem Abriss ergänzen sich Rest und Scholle in den ersten vier Zellen exakt zum Rissbild. Die [vorberechnete Bahn](path-ui.json) führt die Scholle mit 18 Splittern über 24 Zellen in einer Sekunde 12,25 UI nach rechts und 51,625 UI nach unten, mit 21° Drehung um den lokalen Punkt (29 / 39) px. Die letzten 0,21 s blenden aus. Der Rest folgt der verbleibenden Last. Bei neuem Zuwachs schließen drei Reparaturbilder den Spalt. Die Scholle bricht innerhalb derselben Ablagerung nur einmal. Die Flugbahn bleibt außerhalb der Kartenscheibe.

## Erzeugen und prüfen

Vom Repository-Stamm mit Node 20+, ImageMagick 7, FFmpeg, DejaVu Sans und Python mit Lupa. `PYTHON` kann auf den Interpreter einer virtuellen Umgebung zeigen.

```sh
node dev/export_minimap_winter.mjs
node --test tests/assets/particles.mjs tests/assets/minimap_winter.mjs
python tests/run.py
node dev/previews/preview_minimap_winter.mjs /tmp/skycoat-minimap 6257 --movie
python dev/replay_playerframe.py /pfad/zum/Skycoat-Minimap-Testbuild.zip --with-minimap
```

Der Winterexport erzeugt 190 Ringtexturen und 91 Texturen für die Gebietsleiste unter `Skycoat_Palettes/Media/Minimap/StandardRing` und die Bindungsdaten in `MinimapWinterData.lua`. Der normale Lauf liest die PNG-Ebenen. `--fit` beim Export baut die Ebenen neu auf und überschreibt manuelle Änderungen. Die Vorschau liefert den vollständigen Zyklus, beide Anschlüsse im Direktvergleich, alle vier Abrisse bei halbem Tempo, drei Kontaktbögen und ein Overlay. Die beschleunigten Wetterwerte laufen durch den Lua-Treiber. Der Offline-Player emuliert die Zeit der nativen Gruppen.

## Historischer Offline-Vergleich mit aktivem PlayerFrame

Die Basis ist der erste Minimap-Testbuild ohne Gebietsleiste und W02, SHA-256 `4ae4b3cb96f33a9017c8c241b903e9bf0afbb6d06b5f891dd850e5a76a9220e8`. Alle Szenen verwenden Seed 6257, Effektstufe 3, −12 °C und 0,25 s Modellzeit je Schritt. Nach 600 Schritten Vorlauf folgen je sieben abwechselnde Läufe zu 12.000 Schritten. Die CPU-Werte sind die Mediane der Laufmittel bzw. P95 für Wettermodell und Lua-Treiber. Die native Animation und GPU sind nicht Teil der Zeitmessung.

| Szene | Mittel vorher → V01 in µs | P95 in µs | Texturzuweisungen | Sichtbare Regionen am Ende | Sichtbare RGBA-Daten in MiB |
| --- | --- | --- | --- | --- | --- |
| Starker Schnee | 15,57 → 15,59 | 19 → 19 | 4660 → 4660 | 22 → 26 | 26,977 → 29,320 |
| Ruhender Schnee und Eis | 12,71 → 12,78 | 13 → 13 | 0 → 0 | 12 → 15 | 2,969 → 3,312 |
| Alle abgemeldet | 1,53 → 1,52 | 2 → 2 | 0 → 0 | 0 → 0 | 0 → 0 |

Ring und Gebietsleiste teilen sich die Wetterabfragen. Für den eingeschwungenen Zustand lag die Zahl der Texturzuweisungen in beiden Versionen gleichauf. Alle Läufe zeigten null Geometrie- und UV-Zugriffe im Messfenster. Der Speicherwert zählt die unkomprimierten sichtbaren Texturen je Pfad einmal. GPU-Last, Bildrate und CPU-Zeit im Spiel bleiben offen.

### Vier Motive und S04 gegenüber V01 mit Gebietsleiste

Der zweite Vergleich verwendet denselben Ablauf und den Testbuild mit Gebietsleiste und W02 als Basis (SHA-256 `88e97574d674472746b7b5d67c77b314e0be0e83aebbafc6afbde1ba43047f3b`). Die Szenen messen den Dauerbetrieb. Der einmalige S04-Abriss ist außerhalb des Messfensters.

| Szene | Mittel vorher → nachher in µs | P95 in µs | Texturzuweisungen | Sichtbare Regionen | Sichtbare RGBA-Daten in MiB |
| --- | --- | --- | --- | --- | --- |
| Starker Schnee | 15,50 → 15,71 | 19 → 19 | 4660 → 4660 | 26 → 26 | 29,320 → 29,320 |
| Ruhender Schnee und Eis | 12,71 → 12,90 | 13 → 13 | 0 → 0 | 15 → 15 | 3,312 → 3,312 |
| Alle abgemeldet | 1,54 → 1,56 | 2 → 2 | 0 → 0 | 0 → 0 | 0 → 0 |

Für den S04-Abriss nutzt der Ring kurzzeitig eine zusätzliche sichtbare Region mit einem 2-MiB-Atlas. Die übrigen Varianten bleiben ausgeblendet. In den drei Messfenstern traten keine Geometrie- und UV-Zugriffe auf. Die Lua-Mittelwerte lagen geringfügig höher. Für eine Aussage über die Spielleistung fehlen die [Messungen im Client](../../../effect-architecture.md#ingame-messen). Die CPU-Zeit mit einem externen Addon wie Addon Profiler bei gleichem HUD und Seed vergleichen.

## Abnahme in WoW Forever

1. Den festen runden Standardring einstellen. Aus `/skycoat live` heraus `/skycoat module minimap on`, `/skycoat effect immersive`, `/skycoat fractures on`, `/skycoat seed 6259`, `/skycoat test night snow heavy` und `/skycoat temperature cold` verwenden. Beide Seiten, Nordmarke, Karteninhalt und den fallenden Zapfen prüfen. Für weitere Motive mit dem jeweiligen Seed aus der Tabelle neu beginnen.
2. Bei voller Auflage mit `/skycoat weather wind` den seitlichen Schneeabriss und die diagonalen Verwehungen prüfen. Mit `/skycoat weather clear` die Auflage kalt halten. Anschließend `/skycoat temperature mild` setzen. Den Eisabriss am rechten Bogen, den Rest, ablaufendes Wasser und vollständiges Trocknen beobachten.
3. Im zweiten Durchlauf bei sichtbarem Rest mit `/skycoat temperature cold` und `/skycoat test night snow heavy` zum Aufbau zurückkehren. Nach klarem Wetter wählt `/skycoat weather snow` zunächst leichten Schneefall. Bei erneutem Wind und Erwärmen darf dieselbe Auflage kein zweites Mal brechen. Außerdem I05 und S04 jeweils separat deaktivieren und normales Abtauen prüfen.
4. Bei 0,75 und 1,00 wiederholen. Gebietsname, Mouseover im Kampf, Öffnen der Weltkarte, Zoom, Tracking, angedockte Buttons und Reload prüfen. Bei unten angeordneter Gebietsleiste bleibt der Ring aktiv. Bei drehender Karte müssen beide Auflagen verschwinden. Zum Abschluss `/skycoat live`.
