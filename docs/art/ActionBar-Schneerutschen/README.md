# Lose Schneeklumpen an den Aktionsleisten · V01

Refs #5 · Die Schicht `snowslide` ergänzt die bestehende Schneedecke. Sie bewegt ausschließlich lose Partikel. Bruch der haftenden S02-Auflage ist hier nicht anwendbar. Das Wettermodell behält die Schneemenge und das gewählte Motiv.

## Kontakt und Schutzflächen

Die vier [Studio-Aufnahmen der waagerechten Leisten](../ActionBar-Winter/README.md) mit Mess-JSON aus Build 71346 bestimmen die seitlichen Bahnen. Die [senkrechten Profile](../ActionBar-Vertikal/README.md) bleiben bis zu den Originalaufnahmen für 4 und 4 + 5 ein technischer Entwurf. Koordinaten beziehen sich auf die linke obere Ecke der jeweiligen Leiste. Y wächst in der Grafik nach unten.

| Profil | Bahn und Grenze in UI-Einheiten |
|---|---|
| `UI-HUD-ActionBar-Frame-Horizontal` | 572 × 56. Ab Y 1,5 im Rahmen, links X 0 bis 5,5 und rechts 568,5 bis 572. Die Slots beginnen bei 6 und enden bei 568. EXP und Mikromenü bleiben frei. |
| `Blizzard-ActionBar-Horizontal` | 562 × 45. Von Y −8 bis 45 an den Außenseiten, je 5 Einheiten breit. Ab Y 31 ausblenden, ab Y 36,5 transparent. Die Schnäbel beginnen in den Originalaufnahmen bei etwa Y 38,3. |
| `Blizzard-ActionBar-Vertical` | 45 × 562. Von Y −8 bis 562. Innen 2 und außen 4 Einheiten. Zusätzliche Ansätze verwenden die Taschen der jeweiligen S02-Maske. |
| Greifen C60 | Die [beiden bestehenden Kurven](../ActionBar-Winter/master.json) beginnen am äußeren Rücken und enden vor der freien Fallbahn. Die Flugbereiche halten Augen, Schnabel, Tasten und Taschen frei. |
| [Wyvern C60](../ActionBar-Horde-Wyvern/README.md) | Pro Seite rutscht Schnee vom Kamm über den Nacken sowie von der äußeren Flügelspitze ab. Beide Bewegungen liegen in einem FlipBook mit 32 Bildern in 2,6 bzw. 2,8 Sekunden. Die Dichten entsprechen je Seite der Summe beider Bahnen. |

## Abfolge

Aufbau eines lockeren Klumpens → Gleiten an der Kante → freier Fall → Zerstreuen in Pulver → Ausblenden. Bei wenig Schnee treten einzelne Abgänge auf. Mehr Schneemasse, stärkerer Niederschlag, Wind oder Schmelzwasser aktivieren zusätzliche Abgänge auf derselben Zeitachse. Kalte, windstille Ruhe ohne Niederschlag stoppt die Partikel. Die Klasse ist ab Balanced aktiv.

Die vorhandene Klasse `snowslide` verwendet bei Schneefall die Niederschlagsstärke und bei Wind oder Sturm die Windstärke. Während des Tauens zählt der Schmelzwasserfluss. Der verfügbare Anteil steigt zwischen 20 und 72 Prozent Schneebedeckung von null auf eins. Dieser Anteil mal Wettersignal ergibt die Intensität. Bei null ruht die Animation.

Die Tabelle beschreibt die vorbereiteten Motive. [Die gemeinsame Bewegungssteuerung](../../../Skycoat/Engine/ProfileMotion.lua) variiert pro Flanke Vorlauf, Abstände und Laufzeit. Die Intensität begrenzt das größte erlaubte Motiv. Manchmal bleibt die Flanke ganz ruhig. Nur sichtbarer Schnee an einer freien Kante kann lose Klümpchen abgeben.

| Intensität | Max. Abgänge pro oberer Ecke je Motiv | Klümpchen je Endstück links / rechts |
|---|---:|---:|
| bis ⅓ | 1 | 12 / 11 |
| über ⅓ bis ⅔ | 2 | 23 / 22 |
| über ⅔ | 3 | 34 / 32 |

Die Leisten haben 64 Bilder pro Atlas. Nach jedem Abgang löst sich etwas tiefer ein kleinerer Klumpen. Bei den senkrechten Leisten stammt ein weiterer Klumpen aus einer vorhandenen Schneetasche. Die Greifen behalten 32 Bilder mit 2,6 bzw. 2,8 Sekunden Grunddauer. Die Dichtestufen verwenden pro Bahn identische Startzeiten und Pfade für die jeweils gemeinsamen Klumpen. `/skycoat speed` steuert das Abspieltempo unabhängig davon.

## Export und Abnahme

Das [Manifest](master.json) enthält die Kontaktkurven, Abwurfzeiten, zusätzlichen Bahnen und den Zerfall. [Der Exporter](../../../dev/action_slides.mjs) erzeugt die Atlanten zusammen mit der jeweiligen Winterpalette. Node.js, ImageMagick, Python mit Lupa und FFmpeg werden für Export, Prüfung und Vorschau benötigt.

```sh
node dev/export_action_winter.mjs
node dev/export_action_vertical.mjs
node --test tests/assets/*.mjs
python tests/run.py
node dev/previews/preview_action_slides.mjs /tmp/skycoat-slides
```

Die 20-Sekunden-Vorschau setzt definierte Wetterwerte. Sie zeigt die drei Windstufen, Windstille bei Kälte und beschleunigtes Tauen. Die horizontale Bildgrundlage ist die unveränderte Studio-Aufnahme mit beiden Zusatzleisten. Eine separate PNG-Datei erhält den grünen Hintergrund. Die Simulation der nativen FlipBook-Zellen dient nur der Vorschau.

Im Client bei 0,75 und 1,00 mit `/skycoat effect balanced` und `/skycoat test night snow heavy` aufbauen. Bei Kälte die Windstärke wechseln, dann ruhiges Wetter und Tauwetter prüfen. Auf Abstand zu Tasten, EXP, Schnäbeln und der zweiten Spalte achten. Bewegung pausieren und fortsetzen, Leiste 5 ausblenden und wieder zuschalten. Mit `/skycoat live` zur Live-Simulation zurückkehren. Die Freigabe steht aus.
