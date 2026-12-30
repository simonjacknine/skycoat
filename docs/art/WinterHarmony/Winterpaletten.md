# Skycoat · Winterpaletten

Stand 15. Dezember 2026 · WoW Forever 71346 · Refs #5

Die vier [Konzeptbilder](../concepts) zeigen denselben Verlauf von leichtem Puder über eine kompakte Decke bis zu schwerem Schnee mit Eis, Verwehung und Tauwasser. Für diese Überarbeitung dient die bemalte Schneekante des [Spielerrahmens](../PlayerFrame-Winter/README.md) als Materialreferenz. Die gemessenen Konturen jedes Elements bleiben erhalten.

## Sanfte Schneekuppen · 22. Dezember 2026

Bei anhaltendem Schneefall ohne Tauprozess bestimmt die Niederschlagsstärke die Aufbauzeit. Auch leichter Schnee kann die volle Auflage erreichen. Bei einer Pause in der Kälte bleibt die erreichte Höhe erhalten. Bei Tauwetter gilt weiterhin die Bilanz aus Zuwachs und Schmelze.

Der [Konturexport](../../../dev/snow_profiles.mjs) verarbeitet die vorhandenen PNG-Ebenen offline. Auf geraden Leisten glättet er die Schneemenge entlang der Auflage und bildet die gemalten Falten zwischen Schatten und Kuppe ab. Die XP-Hälften werden erst danach getrennt. An engen oder gebogenen Kanten glättet er die Wachstumsschwellen innerhalb der gemalten Maske. Zielrahmen und Minimap behalten ihre Bruchstücke. Die dünnen S03-Schneelippen haben bereits gekoppelte Aufbauschritte und behalten ihre eigenen Masken.

Für den Export die Skripte unter `dev/export_*.mjs` ohne `--fit` starten. `action_winter`, `action_vertical`, `tracker_weather`, `chat_winter`, `minimap_winter`, `minimap_controls`, `target_winter`, `immersive_buttons` und `immersive_chat` vor `immersive_hud` ausführen. Die innere Lippe braucht die fertigen Tauphasen von Ziel und Spieler. Die vorhandenen Spielermotive bleiben die Materialreferenz.

Der [Konturtest](../../../tests/assets/snow_profiles.mjs) misst die Höhe jeder Spalte als Summe der Deckkraft in Texeln. Für die Rauheit berechnet er das quadratische Mittel der zweiten Differenzen ohne die äußeren vier Prozent auf jeder Seite. Auf den beiden Kharanos-Leisten sank dieser Wert in Stufe 8 von 9 bei V04 von 0,873 auf 0,060 und bei V03 von 0,820 auf 0,059. [Der Kharanos-Test](../../../tests/engine/profile_cold_snow.lua) prüft beide Leisten bei 80 % Schneefall und −12 °C. Die Sichtprüfung im Spiel steht aus.

## Vergleich mit den Aufnahmen

| Bereich | Auffälligkeit im HUD | Umsetzung |
| --- | --- | --- |
| [Spieler und Ziel](../concepts/skycoat_playerframe_concept.jpg) | Einzelne helle Körner, kräftig blauer Eisrand am Ziel, runde abfallende Stücke | Gemeinsame Flockenformen, milchiger Eisansatz, durchscheinende Bruchkante und ausfransender Schnee. Die längeren Spitzen sitzen an breiteren Wurzeln. |
| [Minimap](../concepts/skycoat_minimap_concept.jpg) | Die Punkte um die Rundung und die seitliche Eisplatte wirken vom Ring getrennt. | Der Fall endet am Außenbogen. Die Eisplatte übernimmt die Reflexe des Rahmens. Kartenfläche, Kompass, Zeit und Beschriftung bleiben frei. |
| [Leisten](../concepts/skycoat_actionbar_concept.jpg) | Senkrechte Streifen im XP-Schnee, abrupte Trennung in der Mitte, unterschiedliche Körnung an den Enden | Gemalte Falten, eine kühlere Unterseite und eine weich auslaufende Innenkante. Die XP-Schneedecke nutzt 1024 × 16 statt 2048 × 8 Texel. Die Halbbreiten entstehen aus denselben Vorlagen. |
| [Questkopf](../concepts/skycoat_questtracker_concept.jpg) und Chat | Schmale gerade Auflagen, gestapelte helle Inseln auf der transparenten Chatseite | Der Questkopf und die Chatoberkante teilen die Lichtkante. Am Chat läuft der seitliche Reif nach unten aus. Die freie Fläche um die Scrollleiste trennt weiterhin die beiden Kontakte. Die obere Schicht liegt hinter den Reitern. |

## Wetterpaletten im Renderer

