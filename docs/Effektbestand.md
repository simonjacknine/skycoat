# Skycoat · Bereinigung der Wettereffekte

Am 22. Dezember 2026 entfernte `1ed8837d` ausgehend von `963cec0` 309 überholte TGA-Dateien mit insgesamt 61.281.722 Byte (58,44 MiB) aus dem Addon. Die verbleibenden Grafiken waren bytegleich. Die Löschung verringerte die Installationsgröße. Die gemessene Zahl der Lua-Instruktionen in der laufenden Wiedergabe blieb gleich.

In einem weiteren Schritt für [Issue #34](Palettenkomprimierung.md) sind 272 separate Westwindblätter entfallen. Direkt nach dieser Umstellung waren 4.756 Palettenmedien registriert.

## Medien und geladene Dateien

Stand [Skycoat 1.0.4](https://github.com/simonjacknine/skycoat/tree/v1.0.4) vom 30. Dezember 2026 (`f8fded92`). Die [Bestandsprüfung](../dev/pipeline/audit_weather_assets.py) zählt die Dateien aller vier Addon-Ordner, einschließlich der bei Bedarf geladenen Module.

| Ordner | Lua-Dateien laut TOC / vorhanden | Referenzierte Medien / vorhanden |
| --- | ---: | ---: |
| `Skycoat` | 38 / 38 | 20 / 20 |
| `Skycoat_Palettes` | 39 / 39 | 4.624 / 4.624 |
| `Skycoat_Preview` | 3 / 3 | 0 / 0 |
| `Skycoat_BetterBlizzFrames` | 16 / 16 | 666 / 666 |
| **Gesamt** | **96 / 96** | **5.310 / 5.310** |

Alle registrierten Medien sind vorhanden. Die Prüfung fand keine unregistrierten Dateien. In 18 Gruppen verweisen mehrere aktive Pfade auf bytegleiche Inhalte. Dazu gehören die Minimap-Symbole für Kalender und Suche sowie einzelne Eisphasen. Die Profile benötigen diese Pfade weiterhin.

### Historischer Stand der ersten Bereinigung

| Ordner | Lua-Dateien laut TOC / vorhanden | Referenzierte Medien vor der Bereinigung | Referenzierte Medien danach |
| --- | ---: | ---: | ---: |
| `Skycoat` | 32 / 32 | 14 / 14 | 14 / 14 |
| `Skycoat_Palettes` | 35 / 35 | 5.028 / 5.337 | 5.028 / 5.028 |
| Separates Messaddon (inzwischen entfernt) | 4 / 4 | 11 / 11 | 11 / 11 |

Damals gab es elf Gruppen bytegleicher Dateien mit mehreren aktiven Pfaden.

## Entfernte Texturen und ihre Nachfolger

| Gruppe | Dateien | Größe | Aktive Quelle |
| --- | ---: | ---: | --- |
| `PlayerFrame/PlayerFrameS02*Thaw*` | 55 | 6,88 MiB | R05 für intakte Schneedecken |
| `PlayerFrame/PlayerFrameS04*Thaw*` | 190 | 23,75 MiB | R05 für die Reste nach einem Bruch |
| R01 | 2 | 2,50 MiB | Regen aus `Rain/` für Chat und Tracker |
| R03 | 50 | 8,81 MiB | Wasserfilme und Ablaufbahnen aus `Rain/` |
| W01 und W02 | 12 | 16,50 MiB | Schneeböen aus `Gusts/` |

Die Kennungen beschreiben Effektfamilien. Für die Löschung war der vollständige Pfad ausschlaggebend. Beispielsweise gehört `Gusts/PlayerW02A.tga` weiterhin zum Spiel.

### Schnee und Schmelze

[Der S02/S04-Export](../dev/export_playerframe_snow.py) erzeugt die fünf Wachstumsreihen, Rissbilder, Restkanten und Abrissanimationen. Danach erzeugt [der Oberflächenexport](../dev/export_playerframe_surface.mjs) die nassen Zustände und den Wiederaufbau. [PlayerFrameSurface.lua](../Skycoat_Palettes/Blizzard/PlayerFrameSurface.lua) ordnet 245 Tauphasen direkt den 125 gemeinsam genutzten R05-Dateien zu. Vollbilder und trockene Restkanten bleiben die Übergangspunkte.

[Die Schneeprüfung](../dev/proof_playerframe_snow.py) folgt den Lua-Verweisen einschließlich der geteilten Reste. Die Taumaske der ursprünglichen PNG-Studie dient noch dem Wiederaufbau-Beispiel im Master.

### Regen und Böen

[Rain.lua](../Skycoat_Palettes/Blizzard/Rain.lua) setzt den ersten Film an der vom Layout gewählten Position ein. Die einzelnen Ablaufbahnen am Porträt bleiben unabhängig. Die Farbvorlage `Water.png` liefert weiterhin den nassen Farbton für die tauende Eisglasur. [IceWind.lua](../Skycoat_Palettes/Blizzard/IceWind.lua) fügt die aktuellen Schneeböen direkt an der jeweiligen Schichtposition ein. Damit entfallen die früheren Platzhalter in der Winterpalette.

Die Prüfungen für Ränder, Schutzzonen, Übergänge und Zeichenreihenfolge verwenden die aktiven Paletten. [Die Sturmvorschau](../dev/previews/preview_storm_gusts.mjs) zeigt dieselbe Schneedecke links in Ruhe und rechts mit den drei Böenvarianten. Editierbare Quellen unter `docs/art/` bleiben außerhalb des [Release-Pakets](../.pkgmeta).

## Renderer und alte Codepfade

[ProfileDriver.lua](../Skycoat/Engine/ProfileDriver.lua) steuert die Wiedergabe über [ProfilePlayback.lua](../Skycoat/Engine/ProfilePlayback.lua). [ProfileMotion.lua](../Skycoat/Engine/ProfileMotion.lua) und native FlipBooks übernehmen Bewegung innerhalb dieses Renderers. Es gibt keinen parallel geladenen Kontur- oder Native-Renderer. Die [historischen Tests](../tests/historical/README.md) verweisen auf frühere Git-Stände.

- **Wetterauflagen bleiben dauerhaft passiv.** Der alte Eingabepfad der Wetterdemo und der entsprechende Eintrag in der Abarbeitungsliste wurden entfernt. Beim Laden wird die alte Kontoeinstellung gelöscht. [Tests für gespeicherte Einstellungen](../tests/engine/profile_choice.lua) und [Wetterdemo](../tests/engine/passive_weather.lua) sichern das ab. Die Verschiebefunktion des Minimap-Buttons bleibt erhalten.
- **Entfernte Reste.** Dazu gehören ungenutzte Hilfen für Ablagerung und Konturgeometrie, alte Abflussmarkierungen, interne Adapterlisten, der Export von Kontur-Interna und eine ungenutzte Testhilfe. Skycoat liest weiterhin ältere Materialdaten.
- **Profiling.** [profile_frames.py](../dev/profile_frames.py) und [compare_render_paths.py](../dev/compare_render_paths.py) prüfen offline die Bindungen für Spieler, Ziel, Aktionsleiste und Questtracker. Für die [CPU-Zeit im Spiel](effect-architecture.md#ingame-messen) alle geladenen Skycoat-Module im Addon Profiler erfassen. Für [preview_art.py](../dev/previews/preview_art.py) ist kein Aufrufer im Repository bekannt. Vor einer Löschung externe Skripte prüfen.

## Reproduzierbare Prüfung

Im Repository mit Python, `lupa.lua51`, Pillow und Node.js ausführen. Die zusätzlichen [Pakettests](Release.md) benötigen die dort angegebenen Gazette- und BigWigs-Versionen.

```sh
python dev/pipeline/audit_weather_assets.py --csv /tmp/skycoat-media.csv
python tests/run.py
node --test tests/assets/*.mjs
python dev/proof_playerframe_snow.py
```

[Das Prüfwerkzeug](../dev/pipeline/audit_weather_assets.py) lädt die Addons im Lua-Testclient, erfasst die fertigen Profile einschließlich der Aktionsleisten und besucht die Onboarding-Seiten. Die CSV enthält Pfad und Dateigröße der unregistrierten Medien. Fehlende und unregistrierte Dateien sowie Abweichungen zwischen Lua-Bestand und TOC führen zu einem Fehler. Das Werkzeug löscht keine Dateien.

### Historisches Ergebnis der ersten Bereinigung

- Die Daten aller 161 registrierten Profile einschließlich der Ebenenreihenfolge entsprachen dem Stand unmittelbar vor der Grafikbereinigung.
- Nach zehn Sekunden Aufwärmzeit ergaben vier Szenen mit je 1.200 simulierten Frames dieselben Lua-Instruktionszahlen und dieselben Prüfsummen der sichtbaren Texturzustände. Die 281.943 Zustände verteilen sich auf klares Wetter (2.400), Schnee (110.343), Regen (146.400) und Sand (22.800).
- 112 Lua-Programme, 165 Node-Tests, acht Workflow-Tests und die fünf Schneevarianten bestanden. Das von BigWigs gebaute ZIP enthielt genau die 5.113 Dateien der beiden ausgelieferten Addons. Alle Dateien wurden mit dem Arbeitsstand verglichen.
- The portable exporter checks the existing PlayerFrame assets offline. Visual sign-off in WoW Forever is pending.
