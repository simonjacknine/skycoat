# Skycoat · Wetterreise, Effektklassen und Paletten

> Historical snapshot · [2026-12-08](../../Archive.md) · See the archive for current guidance.

> Historischer Entwurf für den früheren Konturrenderer. Der aktuelle [Profilvertrag](../../effect-architecture.md) ersetzt diesen Plan.

## Ausgangspunkt und Aufgaben

Basis ist `28e3615` auf `skycoat/effect-architecture-pilot`. Der Nutzer hat die Wetterreise mit vollständiger Abdeckung pro Seed gewählt. Eine alternative Einzelvorschau hätte Effekte isoliert gezeigt. Die Reise erhält sichtbare Übergänge wie Regen auf Schnee und das Abschmelzen bei Wärme.

1. Material- und Animationszeit in Live-Wetter, Tests und Demos trennen.
2. Einer sichtbaren Effektinstanz abhängig von ihrem Zustand eine Aktualisierungsklasse zuweisen.
3. Seed-Wetterreise mit nachvollziehbarer Effektabdeckung erstellen.
4. Neun Bildpaletten mit je 100 nutzbaren Varianten erstellen und an Innenflächen und Außenkanten anbinden.
5. Gegen den Ausgangsbuild messen, Darstellung, Interaktionen und Speicher prüfen, ZIP bauen und lokal installieren.

## Zwei Zeitachsen

Beide Regler beziehen sich unabhängig auf die verstrichene Echtzeit. **Simulation speed (%)** (0–200) führt Materialzeit und die Häufigkeit der Materialschritte. Das umfasst Aufbau, Schmelzen, Befeuchten, Trocknen, Wachstum, Ablösung und das Erreichen einer Auslöseschwelle. **Effect speed (%)** (0–300) führt Flug, Fall, Gleitbewegung, Glitzern, Dampf und laufende Wellen. Ein bereits abgelöstes Stück behält bei Änderung der Materialrate seine Flugphase und Fluggeschwindigkeit. Bei Simulation 0 steht der Aufbau, begonnene Animationen dürfen enden. Bei Effect 0 steht die Bewegung, Material darf sich weiterentwickeln. Niederschlagsdichte und lokale Windbedingungen können sich mit dem Wetter ändern. Der gewählte Regler darf die Zeitachse des anderen nie skalieren. Ein Reglerwechsel setzt weder Materialmassen noch laufende Flüge zurück.

Physikalische Landungen werden genau einmal verrechnet. Bei eingefrorener Materialzeit sammelt der Renderer beendete Übergänge für die nächste zulässige Materialverrechnung. Die Wetterreise hat eine eigene Szenenzeit. Die Vollständigkeitsprüfung nutzt beide Regler bei 100 %, alle Module sichtbar, normale Bewegung und freigegebene Blitzreflexion. Im Benutzerprofil gelten weiter die gewählten Sichtbarkeits-, Blitz- und Bewegungseinstellungen.

## Aktualisierungsklassen

Die folgende Tabelle dokumentiert die ursprüngliche Auslegung für 0.18.1. Ab 0.18.2 gelten für Aufbau und Abbau 2 ms bei 100 % Simulation, für sanfte Bewegung 200 ms und für schnelle Bewegung 15 Aktualisierungen pro Sekunde. [Aktuelle Fristen](../../effect-architecture.md)

| Klasse | Normale Frist | Familien und Zustandswechsel |
| --- | --- | --- |
| Ruhend | Ereignisgesteuert | Fertige Eiszapfen, ruhender Reif, gefrorene Pfützen und Tropfen, gesetzte Schnee-/Staubflächen, trockene Sandrücken, konstantes Licht. Wecken durch Material-, Licht-, Geometrie- und Sichtbarkeitsänderung. |
| Aufbau und Abbau | Richtwert 200 ms bei Simulation 100 % | Schneewehen, Eiszapfenwachstum, Kruste, Vereisung, Kondensation, nasse Stellen, Trocknungsränder, festgesetztes Sediment, Schmelzwasserzufluss und Dünenaufbau. Änderungen werden gebündelt. |
| Sanfte Bewegung | Richtwert 80 ms | Nebelschleier, Dampf, Hitze, Lichtwechsel, Reflexionen, Glitzern, Sterne und langsame Sandverwehung. Konstante Farb- und Geometriewerte werden beibehalten. |
| Schnelle Bewegung | Richtwert 30 ms | Fallender Schnee, Regen und Tropfen, gelöste Eiszapfen und Bruchstücke, abgleitender Schnee/Sand, bewegliche Abflussportionen, Ringe, Böen und Sandkörner. Blitzbeginn und Ende haben eigene Fristen. |