| ID | Motiv | Verhalten |
| --- | --- | --- |
| S01 V02 | Pulverschnee, taumelnde Flocken und nahe Kristalle | 29 vorhandene Filmbögen. Drei Tiefenebenen pro vorberechnetem Bild. 24 UI-Einheiten pro Sekunde, nominal 2,4 Sekunden je Durchlauf. 64 Bilder beim Spieler und 32 auf den übrigen Flächen. |
| S02 | Schneedecke | Die Höhe folgt der Menge. Schatten an der Auflage und helle Kämme folgen der jeweiligen Kontur. |
| S03 | Verdichtete Schneelippe | Die gemalte Kante von Spieler, Ziel und Ring bleibt auch bei wenig Schnee zusammenhängend. |
| S04 | Schneerutsch und Abriss | Beim Gleiten folgen die Flocken dem Rand. Größere Büschel verlieren im Fall feinen Staub und werden kleiner. Der Abriss der Schneelippe bleibt ein eigenes Ereignis. |
| I01 und I02 | Reif und Eisfilm | Reif sitzt am Metall, der vorhandene Eisfilm verbindet die gefrorenen Bereiche. |
| I03 | Eiszapfen | Breitere Wurzeln, schmale helle Spitzen. Der Platz über Text und Bedienelementen begrenzt die Länge. |
| I04 | Bruch und Splitter | Kurze Bewegungsspur auf der tatsächlichen Flugbahn. Spitze und Restkante passen im ersten Bild zusammen. |
| I05 | Eisplatte und Eisrutsch | Spieler, Ziel und Minimap verwenden dieselbe Schattierung beim Aufbau, Abbruch und Wiederanfrieren. |
| W01 und W02 | Eiswind und Schneeböen | Die bestehenden Windbahnen bleiben an ihre Kontaktflächen und Auslöser gebunden. |
| R04 und R05 | Tropfen und Schneeschmelze | Wasser läuft an den bisherigen Kontakten ab. Die aktualisierten Schneemasken lassen die nassen Reste in derselben Kontur schmelzen. |

Bei sichtbarer XP-Leiste bleibt die Hauptreihe frei. Leiste 2 links lässt die rechte XP-Hälfte frei, Leiste 3 rechts die linke. Jede aktive Zusatzreihe trägt ihre eigene Auflage. Bei beiden Reihen pausieren die XP-Effekte. Die Flügel der Endstücke bleiben unabhängig.

## Quellen und Prüfung

- [Flockenrezept](flurries.json), [Kontaktflächen](master.json), [Flockenpinsel](../../../dev/player_flurries.mjs) und [Verteilung](../../../dev/surface_flurries.mjs). Jede Fläche hat einen festen Startwert. Die beiden XP-Hälften verwenden dieselben Flugbahnen wie die volle Breite, mit einem weichen Übergang über 14 Texel an der inneren Kante.
- [Schneematerial](../../../dev/rail_snow.mjs), [Eiskontakte](../../../dev/ice_contact.mjs), [Platten](../../../dev/ice_plate.mjs) und [Partikel](../../../dev/particles.mjs). Der Export integriert die Bewegung über 52 ms für Schneebüschel, 43 ms für Pulver und 21 ms für Eis. Bestehende Wind- und Regenbilder behalten ihre eigene Bewegung.
- Die Exporter verwenden die PNG-Master. `--fit` berechnet die dafür vorgesehenen Ebenen neu. Für eine erneute Produktion in einem separaten Arbeitsverzeichnis die vollständigen Master und vorhandenen PlayerFrame-S04-Bilder bereithalten. Die Exporter für `particles`, `playerframe_winter`, `playerframe_surface`, `target_winter`, `minimap_winter`, `action_winter`, `action_vertical`, `chat_winter`, `tracker_weather` und `winter_harmony` liegen unter `dev/export_*.mjs`.
- Die geänderten 1.016 TGA-Dateien umfassen vor und nach dem Export je 222.414.704 Byte. Der erneute Export stimmt bytegenau mit den Spieltexturen überein. Alle Effekte nutzen vorhandene Texturpfade, Anzeigeebenen, Zeiten und native FlipBooks. Es gibt keine neuen Lua-Updates oder Texturwechsel im Spiel.

## Leistung und offene Sichtprüfung

Die historische Offline-Messung umfasste Spieler, Ziel, Minimap und Kopfzeile. Je fünf abwechselnde Läufe pro Stand mit je 12.000 Wetteraktualisierungen. Median der mittleren Lua-Zeiten in Mikrosekunden pro Aktualisierung. Die Zeitwerte schwanken bei identischem Lua-Code. Die Anzahlen blieben in beiden Ständen gleich.

| Szene | Vorher | Nachher | Sichtbare Ebenen am Ende | Texturzuweisungen im Messlauf |
| --- | ---: | ---: | ---: | ---: |
| Schnee | 21,19 µs | 20,00 µs | 45 | 3.675 |
| Gefroren | 19,46 µs | 20,60 µs | 30 | 2.457 |
| Ausgeblendet | 2,00 µs | 1,95 µs | 0 | 0 |

In allen drei Szenen gab es während der Messung null Geometrie- und UV-Aufrufe. Die Messung erfasst weder GPU-Zeit noch Bildrate des Clients. Für den [Leistungsvergleich im Spiel](../../effect-architecture.md#ingame-messen) die CPU-Zeit mit einem externen Addon wie Addon Profiler messen. Für die Abnahme im Spiel sind insbesondere die hellen Kanten vor Gras und Stein, die Chat-Reiter bei Mausbewegung, der Übergang bei einem Leistenwechsel und der Bruch bei UI-Skala 0,75 und 1,00 zu prüfen. Die senkrechten Aktionsleisten verwenden weiterhin das vorläufige Raster.
