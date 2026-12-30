# Skycoat 0.17.2 · CPU-Profil bei starkem Schnee

> Historical snapshot · [2026-12-08](../Archive.md) · See the archive for current guidance.

**Der größte gemessene Kostenblock ist das gemeinsame Zeichnen der Rahmenkanten.** In der nachgestellten Szene entfielen 78,5 % der gemessenen Skycoat-Zeit auf die neun sichtbaren Außenkanten. Die äußeren Trackerflocken, auf die der Renderer-Pilot zielt, beanspruchten im Legacy-Lauf 1,35 %. Zwei gezielte Änderungen im lokalen Versuch senkten die Zeit des Skycoat-Treibers zusammen um 15,0 %. Der Vergleich im WoW-Client steht aus.

## Was die Ingame-Anzeige aussagt

Die drei abgeschlossenen 30-Sekunden-Läufe ergaben 38,275 ms/s für Legacy, 37,747 ms/s für Lua und 38,323 ms/s für Native. Die Bildzeit am 95. Perzentil lag dreimal bei 8,25 ms. Pro Renderer liegt eine abgeschlossene Messung vor. Im späteren Screenshot läuft gerade Lua, während das Ergebnisfeld einen vorzeitig beendeten Legacy-Lauf zeigt.

Die 14 % neben Skycoat berechnet WoW aus dem Mittel der letzten 60 Profiler-Ticks. Der Nenner ist die Anwendungszeit abzüglich der Zeit aller Addons plus der Zeit von Skycoat. Die 3 % Durchschnitt und 27 % Spitze gehören zur Gesamtanzeige der Addons und verwenden andere Zeitfenster. Für den Vergleich zweier Skycoat-Builds eignen sich die absoluten Callback-Millisekunden pro Sekunde und die Bildzeitverteilung desselben Durchlaufs. [Blizzards Tooltip](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_PerformanceBar/PerformanceBar.lua#L115) · [Berechnung des Prozentwerts](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_AddOnList/AddonList.lua#L704) · [Zeitfenster des Profilers](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/AddOnProfilerConstantsDocumentation.lua#L26)

## Wie gemessen wurde

- Lokaler Pilot auf Basis von `f445071` mit Benchmark-Begleitaddon 0.17.2. Die geprüften Treiber-, Kantenrenderer- und Profilerdateien stimmen bytegenau mit der Forever-Installation überein.
- Lua 5.1 über Lupa 2.8. Aufbau mit den Spielclient-Fixtures für Minimap, sichtbaren Blizzard-Tracker, Spieler, Ziel, erste Aktionsleiste mit beiden Adlern, XP und die Next!-Buttonleiste. Das ergibt neun Außenkanten sowie zwei Innenflächen. Geometrie und Kamera bleiben fest. [Client-Fixture](../../tests/client.lua) · [Aktionsleiste](../../tests/fixtures/action_fixture.lua) · [Spieler und Ziel](../../tests/fixtures/unit_fixture.lua) · [Next!-Leiste](https://github.com/simonjacknine/skycoat/blob/23240a556660cc8f88e229b61e7ad2f88b528dda/tests/next_bar.lua)
- Dieselbe Szenenvorbereitung wie im Benchmark-Menü, 19:30 Uhr, starker Schnee, Seed 1729, Effektstufe 3, normale Bewegung, Wischen aus. Zehn Sekunden Aufwärmzeit, dann je 30 Sekunden bei 150 simulierten Frames pro Sekunde. Für die zeitlichen A/B-Vergleiche blieb der Renderer auf Legacy. Der manuelle Test plant bei bewegtem Wetter alle 49 ms eine Zeichnung ein, Live alle 100 ms. [Szenenvorbereitung](https://github.com/simonjacknine/skycoat/blob/f58a6c5e0c8d0bf561677a5f4b7ef45b69699cde/Skycoat_Benchmark/Controller.lua) · [Treiber](../../Skycoat/Core/Skycoat.lua)
- Getrennte Läufe für Zeitmessung, exakte Aufrufzähler und Stichproben des Lua-Aufrufstapels. Für den A/B-Vergleich je fünf frische Lua-Instanzen pro Variante in wechselnder, ausgeglichener Reihenfolge. Gemessen wurde mit einer hochauflösenden Uhr um den normalen Aufruf des Treibers, ohne Detail-Wrapper. Die Tabelle nennt den Median. Der Zeitaufwand der Lua-Nachbildungen von WoW-Texturmethoden geht in diese Messung ein. Die tatsächlichen Kosten im Spiel und die GPU-Arbeit lassen sich nur im Client bestimmen.

## Wo die Arbeit anfällt

| Beobachtung über 30 Sekunden | Bedeutung |
|---|---|
| 4.500 Treiberaufrufe, davon 563 vollständige Zeichenzyklen. 3.937 Aufrufe ohne neue Zeichnung lagen im Median bei etwa 0,001 ms. | Ein großer Teil der Aufrufe kehrt früh zurück. Die Arbeit pro Zeichenzyklus ist der bessere erste Ansatzpunkt. |
| 5.067 Kantenzeichnungen. Die neun Kanten zusammen beanspruchten rund 37,8 von 48,1 ms/s im separaten Detaillauf. Die Materialsimulation lag bei 1,69 ms/s, der äußere Tracker-Schneefall bei 0,65 ms/s. | Die Kanten zeichnen gemeinsam, unter anderem Minimap, Player, Next! und Leisten. Die Tracker-Zeit ist in den Kantenzeiten enthalten. |
| 47.215 Stichproben im Addon-Code, ausgelöst durch einen Lua-Instruktionszähler. 37,8 % der Stichproben enthielten die Belagsfunktion `deposits` im Aufrufstapel. | Liegengebliebenes Material ist teuer. Zum Aufwand gehören das Bestimmen des Punkts auf der Kontur, Freiraumprüfungen und Texturänderungen. Die Stichproben beschreiben Lua-Arbeit, die getrennte Zeitmessung erfasst auch Aufrufkosten. |
| 214.267 Positionsänderungen, 188.134 Größenänderungen und 360.264 Änderungen an Textur-Eckpunkten. Im zusätzlichen Lua-Renderer-Zähllauf waren alle drei Anzahlen identisch. | Der Wechsel der äußeren Trackerflocken lässt einen großen gemeinsamen Strom an Texturaufrufen bestehen. |
| 51 vollständige Layoutprüfungen und 918 Kantenauflösungen bei null erkannten Layoutänderungen. Ein Zeichenzyklus mit Vollprüfung dauerte im Median 4,29 ms, ohne Vollprüfung 2,16 ms. | Das periodische Auflösen aller Rahmen trägt zu den Spitzen bei. Ein Teil des Renderaufwands fällt auch auf diesen Frames an. |

[Kantenzeichnung und Beläge](https://github.com/simonjacknine/skycoat/blob/f58a6c5e0c8d0bf561677a5f4b7ef45b69699cde/Skycoat/Overhang.lua) · [Kontur- und Kollisionsprüfung](https://github.com/simonjacknine/skycoat/blob/f58a6c5e0c8d0bf561677a5f4b7ef45b69699cde/Skycoat/EdgeLayout.lua) · [Profiler](https://github.com/simonjacknine/skycoat/blob/f58a6c5e0c8d0bf561677a5f4b7ef45b69699cde/Skycoat_Benchmark/Profiler.lua)

## Welche Änderungen etwas brachten

| Variante im isolierten Versuch | Treiberzeit in ms/s | Änderung | p99 eines Treiberaufrufs |
|---|---:|---:|---:|
| Referenz | 46,51 | – | 4,07 ms |
| Platzierung pro Rahmen, Effektfamilie und Slot wiederverwenden | 44,02 | −5,4 % | 3,94 ms |
| Langsam wachsenden Schnee seltener zeichnen | 41,15 | −11,5 % | 3,78 ms |
| Beide Änderungen zusammen | 39,54 | −15,0 % | 3,70 ms |
| Kontrollversuch mit ausgesetzten periodischen Vollprüfungen bei festem HUD | 42,14 | −9,4 % | 2,71 ms |

**1. Platzierung zwischenspeichern.** Skycoat berechnet aus denselben Werten für Seed, Slot und Slotanzahl wiederholt Position, Texturvariante und Variation. Ein begrenzter Cache hält je Slot das letzte Ergebnis und ersetzt es, sobald sich die Eingaben ändern. Dadurch sank die Zahl der Hash-Aufrufe von 895.794 auf 59.666. Bei allen 563 Zeichnungen waren die verglichenen sichtbaren Texturdaten identisch. Alle 68 vorhandenen Lua-Testprogramme bestanden mit diesem Prototyp. Dies ist die erste Änderung, die ich für den Ingame-A/B-Test übernehmen würde. [Berechnung der Platzierung](https://github.com/simonjacknine/skycoat/blob/f58a6c5e0c8d0bf561677a5f4b7ef45b69699cde/Skycoat/Overhang.lua)

**2. Wachsenden Schnee von bewegtem Schnee trennen.** Der Prototyp verwendet die zuletzt gezeichnete Schneeauflage, wenn sie schon angewachsen ist, ihr Massenzuwachs seit dem letzten Zeichnen höchstens 0,001 beträgt und Slot, Form und Geometrie passen. Die Kontrollzeitpunkte sind über Slots und Kanten verteilt, mit fünf Zeitabschnitten pro Sekunde. Größere Zuwächse, Abrutschen und Verdampfen lösen weiter die reguläre Zeichnung aus. Flockenflug und Materialmodell behalten ihren Takt. Die Kombination mit dem Cache reduzierte die Positionsaufrufe auf 173.946, die Größenaufrufe auf 147.813 und die Eckpunktaufrufe auf 299.184.

Ein erster Versuch mit einer einfachen zeitlichen Begrenzung erreichte bis zu 3,93 UI-Einheiten Abweichung an einer Texturecke. Mit der zusätzlichen Massengrenze betrug das Maximum 0,0271 UI-Einheiten bei beidseitig sichtbaren Belägen. Bei einer von 75.990 verglichenen Belagsbeobachtungen unterschieden sich die Sichtbarkeitszustände. Für die übrigen Effektfamilien einschließlich fallender Flocken stimmten die verglichenen Daten in jedem Zeichenzyklus überein. Dieser Vergleich erfasst Texturdaten der Fixture. Vor der Übernahme müssen insbesondere Wischen, rotierende Minimap, Lichtwechsel, überlappende Icons und das An- und Ausblenden im Spiel geprüft werden.

**3. Layoutspitzen getrennt behandeln.** Die Diagnose mit ausgesetzter periodischer Vollprüfung zeigt das Potenzial bei stabiler Geometrie. Für den Spieleinsatz bieten sich die bestehenden Änderungsereignisse und gezielte Neubindungen an. Nicht gemeldete Änderungen von Drittanbieter-Frames brauchen weiterhin eine Nachprüfung. Die teuren verbleibenden Prüfungen lassen sich wie bei der bereits verteilten UI-Skalierungsbehandlung über mehrere Frames abarbeiten. Dabei müssen verdeckte Flächen und geschützte Frames im Kampf korrekt bleiben. [Layoutpfad](../../Skycoat/Core/Skycoat.lua) · [Bestehender Test für verteilte Layoutarbeit](https://github.com/simonjacknine/skycoat/blob/e0f08cbb49a7a331b380c7f0a199a5d8ba2d42cf/tests/layout_budget.lua)

## Entscheidung für den nächsten Spieltest

Zuerst die exakt wiederverwendete Platzierung isoliert gegen 0.17.2 messen. Danach den adaptiven Belagsaufbau separat hinzunehmen. Den Schneerenderer für diesen Vergleich auf Legacy lassen, denselben Charakter, dasselbe HUD, dieselbe Kamera und dasselbe FPS-Limit verwenden. Je Build mehrere 60-Sekunden-Läufe mit sichtbarem Schnee erfassen und die Reihenfolge abwechseln. Primär die Medianwerte für `Skycoat total` in ms/s, das p95 der tatsächlichen Bildzeiten und WoW-Ticks über 1 bzw. 5 ms vergleichen. Ein eigener Detaillauf liefert `SetPoint`, `SetSize` und `Changed layouts`. Abschließend das Ergebnis mit `Current scene` bei echtem Live-Schnee gegenprüfen.

## Vergleichsbuilds für WoW Forever

Die folgende Messreihe verwendet die ausgelieferten Änderungen. Pro Build liefen fünf frische Lua-5.1-Instanzen in wechselnder Reihenfolge mit Legacy, Seed 1729, neun sichtbaren Rahmenkanten und zwei Innenflächen. Auf zehn Sekunden Aufwärmen folgten 30 Sekunden bei 150 simulierten Bildern pro Sekunde. Die Tabelle zeigt den Median der fünf Laufwerte. Das p99 erfasst die Dauer eines Skycoat-Treiberaufrufs.

| Build | Enthaltene Performance-Änderungen | Treiberzeit | Spanne der fünf Läufe | p99 |
|---|---|---:|---:|---:|
| 0.17.2 | Referenz aus dem bisherigen Benchmark-ZIP | 43,94 ms/s | 43,29–44,12 ms/s | 3,952 ms |
| 0.17.3-cache | Platzierungscache | 41,92 ms/s | 41,24–43,52 ms/s | 3,844 ms |
| 0.17.3-cache-snow | Platzierungscache und adaptive Schneeauflagen | 37,48 ms/s | 37,28–37,51 ms/s | 3,606 ms |
| 0.17.3 | Zusätzlich gezielte, über mehrere Frames verteilte Layoutprüfungen | 36,06 ms/s | 35,62–37,12 ms/s | 2,135 ms |

Im vollständigen Build sank die Treiberzeit gegenüber 0.17.2 um 17,9 %, das p99 um 46,0 %. Bei unverändertem HUD ersetzten 378 gezielte Prüfungen die 51 Vollprüfungen. Die Zahl der Kantenauflösungen sank von 918 auf 390, die Spitze pro Frame von 18 auf 2. Alle neun Kanten blieben sichtbar. Änderungen an Zielen, Quests und Leisten werden ereignisgesteuert geprüft. Unangekündigte Verschiebungen und neue Hindernisse erkennt Skycoat zusätzlich durch regelmäßige Kontrollen. Bei einer globalen UI-Änderung ermittelt Skycoat die gemeinsamen Hindernisse einmal. Eine einzelne teure Prüfung kann das Zeitbudget von 0,65 ms überschreiten.

Alle Builds zeichneten in denselben 563 Frames. Der Platzierungscache senkte die Hash-Aufrufe von 895.794 auf 59.666. Nach allen drei Änderungen waren die 40.706 Beobachtungen sichtbarer bewegter Kantenflocken identisch zur Referenz. Von 75.990 Beobachtungen der Schneeauflagen unterschied sich die Sichtbarkeit eines schwachen Glanzpunkts an der XP-Leiste in einem Bild. Bei beidseitig sichtbaren Auflagen lag die maximale Verschiebung einer Texturecke bei 0,0271 UI-Einheiten. [Cache-Test](https://github.com/simonjacknine/skycoat/blob/e0f08cbb49a7a331b380c7f0a199a5d8ba2d42cf/tests/placement_cache.lua) · [Schnee und Schmelzdampf](https://github.com/simonjacknine/skycoat/blob/e0f08cbb49a7a331b380c7f0a199a5d8ba2d42cf/tests/settled_snow.lua) · [Layoutprüfungen](https://github.com/simonjacknine/skycoat/blob/e0f08cbb49a7a331b380c7f0a199a5d8ba2d42cf/tests/layout_incremental.lua)

Alle drei 0.17.3-Builds enthalten auch die Korrektur für Schmelzdampf an Aktionsleisten. Das Benchmark-Fenster zeigt die installierte Kernversion in der ersten Zeile des Berichts.

Für einen Vergleich im Spiel je Build die beiden Addon-Ordner aus dem ZIP installieren und einmal `/reload` ausführen. Für den Vergleich mit der gemessenen Szene die Effektstufe mit `/skycoat effect immersive` wählen und denselben Charakter, dasselbe HUD, einen sichtbaren Blizzard-Questtracker und dasselbe FPS-Limit verwenden. In `/skybench` die Dauer auf 60 Sekunden setzen, **Mode: Lightweight** wählen und **Legacy** unter **Visible snow** starten. Vor dem Buildwechsel die Ergebnisse festhalten. Weitere Messungen derselben Version lassen sich direkt im Fenster starten. Für die Auswertung pro Build den Median mehrerer Durchläufe von `Skycoat total` in ms/s, die p95-Bildzeit und WoW-Ticks über 1 bzw. 5 ms vergleichen. **Current scene** erlaubt die anschließende Gegenprobe bei Live-Schnee.