Ein gemeinsamer Scheduler verwaltet Fälligkeit, betroffene Zustandskanäle und Invalidierung pro Familie und sichtbarem Rahmen. Eine feine Frist für eine Flocke zieht keine Neuberechnung der darunterliegenden Schneedecke nach sich. Bei einem zweiten Renderer für dieselbe Familie gilt dieselbe Definition. Neue Module registrieren Schlüssel, Klasse, Abhängigkeiten und Zustandswechsel. Änderungen bei Clipping, Kompass, Verdeckung oder Bindung können eine frühere Neuberechnung erzwingen. Wieder eingeblendete Frames zeigen sofort den aktuellen Zustand. Ausgelassene Zeichenphasen müssen Trefferflächen und sichtbare Texturen konsistent erhalten. Im Kampf gelten die vorhandenen Zugriffsschranken. Kein eigener OnUpdate pro Sprite.

## Bildvarianten

Je 100 unterscheidbare und deterministisch reproduzierbare Varianten für Schnee, Eis, Eiszapfen, Brucheis, Wind, Sturm, Sand, Hitze und Sonnenreflexionen. Innerhalb einer Palette bilden Untergruppen zum jeweiligen Material passende Silhouetten. Auswahl beim Erzeugen einer Ablagerung oder eines Flugs aus Seed, Familie und stabiler Instanzkennung. Gleiche Stellen flackern bei Wiederholung eines Zeichenaufrufs nicht zwischen Bildern. Bestehende semantische Kennungen bleiben für Clipping und Treffertests verfügbar. Verwendete Bildkoordinaten, Spiegelung und bemalte Alpha-Fläche müssen zusammenpassen. Texturen werden geteilt und bei Bedarf geladen. Ein automatisierter Asset-Test prüft pro Palette 100 verschiedene, sichtbare Bildinhalte und die Erreichbarkeit ihrer Auswahl.

## Vollständige Wetterreise

Im unveränderten Build wurde die gesamte 28-Sekunden-Demo mit Seed 1729 bei 30 simulierten Bildern pro Sekunde beobachtet. Sichtbare Außenregionen enthielten tatsächlich `flakes`, `icicle` und `fallingIce`. Die äußeren Sandflug-, Hitze- und Blitzfamilien erschienen im Durchlauf nicht. Ein separater Vier-Sekunden-Test mit Simulation 100 % und Effect 0/100/200 % ergab im Live-Modell 0/4/8 Sekunden Materialfortschritt.

Ein lokaler Seed-Generator ordnet Wetterkapitel ohne Zurücklegen. Innerhalb von Kapiteln bleiben erforderliche Ursachen und Folgen geordnet, etwa Vereisung → Wachstum → Bruch → Fall oder trockener Sand → Regen → nasse Düne. Kapitel decken außerdem Schnee, Tages- und Nachtlicht, Sturm und Blitz, Nebel, Tau, Wind, Kondensation und Schmiedehitze ab. Die Demo nutzt dieselben Material-, Zeichen- und Palettenpfade wie Live-Wetter. Ein Test zählt tatsächlich gezeichnete Familien einschließlich des aktuellen Lua-Schneefalls, nicht allein die ausgewählten Wetterarten. Gleicher Seed wiederholt die Reise, andere Seeds ändern Varianten und Reihenfolge.

## Abnahme und Leistungsgrenzen

Eine gemeinsame Liste benennt die tatsächlich gezeichneten Familien. Der Demotest vergleicht seine Beobachtung mit dieser Liste. Ausstehende Landungen gehören zur ursprünglichen Materialinstanz und Ablagestelle. Nach einem Zielwechsel wird der Nachfolger nie zum Empfänger einer alten Landung. Beim Umschalten zwischen Live und Vorschau bleiben die beiden Materialzustände getrennt.

Zeitmatrizen testen 0, 50, 100 und 200 % Simulation bei identischer Animation sowie 0, 100 und 300 % Bewegung bei identischer Materialzeit. Die Prüfungen umfassen Reglerwechsel während eines Falls, Timer-Schlaf, Zielverlust, Speicherstand, reduzierte Bewegung und die genaue Naht des separaten Loops. Für ruhende Zapfen müssen nach dem Aufbau weitere Zeichenaufrufe und Widget-Schreibzugriffe ohne Änderung ausbleiben. Die Zufallsauswahl darf im stabilen Zeichenpfad keine neuen Tabellen oder Texturen erzeugen.

