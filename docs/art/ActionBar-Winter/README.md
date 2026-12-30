# ActionBar · Winter in vier Studio-Kompositionen

Refs #5 · Arbeitsstand für die Abnahme, Build 71346. [Konzept](../concepts/skycoat_actionbar_concept.jpg) · [Manifest](master.json)

## Gestaltungsbrief

Die fünf Bilder im Konzept zeigen Wetterzustände. Jedes der vier Schneemotive V01–V04 soll von feinem Reif über kompakten und tiefen Schnee bis zu Wind und Tauwetter erkennbar bleiben. Die Vorlage ist jeweils der unveränderte Studio-Screenshot bei 100 % Vorschau. Die Grenzen werden aus dem zugehörigen Studio-Export in die lokalen Einheiten des jeweiligen Ankers umgerechnet.

| Aufnahme | Sichtbare horizontale Reihen | EXP-Wetter |
|---|---|---|
| [Grundform](../ActionBar-Mit-XP/README.md) | Hauptleiste | volle Breite |
| [Links](../ActionBar-Mit-XP-Und-Bar2-Links/README.md) | Hauptleiste und MultiBarBottomLeft | rechte Hälfte |
| [Rechts](../ActionBar-Mit-XP-Und-Bar3-Rechts/README.md) | Hauptleiste und MultiBarBottomRight | linke Hälfte |
| [Beide](../ActionBar-Mit-XP-Und-Bar2-Bar3/README.md) | Hauptleiste und beide Zusatzleisten | pausiert |

Der schmale Saum auf MainActionBar.BorderArt (572 × 56) sitzt innerhalb des sechs Einheiten hohen oberen Rahmens. Dadurch bleibt die direkt darüberliegende EXP-Füllung frei. Auf den Zusatzleisten (562 × 45) liegt je eine durchgehende Bank oberhalb der zwölf Plätze. Schutzflächen sind die gesamte Tastenfläche mit Hotkeys, Stacks, Abklingzeiten und Aktivierungsanzeigen, das Mikromenü, Taschen, Seitenwechsel und Schlüsselbund. Die zwei Greifen (je 154 × 95) tragen kleine Taschen auf Federkamm und Schwanz. Seitlich darf Pulver am äußeren Rücken abgleiten.

