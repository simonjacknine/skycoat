# Skycoat · Wetter auf den UI-Flächen

Stand 15. Dezember 2026 · Refs #5 und #7 · Offline geprüft

Subtle behält die Grundeffekte. Balanced bleibt die Voreinstellung und zeigt die bisherige Immersive-Darstellung der mitgelieferten Paletten. Immersive ergänzt die in der Vorlage markierten Innenflächen. Ein gespeicherter Wert von 3 wählt die neue höchste Stufe. Alle drei Stufen teilen sich den Wetterzustand und die bisherige Materialsimulation.

## Neue Paletten

| Fläche | Auflage und Bewegung | Freiraum |
| --- | --- | --- |
| [Aktionsleisten](ImmersiveButtons/master.json) | Drei asymmetrische Motive mit sechs Stufen für Aufbau und Tauwetter. Flocken und ablaufendes Wasser haben eigene Bewegungsfolgen. Auf der Standardreihe tropft es an den Plätzen 1, 4, 8, 10 und 12. | Bei den 45er-Tasten bleiben Symbolmitte, Tastenkürzel, Mengen und Namenszeile ausgespart. |
| Mikromenü, Schlüsselbund und Taschen | Zwei unabhängig verankerte Streifen für die native waagerechte Anordnung des Referenzbilds. Eigene Auflagen für beide Greifen und beide Wyvern. | Bei abweichenden Abständen der äußeren Tasten blendet Skycoat den jeweiligen Streifen aus. |
| XP | Kurze, durchscheinende Eisspitzen und Schmelzwasser am freiliegenden Abschnitt. | Leiste 2 lässt rechts Platz, Leiste 3 links. Sind beide sichtbar, ruht der XP-Effekt. Bei sichtbarer XP-Leiste entfällt die Außenkante von Leiste 1 in allen Stufen. Die Innenflächen bleiben in Immersive aktiv. |
| [Spieler, Ziel, Karte und Questkopf](ImmersiveHUD/master.json) | Schnee und Eis wachsen vom Rahmen nach innen. Flocken ziehen über die Kante. Wasser läuft von den Auflagen herab. | Namen, zentrale Porträtfläche, Stufe, Kartenmitte, Nordmarkierung, Questüberschrift und Schalter haben Schutzflächen. |
| [Chat](ImmersiveChat/master.json) | Vier Materialstufen, sieben Tropfstellen und eine bewegte Flockenschicht unterhalb der oberen Kante. | Die Ebene bleibt hinter Text und Reitern. Beim Tippen pausiert die Bewegung. Bei aktiver Filterzeile im Kampflog entfällt der Innenbereich. |

[Schnee auf Tasten](ImmersiveButtons/Full.png) · [Aufbau und Abtauen](ImmersiveButtons/Growth-Thaw.png) · [Bewegung auf den Tasten](https://raw.githubusercontent.com/simonjacknine/skycoat/f8fded920efa1f2073ef665b2a0fa828353debc6/docs/art/ImmersiveButtons/Motion.webp) · [Innenflächen im HUD](ImmersiveHUD/preview.jpg) · [Flocken im Chat](https://raw.githubusercontent.com/simonjacknine/skycoat/f8fded920efa1f2073ef665b2a0fa828353debc6/docs/art/ImmersiveChat/Snowfall.webp) · [Schmelzwasser im Chat](https://raw.githubusercontent.com/simonjacknine/skycoat/f8fded920efa1f2073ef665b2a0fa828353debc6/docs/art/ImmersiveChat/Thaw.webp)

Die Aufnahmen zeigen vorbereitete Ebenen auf Referenzbildern. Bei den Tasten zeigt der Bewegungsnachweis beide Schleifen gleichzeitig zur Prüfung der Positionen. Im Spiel steuert der Wetterzustand jede Klasse separat.

## Laufzeit und Prüfung

Die Standardreihe, die Standardspalte und jede der beiden Bedienleisten verwenden jeweils eine Auflage und zwei native Animationsfolgen. Ein unvollständiges Raster erhält pro belegter Zelle ein statisches Motiv, mit Flocken oder Tropfen an ausgewählten Stellen. Skycoat berechnet die Anordnung beim Binden des Layouts. Keine der neuen Ebenen benötigt ein eigenes OnUpdate oder Mausereignisse.

Historische Messung mit Lua 5.1 und nachgebildeten WoW-Rahmen. Fünf Durchläufe zu je 12.000 Wetterschritten, Seed 6257. Die Zeiten geben den Median der mittleren Dauer eines Modell- und Renderer-Schritts bei starkem Schneefall an. Die Texturgröße zählt die zu diesem Zeitpunkt sichtbaren, unterschiedlichen RGBA-Bilder ohne Treiber- oder Cachekosten.

| Testszene | Bisheriges Immersive | Balanced | Neues Immersive | Sichtbare Ebenen Balanced → Immersive | Bilddaten Balanced → Immersive |
| --- | ---: | ---: | ---: | ---: | ---: |
| Spieler, Ziel, Minikarte und Zonenleiste | 19,75 µs | 20,65 µs | 19,36 µs | 45 → 54 | 51,73 → 66,23 MiB |
| Hauptleiste, Leiste 3, freie XP-Hälfte, Greifen, Mikromenü und Taschen | 11,93 µs | 11,85 µs | 15,39 µs | 24 → 35 | 30,81 → 38,06 MiB |

Zeitunterschiede im Mikrosekundenbereich schwanken zwischen Läufen. Das sind keine Messungen von Bildrate, GPU-Zeit oder realem Grafikspeicher. Bei 1.200 konstanten Tauwetter-Schritten auf Hauptleiste, Mikromenü und Taschen gab es keine Geometrieschreibvorgänge, Texturwechsel, UV-Änderungen oder Animationsneustarts. Für den noch offenen [Vergleich im Client](../effect-architecture.md#ingame-messen) die CPU-Zeit mit einem externen Addon wie Addon Profiler bei gleicher Szene und gleichem Seed messen.

## Reproduktion

Die drei Exporter unter `dev/export_immersive_*.mjs` verwenden die zugehörigen editierbaren PNG-Ebenen. Mit `--fit` berechnen sie die Ebenen neu. Die Laufzeit lädt nur die Lua-Daten und die TGA-Dateien in `Skycoat_Palettes`. Die Tests unter `tests/assets/immersive_*.mjs` prüfen die ausgelieferten Pixel. `tests/engine/profile_immersive*.lua` prüft das Zusammenspiel mit den echten Addon-Dateien.

Zum direkten Vergleich dieselbe Szene verwenden. Nach `/skycoat test night snow heavy` und `/skycoat temperature cold` den Aufbau abwarten. Mit `/skycoat effect balanced` und `/skycoat effect immersive` wechseln. Anschließend auf warmes Wetter umschalten und die Tropfstellen beobachten. Mit `/skycoat live` zur normalen Wettersteuerung zurückkehren.