Vorhermessung mit Lua 5.1 und dem ZIP von `28e3615`, 15 Sekunden je Szene, drei Wiederholungen und 120 simulierte Bilder/s. Die mittlere Zeit pro Bild lag bei klarem Wetter bei 0,0134 ms und bei starkem Schnee bei 0,1192 ms. Für die Abnahme beide ZIPs alternierend auf demselben Rechner messen, inklusive P95, Spitzen und Lua-Speicherzunahme. Die verbleibende Ingame-Prüfung übernimmt der Nutzer.

## Abnahmestand des lokalen Testbuilds 0.18.1

| Aufgabe | Geprüftes Verhalten |
| --- | --- |
| Zeitachsen | Alle zwölf Kombinationen aus den vier Simulationsraten und drei Effektraten sind getestet. Bereits sichtbare Partikel behalten bei pausierter Bewegung ihre Position, auch wenn der Wind weiter zunimmt. Separate Prüfungen decken den Loop, einen Reglerwechsel im Flug, Speichern und Laden sowie die Zuordnung einer Landung nach einem Zielwechsel ab. [Zeitmatrix](../../../tests/engine/independent_clocks.lua) · [Vorschau und sichtbare Positionen](https://github.com/simonjacknine/skycoat/blob/e0f08cbb49a7a331b380c7f0a199a5d8ba2d42cf/tests/preview_clocks.lua) |
| Neue und bestehende Effektmodule | Registrierte Module können zwischen allen vier Klassen wechseln. Ein ruhender Zapfen und ein gefrorener Tropfen bleiben während benachbarter Flüge stehen, ohne ihren Körper erneut einzureichen. Dampf und Reflexionen haben eigene Zeichenfristen. [Modulregistrierung](https://github.com/simonjacknine/skycoat/blob/e0f08cbb49a7a331b380c7f0a199a5d8ba2d42cf/tests/module_cadence.lua) · [Zapfen und Flüge](https://github.com/simonjacknine/skycoat/blob/e0f08cbb49a7a331b380c7f0a199a5d8ba2d42cf/tests/render_cadence.lua) · [Gefrorene Tropfen](https://github.com/simonjacknine/skycoat/blob/e0f08cbb49a7a331b380c7f0a199a5d8ba2d42cf/tests/frozen_packet_cadence.lua) · [Dampf](https://github.com/simonjacknine/skycoat/blob/e0f08cbb49a7a331b380c7f0a199a5d8ba2d42cf/tests/vapor_cadence.lua) |
| Wetterreise | Eine Reise dauert 129 Sekunden. Der Test beobachtet die sichtbaren Familien auf dem Standard-HUD, darunter den Lua-Schneefall und Schmelztropfen. Er verfolgt denselben Zapfen vom Aufbau bis zum Fall. Beide Seeds zeigen alle Familien. Eine Wiederholung bei anderer Bildrate prüft das gewählte Motiv. [Wetterreise](https://github.com/simonjacknine/skycoat/blob/e0f08cbb49a7a331b380c7f0a199a5d8ba2d42cf/tests/weather_journey.lua) |
| Paletten | Alle neun Paletten enthalten je 100 unterschiedliche sichtbare Bilder. Der Auswahltest erreicht alle 900 Texturpfade und prüft die Trefferflächen bei Zuschnitt und Spiegelung. Eine stabile Auswahl verursachte im Wiederholungstest 0 neue Texturzuweisungen. [Auswahltest](https://github.com/simonjacknine/skycoat/blob/e0f08cbb49a7a331b380c7f0a199a5d8ba2d42cf/tests/weather_palettes.lua) · [Bildprüfung](https://github.com/simonjacknine/skycoat/blob/e0f08cbb49a7a331b380c7f0a199a5d8ba2d42cf/dev/make_weather_palettes.py) |
| Leistung und Auslieferung | Der Vergleich enthält die gepackten Stände von `28e3615`, `ffb4baa`, 0.18.0 und 0.18.1. Die Werte für mittlere Zeit, P95, Spitzen und Allokationen stehen im [Messbericht](../../reports/performance-0.18.1.md). |

Die technische Prüfung erfolgt im Lua-5.1-Testclient. Die Sichtprüfung in WoW Forever und die CPU-Anzeige auf dem Spielrechner gehören zum anschließenden Spieltest.