Der EXP-Streifen bezieht sich auf den zentrierten Atlas (1020 × 13) des nativen Adapters. Das Studio zeigt einen gestreckten Rahmen (1192 × 17). Ein Abstand oberhalb der Atlasoberkante hält Füllung, Teilstriche und Text frei. Die native Platzierung ist im Spiel zu bestätigen. Die [Belegung](../../effect-architecture.md#belegung-der-xp-leiste) folgt den beiden Zusatzreihen 2 und 3. Leiste 4 hat keinen Einfluss auf die EXP-Fläche.

S02 wächst in neun Stufen aus der Kontaktkante. R05 beginnt mit demselben Vollbild und lässt die nassen Inseln bis zum Ausblenden zurückgehen. Eine kalte Auflage hält. I01 legt Reif in flachen Gruppen auf die Leisten, den Erfahrungsbalken und die Greifen. Die Zusatzleisten 2, 4, 6 und 8 verwenden waagerecht das Grundmotiv, 3, 5 und 7 das zweite Motiv aus `V02/GridI01`. Beide nutzen je eine Region für alle Wachstums- und Taustufen. S01 und W02 spielen nur bei entsprechendem Wetter. Auf Zusatzleisten liegt die [Böenpalette](../StormGusts/README.md) `Grid` zwischen Flocken und abrutschendem Schnee. Bruch ist hier nicht anwendbar. Die horizontalen Kanten haben keine freie Fallbahn über den Bedienelementen. An den Greifen und an den Flanken lösen sich [kleine Schneeklumpen](../ActionBar-Schneerutschen/README.md) und zerfallen im Fall zu Pulver.

Für [Leiste 4 und 4 + 5 senkrecht](../ActionBar-Vertikal/README.md) gibt es einen eigenen Rasterentwurf. Die Studio-Messung steht aus. Mehrreihige und verkürzte Leisten brauchen eigene Messreferenzen.

Die [Horde-Wyvern links und rechts](../ActionBar-Horde-Wyvern/README.md) verwenden eine eigene Studio-Aufnahme. `WyvernLeftS02` und `WyvernRightS02` mit ihren Masken bilden die vier Motive auf Kamm, Nacken, Flügelspitzen und Schwanz ab. Reif, Flocken, Wind und die beiden Rutschbahnen jeder Seite folgen diesen Konturen. Greifen und Wyvern sind getrennte C60-Profile.

## Varianten und Übergänge

| Master | Hauptleiste, Endstücke und EXP | Linke Zusatzleiste allein | Form auf der Zusatzleiste |
|---|---:|---:|---|
| [V01](master.json) | 6261 | 6257 | Links hoher Ansatz, zwei flache Zwischenbänke |
| [V02](V02/master.json) | 6259 | 6260 | Flacher Beginn, große Wechte rechts |
| [V03](V03/master.json) | 6257 | 6258 | Hohe Mitte, kleine Ecktaschen |
| [V04](V04/master.json) | 6258 | 6261 | Zwei ausgeprägte Bänke mit Windrinne |

Die Zahlen sind Seeds für den ersten Schneefall. `/skycoat seed 6261` und anschließend `/skycoat test night snow heavy` zeigen V01 auf der Hauptleiste und V04 auf der linken Zusatzleiste. Die Zusatzleisten verwenden denselben Bildsatz und ziehen daraus pro Leiste ein eigenes Motiv. Ein Wechsel der Windstärke oder des EXP-Ausschnitts behält das Motiv bei.

Das gemeinsame Manifest beschreibt je Anker die Zeichenfläche, die Kontur und die geschützten Regionen. V02–V04 übernehmen diese Angaben und ersetzen die Kammpositionen der Schneebänke. Jedes Verzeichnis enthält die ausgerichteten RGBA-Ebenen `MainS02`, `GridS02`, `LeftS02`, `RightS02` und `XPS02` mit jeweils passender Maske. Rot steuert den Wachstumsbeginn, Grün die verbleibende Masse beim Tauen, Blau die Nassfärbung und Alpha die Bedeckung. Das gemeinsame I01 hat vier Phasen. Der EXP-Export trennt die 1024 Pixel breite Quelle exakt bei Spalte 512. Im Spiel werden keine Pixel zugeschnitten.

Der [gemeinsame Exportpinsel](../../../dev/rail_snow.mjs) folgt im [Material des Spielerrahmens](../PlayerFrame-Winter/material.png) der Ober- und Unterkante der gemalten Schneebank. Er überträgt deren Falten, kühle Kontaktschatten und helle Kämme auf die Leisten, die Endkappen, den Chat und den Questkopf. Der Export passt das Relief auf der XP-Leiste an die sichtbare Höhe von 14 UI-Einheiten an.

Der Saum am Hauptleistenrahmen liegt 1,75 bis 5,25 Einheiten unter dessen Oberkante. Auf der Zusatzleiste endet die Auflage 1,5 Einheiten unter der geometrischen Oberkante am sichtbaren Metallrand. Die Tastencontainer liegen darüber. Die Tastenbeschriftung in der Aufnahme beginnt 5 Einheiten unter der Oberkante. Schneeflocken und Verwehungen bleiben oberhalb der gesamten Reihe. Die beiden separaten Pulverbahnen beginnen an den äußeren Greifenflügeln. Schneefall, Wind und die beiden Greifenbahnen verwenden je 32 Zellen pro Atlas. Die Seitenbahnen haben je 64 Zellen. Die Klasse `snowdrift` benötigt Wind und eine kalte Auflage. `snowslide` wird von Niederschlag, Wind oder Tauwasser angetrieben. Beide sind ab Balanced aktiv.

## Export und Prüfung

Aus dem Repository mit Node, ImageMagick, Python mit Lupa und FFmpeg ausführen. `--fit` am Exporter baut die PNG-Master aus dem Material des PlayerFrames und den editierbaren Konturen neu auf und überschreibt manuelle Korrekturen. Der normale Export liest die vorhandenen Ebenen.

```sh
node dev/export_action_winter.mjs
node --test tests/assets/action_winter.mjs
python tests/run.py
node dev/previews/preview_action_winter.mjs /tmp/skycoat-action
```

Die Laufzeitdateien liegen in `Skycoat_Palettes/Media/ActionBar`. Die Vorschau liest die registrierten Texturen aus dem Lua-Testclient und simuliert den nativen Bildfortschritt bei beschleunigten Wetterproben. `Studio` behält den grünen Hintergrund. `Varianten` zeigt die vier Kompositionen, `Schneedecken` alle Motive auf derselben Zusatzleiste, `Verlauf` die fünf Wettersituationen. Der Film läuft 20 Sekunden. Die Vorschau zeigt die leeren Zusatzplätze und ihre Tastenbelegung wie im Studio. Sie ersetzt keinen Ingame-Beleg.

Offline geprüft sind die Anker, die vier Aufnahmen, die deckungsgleichen EXP-Hälften, das Ausblenden belegter Flächen, das Abschalten der Klassen und die beiden Geschwindigkeitsregler. Im Client bei UI-Skala 0,75 und 1,00 zuerst V01, dann V02–V04 prüfen. Dabei den Standardrahmen mit gefüllten Tasten, Hotkeys, Procs und Cooldowns ansehen. Greifen ein- und ausblenden, Leisten 2 und 3 einzeln und zusammen schalten, EXP-Rand mit Ruhebonus und Text prüfen. Bei Kälte halten, mit `/skycoat temperature mild` tauen, Reload und Klicks testen und mit `/skycoat live` zurückkehren. Die [Messung im Spiel](../../effect-architecture.md#ingame-messen) steht aus. Die CPU-Zeit mit einem externen Addon wie Addon Profiler messen und die Bildrate separat erfassen.
