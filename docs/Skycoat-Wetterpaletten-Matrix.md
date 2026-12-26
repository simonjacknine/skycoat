# Skycoat · Wetterpaletten-Matrix und Abarbeitungsliste

[Regen, Sturm, Nässe und Tropfen vom 16. Dezember 2026](art/Rain/README.md) mit Kontaktflächen, Export und Offline-Prüfung. Die Abnahme im Client steht aus.

[Immersive und die neuen Innenflächen](art/Immersive.md) · [Winterpaletten vom 15. Dezember 2026](art/WinterHarmony/Winterpaletten.md) mit Konzeptvergleich, Profilen, Bewegungsphasen und Leistungsmessung.

Die Matrix legt fest, welche passiven Wetterauflagen das native WoW-Forever-HUD und optional [Next!](effect-architecture.md#next-und-questtargets) verwenden. Die Original-UI bleibt unverändert. Wärme steuert Tauen und Trocknen. Luftfeuchte ist ein Klimawert. Eigene Hitze-, Tauperlen- und Lichtpaletten L01/L02 gehören nicht zum Umfang von [Renderer #7](https://github.com/simonjacknine/skycoat/issues/7).

**Stand der Prüfung**

Der [Lua-Test der Matrix](../tests/profile_weather_contract.lua) vergleicht 161 Kombinationen aus Ziel und Basislayout mit den tatsächlichen Registrierungen. Er prüft außerdem die Klassensignale anhand simulierter Clientmeldungen und der Vorschau. Der [Palettentest](../tests/profile_palette_residency.lua) prüft Varianten und das Nachladen einzelner Ebenen. **Die Sicht-, Eingabe- und Leistungsprüfung in WoW Forever ist für alle Zeilen offen**, insbesondere bei UI-Skalierung 0,75 und 1,00. Die Arbeitsschritte und Referenzen stehen in Abschnitt 5.

## 1. Sollmatrix nach Layout und Zeichenklasse

Jede Zeile fasst nur gleich ausgestattete Layouts zusammen. Angegeben ist die Vereinigung ihrer Varianten einschließlich Immersive. Ein Strich bedeutet, dass dafür keine Klasse vorgesehen ist. Einzelne Motive, Effektstufe, Schalter, reduzierte Bewegung, belegte Kanten und die tatsächlich erkannte Geometrie können die Auswahl einschränken. Bei unbekannter Form bleibt die Fläche frei.

- **Schnee** umfasst Bank (`snow`), Fall (`snowfall`), loses Rutschen (`snowslide`) und den Abriss der Lippe (`snowlip`).
- **Eis** umfasst Reif (`ice`), Saum (`icefringe`), Glasur samt Plattenabriss (`glaze`, `iceplate`), Zapfen samt Bruch (`icicle`) und Splitter (`icechips`). Die beiden Abrisse verwenden die Bruchbilder ihrer jeweiligen Auflage.
- **Wasser** bündelt unter „Regen“ den Fall (`rain`), den Film (`rainfilm`) und Regentropfen (`runoff`). „Film“ allein umfasst nur `rainfilm`. „Schmelze“ bezeichnet `meltwater`.
- **Wind** trennt W01 (`wind`), W02 für Schneeverwehungen (`snowdrift`) und Eiswind (`icewind`). **Sand** trennt Flug D01 (`sandstorm`) vom trockenen und nassen Belag D02/D03 (`sand`). H02 ist `fog`.
- **Nur Vorschau** führt Sturmregen (`storm`, W02-Regenbilder) und L03 (`lightning`). Die übrigen Klassen sind durch Live-Wetter, Klima oder vorhandenes Material erreichbar.

| Layout | Schnee | Eis | Wasser | Wind | Sand | H02 | Nur Vorschau |
|---|---|---|---|---|---|---|---|
| Spieler PortraitOn und normales Ziel PortraitOn C60 | Bank, Fall, Rutschen, Abriss | Reif, Saum, Glasur, Zapfen, Splitter | Regen, Schmelze | W01, W02, Eiswind | D01–D03 | ja | Sturmregen, L03 |
| Minimap, Standardring | Bank, Fall, Rutschen, Abriss | Reif, Saum, Glasur, Zapfen | Regen, Schmelze | W01, W02, Eiswind | D01–D03 | ja | Sturmregen, L03 |
| Minimap, Gebietsleiste | Bank, Fall | Reif, Saum | Regen, Schmelze | W02, Eiswind | D01–D03 | ja | Sturmregen, L03 |
| Minimap, Tracking, Kalender und Addon-Anzeige | Bank, Fall | Reif, Saum | Regen | W02, Eiswind | – | – | Sturmregen |
| Questtracker, primärer Kopf mit und ohne C60 | Bank, Fall | Reif, Saum | Regen, Schmelze | W01, W02, Eiswind | D01–D03 | ja | Sturmregen, L03 |
| XP, ganz, links oder rechts | Bank, Fall | Reif, Saum | Regen, Schmelze | W01, W02, Eiswind | D01–D03 | ja | Sturmregen, L03 |
| Aktionsleisten 1–8, waagerechte und senkrechte Außenkanten | Bank, Fall, Rutschen | Reif | Regen | W01, W02, Eiswind | D01–D03 | ja | Sturmregen, L03 |
| Tastenflächen im passenden Raster, nur Immersive | Bank, Fall | – | Regen, Schmelze | – | – | – | Sturmregen |
| Greif und Wyvern, C60 links und rechts | Bank, Fall, Rutschen | Reif | Regen | W02, Eiswind | D01–D03 | ja | Sturmregen, L03 |
| Mikromenü und Taschenleiste, nur Immersive | Bank, Fall | – | Regen, Schmelze | – | – | ja | Sturmregen |
| Chat 1–10, rechte Kante mit oder ohne Innenfläche | Bank, Fall, Rutschen | Reif, Saum | Regen, Schmelze | W02, Eiswind | D01 | ja | Sturmregen |
| Chat 1–10, Oberkante | Bank, Fall | Reif, Saum | Regen, Schmelze | W01, W02 | D01–D03 | ja | Sturmregen, L03 |
| Chat mit Eingabefokus, rechte Kante | Bank | Reif, Saum | – | – | – | – | – |
| Chat mit Eingabefokus, Oberkante | Bank | Reif, Saum | Film | – | D02/D03 | – | – |
| Next! Tracker, unteres Metallsegment | Bank, Fall | Reif, Saum | Regen, Schmelze | W01, W02, Eiswind | – | ja | Sturmregen, L03 |
| Next! Picker, Kopf 268 × 31 | Bank, Fall | Reif, Saum | Regen, Schmelze | W01, W02 | D01–D03 | ja | Sturmregen, L03 |
| Next! Master oder einzelner Kompass | Bank, Fall | Reif, Saum | Regen, Schmelze | W02, Eiswind | – | ja | Sturmregen, L03 |
| Next! Objective Bar, waagerecht | Bank, Fall | Reif, Saum | Regen, Schmelze | W01, W02, Eiswind | – | ja | Sturmregen, L03 |
| Next! Objective Bar, senkrecht | Bank, Fall, Rutschen mit Platte | Reif, Saum | Regen, Schmelze | W01, W02, Eiswind | – | ja | Sturmregen, L03 |

### Geometrie und Schutzflächen

- Spieler und Ziel schützen Porträt, Name, Level, Balken, Auren und Zauberanzeigen. Für Elite- und seltene Ziele fehlen eigene Referenzen. Bei der Minimap bleiben Kartenscheibe und Kompass frei. Die drei kleinen Buttonprofile sind unabhängig vom Ring. Für Rotation und C60 fehlen eigene Messvorlagen.
- Der Questtracker belegt den primären Kopf und lässt Questzeilen, Icons, Schalter und Scrollfläche frei. Beim [Chat](art/ChatFrame1-RightRail/Winter/README.md) gelten die Zeilen für angedockte und abgedockte Fenster. Links, Tabs, Eingabe, Cursor, Scrollleiste, Größenänderung und die Filterzeile des Kampflogs schützen.
- Sichtbare XP verdrängt die Außenkante der Hauptleiste. Leiste 2 lässt rechts Platz für XP, Leiste 3 links. Beide zusammen unterdrücken das XP-Profil. Der XP-Eissaum und das Schmelzwasser innen benötigen Immersive. Tastenränder bleiben unabhängig von der Außenkante. Symbolmitten, Hotkeys und Zähler freihalten. Endstücke benötigen sichtbare native Ornamente. Die senkrechten Raster 4 und 4 + 5 sind Entwürfe.
- [Next!](../Skycoat/ProfileNext.lua) lässt das transparente Trackerfenster frei. Beim Picker bleiben Titel, Kampfhinweis, Tasten, Suchfeld und Zielzeilen frei. Nur der Picker trägt Sand. Ein einzelner Kompass nutzt auch mit Zierplatte die Einzelgeometrie. Mehrere Kompasse ohne Platte teilen sich die Windspuren, die Beläge bleiben auf den einzelnen Flächen. Nur die senkrechte Leiste mit Platte hat zusätzlich loses Rutschen. Symbol, Picker-Pfeil und Klickflächen bleiben geschützt.

## 2. Auslöser und Grenzen

**Live-Eingang**

[Live.lua](../Skycoat/Live.lua) liest `Clear`, `Rain`, `Snow`, `Sandstorm` und `Miscellaneous` aus `C_Weather.GetCurrentWeather()`. Die [generierte Forever-API](https://raw.githubusercontent.com/Gethe/wow-ui-source/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/WeatherScriptDocumentation.lua) beschreibt `intensity` als Zahl ohne dokumentierte Endpunkte oder Stufengrenzen. Skycoat interpretiert Werte von 0 bis 1 als kontinuierliche Stärke. Bei fehlenden, geschützten oder unplausiblen Messwerten für aktiven Niederschlag gelten in der Automatik 32 %.

Für Schnee und Regen steht 0 % für aus, ein positiver Wert unter 40 % für leicht, 40 bis unter 70 % für mittel und ab 70 % für stark. Die Anzeigeschwellen orientieren sich an der [Einteilung des Serveremulators TrinityCore](https://github.com/TrinityCore/TrinityCore/blob/master/src/server/game/Weather/Weather.cpp#L267-L286). Auch unter 27 % zeigt Skycoat schwachen Niederschlag, wenn Forever ausdrücklich Regen oder Schnee meldet. Bei Sand bleiben die Drittel erhalten. Drei geordnete manuelle Messpunkte entsprechen 32, 62 und 100 %. Für Schnee und Regen interpoliert Skycoat zwischen ihnen auch bei absteigender Skala. Relative Vorschauen zu Zeit und Klima übernehmen die aktuelle Stärke.

Die Simulation verwendet die volle Genauigkeit. [ProfileMotion.lua](../Skycoat/ProfileMotion.lua) steuert die sichtbare Wirkung in Prozentschritten. Bei S01 ändern sich Deckkraft und Falltempo gemeinsam. Der [Spielerrahmen](art/PlayerFrame-Winter/README.md#s01-v02--flocken-über-der-schneekante) hat zusätzlich fünf Flockendichten. Die drei R01-Regenmuster wechseln bei einzelnen Spuren ab 40 und 70 %. Auf Spielerrahmen, Zielrahmen, Minimap-Ring und Questtracker wechselt die erste Spur bei 35 und 65 %, die zweite bei 45 und 75 %. So entstehen fünf Kombinationen. Beläge, Wind und die drei Effektprofile bleiben unabhängig von dieser Darstellung.

Zum Vergleichen lassen sich mit `/skycoat test night snow 28%` oder `/skycoat test night rain 55%` ganze Prozentwerte vorgeben. `/skycoat intensity 85%` ändert die Stärke im laufenden Test, `/skycoat live` kehrt zum aktuellen Wetter zurück. `/skycoat measure` zeigt den Messwert und die wirksame Stärke.

| Quelle | Aufbau und Grenzen |
|---|---|
| Klar oder 0 % in der Automatik | Kein neuer Niederschlag. Bei 0 % Schnee ohne Ortsklima entsteht kein neuer Kälteimpuls. Frühere Temperatur wirkt vorübergehend nach. Ein bekanntes kaltes Klima kann weiterhin Reif und Zapfen bilden. Ortsnebel und Bodenstaub bleiben möglich. |
| Regen | Fall speist Regenfilm und Tropfen. Schmelzwasser hat einen eigenen Zulauf. Der sichtbare Film verwendet das Maximum aus Regen- und Schmelzfilm. |
| Schnee | Fall speist die Bank. Ohne Tauen kann auch leichter Schnee langfristig volle Deckung erreichen. Die Stärke steuert das Tempo. Lose Partikel setzen einen freiliegenden Belag voraus. |
| Frost und Schmelze | Reif, Eissaum, Zapfen und kurze Eiswindstöße sind auch bei trockener Kälte möglich. Glasur und Platte brauchen gefrorenes Wasser oder Schnee mit Reif. Beim Tauen entstehen Schmelzwasser und Restfilm. |
| W01 und Schneeverwehung | Ab 50 % Regen oder Schnee beträgt der W01-Zielwert 32 %. Ab 80 % steigt er bei Regen auf 100 %, bei Schnee auf 62 %. W02 verweht freiliegenden, nicht tauenden Schnee bei Windkraft über 0,40. Bei Schneefall erreicht die Windkraft höchstens 0,60. |
| Schneeabriss S04 | Bei mindestens 80 % Schneefall muss das W01-Signal von unter 0,50 auf mindestens 0,50 steigen. Eine bereits bruchbereite, freiliegende Bank von mindestens 75 % darf dabei nicht tauen. Mit freigeschaltetem Bruch löst sich die Lippe einmal je Belag. Dauerhaft starker Schneefall ab leerer Fläche genügt nicht. |
| H02 | Maximum aus Ortsnebel und Wetterdunst durch Regen, Schnee oder Sandsturm. Dämmerwald 75 %, Tirisfal 50 %, Scharlachrotes Kloster nur bei erkanntem Friedhof 50 %, Ruinen von Lordaeron in Instanz 2999 50 %. Unterstadt hat keinen eigenen Nebel. H02 erzeugt keine Nässe. |
| Sandsturm und trockener Boden | D01 übernimmt den Sandwind allein. Ein Sandsturm kann H02 und D02 ergänzen. Trockener Sandboden liefert höchstens ⅛ Grundbelag. Ab einem Sandwert von 50 % kann bei klarem Wetter oder 0 % eine leichte D01-Drift mit 20 % auftreten, ohne eigenen Dunst oder W01. Regen stoppt den Bodennachschub, verdunkelt und erodiert den Sand. |
| Innen, Ortswechsel und Neustart | Unter Dach endet die Zufuhr von Außenwetter. Normale Innenräume haben mindestens +20 °C. Erkannte eisige Passagen schützen vor Schmelze. Nur ausgewiesener Innennebel bleibt möglich. Beim Ortswechsel wirkt vorhandenes Material weiter. Login und Reload starten mit leeren Flächen. |
| Miscellaneous oder unbekannt | Kein neuer Niederschlag und kein Gewitter. Vorhandenes Material reagiert weiter auf das verfügbare Klima. |
| Vorschau | Nur `storm` liefert Ladung für Sturmregen und L03, etwa mit `/skycoat test night storm heavy`. Blitze brauchen zusätzlich aktivierte Blitze und normale Bewegung. Die Periode beträgt 11,3 s mit Startversatz je Seed. Die Testarten `wind`, `fog` und `frost` können auch unabhängig vom Ort Szenen auslösen. |

Für [Klima](../Skycoat/Zonenklima.md), [Intensität](../tests/live_intensity.lua), [relative Vorschau](../tests/live_relative.lua), [Windschwellen](../tests/live_wind.lua), [Schneedecke und Abriss](../tests/live_snow_cover.lua) und [Ortsnebel](../tests/local_fog.lua) gibt es eigene Beispiele und Offline-Prüfungen.

---

## 3. Effektklassen und Paletten-Aufträge

Die **Startbudgets** sind Planwerte für die Produktion. Abschnitt 1 nennt die registrierten Klassen. P steht für passgenaue Auflagen je Formfamilie, S für gemeinsame Sets mit eigenen Ankern, P/S für die Kombination. Eine Variante umfasst alle zusammenhängenden Phasen. Kleine statische Sets und kurze Loops sind besser als ein großer Atlas mit kaum unterscheidbaren Bildern.

| ID | Effektklasse / Effekt | Form | Start → Ziel | Bilder / Zustände pro Variante | Abnahmepunkt |
|---|---|---|---|---|---|
| S01 | Partikel · fallende Flocken | S | 4 → 8 | 4–6 Loopbilder oder statische Sprites mit vorberechneter Bahn | Unterschiedliche Flocken; gleiches Tempo bei niedrigerer Bildrate |
| S02 | Auflage · Pulverschnee und Schneebänke | P | 4 → 8 | 6: leer, Ansatz, leicht, mittel, voll, Rest | Gleiche Silhouette pro Familie, freie Kanten, kein Formenwechsel beim Wachstum |
| S03 | Auflage · Kruste, Schneelippe, Verwehung, flache Taschen | P | 3 → 6 | 4 Aufbauphasen + 2 Abbauphasen | Lippe und Basis bleiben deckungsgleich; ungeeignete Kanten auslassen |
| S04 | Übergang · rutschender/wegwehender Schnee, Schneeabriss | P/S | 3 → 6 | 6–8: Lösen, Gleiten, Abgang | Übergang beginnt exakt an der zuvor sichtbaren Auflage |
| I01 | Auflage · Frost, Reif, Eiskristalle | P | 4 → 8 | 5: Ansatz, Wachstum, voll, Schrumpfen, Rest | Eis wächst entlang Materialkante, nicht über Text |
| I02 | Auflage · feuchte Glasur, dünnes Eis, gefrorene Pfütze | P | 3 → 6 | 5: nass, beginnend gefroren, Eis, tauend, restnass | Wassermaske → Eis → Wasser passt am selben Ort |
| I03 | Kantenanhang · Eiszapfen, gefrorene Perlen | P/S | 4 → 8 | 5 Wachstum, 2 Tauzustände; passende Bruchform | Ansatzpunkt bleibt fix; Zweige und Spitze passen zu I04 |
| I04 | Übergang · Eisbruch, splitterndes Eis und fallende Zapfen | S, gekoppelt | 4 → 8 | 6–8: Bruch, Fall, Ausblenden | Fragment-IDs an I03 koppeln; kein fremder Zapfen beim Bruch |
| I05 | Übergang · Eisplattenabriss mit rutschender Scholle und verbleibender Bruchkante | P/S, an I02 gekoppelt | 2 → 4 | 4 Zustände: geschlossen, angerissen, gelöst/rutschend, verbleibende Restkante (danach I02-Taufolge) | Scholle und Rest aus derselben I02-Variante ableiten; entlang des vordefinierten Wegs gleiten und abgehen lassen. Nur an freigegebenen Außenkanten. |
| R01 | Partikel · Regen, schräge Tropfen, Einschlag | S | 4 → 8 | 4–6 Fallbilder; 4–6 Spritzbilder | Bewegungsrichtung stimmt; dezent am UI, keine Vollbildwand |
| R02 | Auflage · Tropfenperlen aus Regen | P/S | 3 → 6 | Ansatz, klein, groß, Ablauf, Rest | R02 und R04 für Regentropfen nutzen `runoff`. Schmelzwasser hat eine eigene Klasse. |
| R03 | Auflage · Wasserfilm, nasser Rand, Pfütze | P | 3 → 6 | 5: erste Nässe, Film, Pool, trocknender Rand, trocken | Nässe bleibt nach dem Wetterwechsel sichtbar; keine Textverdeckung |
| R04 | Ablauf · Rinnsal, Schmelzwasser, Überlauf | P/S | 3 → 6 | 6–8 je Bahn; 4 Ring-/Ripplebilder | Austritt und Laufbahn bleiben auf der definierten Kontur |
| R05 | Übergang · Antauen und Schneereste | P, gekoppelt | wie S02 | 6: volle Auflage → nasser Rand → Inseln → Restfilm | Startform identisch zum passenden S02-Landepunkt; Endbild passt zu R03 |
| H02 | Atmosphäre · Nebelschwaden, Dunst, Staubhauch | S | 4 → 8 | 128 Phasen je Schleife mit weichem Dichtewechsel | Nahtloser Übergang zwischen Varianten, Schutzflächen bleiben transparent |
| W01 | Atmosphäre · Windstreifen, Wirbel, Böen | S | 4 → 8 | 6–8 mit Links-/Rechts-Variante | Böen haben Anstieg und Abklingen; Spiegelung nur bei neutralen Assets |
| W02 | Partikel · Schneeverwehung oder Sturmregen | S | 3 → 6 pro Material | Anheben, Verwehen und Absetzen bei Schnee | Sturmregen nur in der Vorschau. Sandwind läuft über D01. |
| D01 | Partikel · Sandkorn, Aufprall, Abpraller, Sandfahne | S | 4 → 8 | 4–6 Flugbilder, 4 Aufprallbilder | windabhängige Richtung, Windschatten respektieren |
| D02 | Auflage · Sandbank, Kamm, Saum | P | 4 → 8 | 8 Massenstufen | Trocken und nass behalten dieselbe Kontur |
| D03 | Übergang · nasser Sand | P | wie D02 | 8 passende Nässebilder | Abdunkeln, allmählicher Abtrag bei Regen und Aufhellen beim Trocknen. Kein eigener Schlammfluss. |
| L03 | Lichtimpuls · Blitzreflex in der Vorschau | S mit P-Maske | 3 → 5 | Anstieg, Spitze, Abklang | Abschalten und reduzierte Bewegung prüfen |

**Produktionsregel I05:** Die volle I02-Auflage, Rissmaske, ablösbare Platte und Restkante erhalten denselben Ursprung und dieselbe transparente Leinwand. Am Ablösepunkt ergänzen sich Platte und Restkante pixelgenau zur vorher sichtbaren Eisauflage. Bahn und Skalierung sind pro Layout vorgegeben. Die Bahn muss beim Erstellen frei von geschützten Bereichen sein; passt sie nicht, wird I05 dort ausgelassen. Kein Nachmessen, keine Live-Kollisionen. I05 ist separat schaltbar. Spieler, normales Ziel C60 und Minimap-Ring besitzen eigene Bruchbilder. Die Sichtprüfung im Client steht aus.

**Verbindliche Kennung:** `<build>/<ui-profil>/<effekt-id>/<variante>/<phase>`. Zu jedem Paket: Original-Screenshot, Quellen-/Buildreferenz, normierte Anker, Schutzmaske, gemeinsame transparente Leinwand, Phasenfolge mit Dauer, Kontaktbild der Folge, Test-Loop, RGBA-Master und WoW-Textur-Export. Produktionsdatei zeigt nur den Effekt, nie den Rahmen oder einen Hintergrund. Passgenaue Teilbilder werden nicht bei jeder Skalierung neu generiert.

---

## 4. Übergangsmatrix: Material bleibt erhalten

*Pfeile sind gerichtet.* Mehrere Schichten dürfen parallel auslaufen oder einsetzen. Ein Zwischenzustand braucht nur dann eigene Bilder, wenn zwei vorbereitete Phasen nicht sauber an derselben Maske anschließen.

| Von → Nach | Sichtbarer Übergang | Verwendete Familien / Regel |
|---|---|---|
| Klar → Schnee | erste Flocken, dann Ansatz; Auflage wächst vom vorhandenen Rest | S01 + S02/S03 |
| Schnee → Sonne / warm | langsames Tauen, Tropfen, Restfilm, dann trocken | S02 → R05 → R04/R03 → trocken |
| Schnee → klar und kalt | neue Flocken stoppen; Schnee und Eis bleiben passend zur Temperatur | S01 aus, S02/I01/I03 halten |
| Schnee → Regen | Schnee wird nass, sinkt ab und läuft aus | S02 → R05 + R01/R04 |
| Regen → Schnee | Tropfen nehmen ab; Wasserfilm bleibt oder friert; Schnee baut darauf auf | R01 ↓, R03 → optional I02, S01/S02 ↑ |
| Regen → klar / trocken | Film und Pfützen trocknen nach | R01 aus, R04/R03 auslaufen lassen |
| Regen → Frost | Wasserperlen und Wasserfilm gefrieren am gleichen Ort | R02/R03 → I02; I03 nur an gültiger Kante |
| Frost → Regen / warm | Eis wird nass. An einer geeigneten Kante kann sich eine Platte lösen. Zapfen tauen ab. | I01 taut, I02 → optional I05 mit Restkante → R03/R04. R01 setzt ein. |
| Frost → trocken / warm | Reif zieht sich zurück, eine geeignete Eisauflage kann abrutschen. | I01 taut. Bei I02 optional I05 mit Restkante, dann R04-Schmelzwasser und R03 → trocken. |
| Klar ↔ Nebel | einziehen und sanft ausdünnen, keine Kantenablagerung | H02 |
| Schneefall ↔ starker Schneefall | Lose Schneeschicht driftet. Die Lippe kann beim Eintritt ins starke Windband einmal abreißen. | W01 und W02, S04 nach Abschnitt 2. S02 behält sein Motiv. |
| Ruhig ↔ Wind in der Vorschau | Böen bewegen loses Material. | W01, optional W02/S04 |
| Klar → Sandsturm | Körner, Böen und danach Ablagerung an windgeschützten Kanten | D01 und H02 → D02. Kein W01. |
| Sandsturm → klar | Körner und Staub legen sich. Der Saum erodiert langsam. | H02 sinkt auf den Ortswert, D01 und D02 auf den jeweiligen Bodenwert. |
| Sandsturm → Regen | Regen dämpft Staub, Sand dunkelt nach und wird abgetragen. | D02 → D03 mit R01 und R03 |
| Regen → Sand | Feuchter Sand trocknet auf der gleichen Kontur. | R03 mit D03 → D02, bei Sandwind D01 |
| Sand ↔ Schnee/Frost | Altauflage als eigener Rest erhalten; keine spontane Umfärbung; neue Schicht baut darüber auf | D02 plus S02/I01, getrennte Schichten |
| Regen → Gewitter → Regen in der Vorschau | Sturmregen und gegebenenfalls Blitze wechseln mit normalem Regen. | W01 abhängig von der Stärke, Sturmregen und L03 nur bei Gewitter. Regenfilm erhalten. |
| Außen → Innen → Außen | Außenpartikel stoppen, Schicht bleibt oder trocknet/taut; beim Austritt aktuelles Wetter übernehmen | Ausgangsschichten erhalten; keine neue Außenablagerung innen |
| Jedes Wetter → Unknown → bekannt | keine fremde Palette erzwingen; sicheren Grundzustand und Materialkontinuität wahren | neue Emission stoppen; zuletzt gültiges Material kontrolliert behandeln |
| Gleicher Zustand, Intensität steigt/sinkt | Zieldichte pendelt sich ein, sichtbare Phase läuft weiter | keine neue Variante, keine sofortige Leerung |
| Zweiter Wetterwechsel mitten im Übergang | von tatsächlich angezeigter Phase zum neuen Ziel verzweigen | keine Rückkehr zum Startbild, Variante und Anker behalten |

Bei weiteren Kombinationen gelten die Auslöser aus Abschnitt 2. Prüfe jede Richtung separat. Schichten dürfen parallel auslaufen und einsetzen. Vorhandenes Material reagiert auf die neue Temperatur und Nässe. Das Motiv bleibt bis zum Abbau erhalten.

---

## 5. Abarbeitungsliste mit Lieferungen je Welle

### Welle 0 · Aufnahme und Geometrie
- [x] [Bestand und fehlende UI-Vorlagen](art/README.md) mit den Layouts und Ankern der Adapter abgeglichen. Stand 13. Dezember 2026.
- [ ] Forever-Build, UI-Skalierung und DPI/Pixelkalibrierung dokumentieren.
- [ ] Für sämtliche Elemente in Abschnitt 1 Originalaufnahme, Mess-JSON, zulässige Innen-/Außenform und Schutzmaske anlegen; Adapter und Chat eindeutig kennzeichnen.
- [ ] Profile und Ordnerkonvention festlegen; billige Fallbacks definieren: kein Asset bei nicht verifizierter Form, kein Wetter auf geschützten Regionen.
- [ ] Zwei Referenzskalen plus native Referenzgröße vergleichen. Anker und Kontur müssen bei gleicher Layoutform passen.
- [ ] Die Wiedergabe bleibt von laufenden Geometrieabfragen frei. Bei fehlendem Profil die Fläche auslassen. Ring und separate Minimap-Buttonprofile auf Klickbarkeit prüfen.

### Welle 1 · Erste Produktionswelle für den kompletten Zyklus
- [x] PlayerFrame V01–V05 und normaler TargetFrame C60 V01–V04 · [Gemeinsame Schneekanten, Eis und Tauübergänge](Schnee-Eis-Uebergaenge.md) offline geprüft. Der Testbuild enthält die motivgebundene Innenlippe für Target V02 und den stufenweisen Wiederaufbau der Player-Schneelippe. Die Ingame-Abnahme bleibt offen.
- [x] PlayerFrame · [Winterpalette](art/PlayerFrame-Winter/README.md) und [Eisglasur und Tauwasser](art/PlayerFrame-Surface/README.md) für S01/S02/S03, I02/I03/I04 und R03/R04/R05 produziert und offline geprüft. Fünf S02-Motive mit passenden Taufolgen liegen vor.
- [x] PlayerFrame · I05 V01 an der rechten Außenkante mit Einmalclip, Kontaktbogen, Abtauen und Wiederaufbau aus der Restkante offline geprüft.
- [ ] PlayerFrame · Ingame-Abnahme aller Welle-1-Schichten und native CPU-/FPS-Messung mit demselben Seed auf beiden UI-Skalierungen durchführen.
- [x] Minimap · [Standardring V01](art/Minimap-Standardring/Winter/README.md) mit S01/S02/S03, I01/I02/I03/I04 und R03/R04/R05 produziert und offline geprüft.
- [x] Minimap · [Konzept](art/concepts/skycoat_minimap_concept.jpg) in V01 umgesetzt. Die obere Gebietsleiste trägt S02, I01, I03, R03, R04 und R05. Der Ring erhält stärkere untere Schneetaschen und W02. Die fünf Wettersituationen nutzen dieselbe Ablagerung. Tracking, Kalender und Addon-Anzeige haben eigene Profile.
- [x] Minimap · [S02 und S04 an den Ringschultern](art/Minimap-Standardring/Winter/README.md#vier-schneedecken-und-abriss-s04) für den Testbuild vorbereitet. Je Motiv drei Bruchstufen, eine freie Bahn, anhaftender Rest, Wiederaufbau und Abtauen. Beide Skalen offline geprüft.
- [x] Welle 1 · Mindestens vier Schneesilhouetten pro Profil offline umgesetzt. Der PlayerFrame hat fünf. Ring und obere Gebietsleiste haben vier abgestimmte Paare. Das Motiv bleibt bis zum vollständigen Abtauen erhalten.
- [ ] Minimap · Referenz V01 in WoW Forever bei 0,75 und 1,00 abnehmen, danach V02–V04 prüfen. Kartengelände, Nordmarke, Gebietsname, Abgang an beiden Seiten, Klicks und Mouseover im Kampf, Reload, Rückkehr zur Kälte und Umschaltung auf drehende Karte prüfen. Tracking, Kalender und Addon-Anzeige separat prüfen.
- [x] Minimap · I05 V01 am rechten Außenbogen mit freier Bahn, Kontaktbogen, Abtauen und Wiederaufbau aus derselben Restkante offline geprüft.
- [ ] I05 im Client auf zwei UI-Skalierungen prüfen: kein Sprung beim Ablösen, Restkante bleibt liegen und taut; kein zweiter Abriss derselben Platte beim Wetterwechsel, Schutzflächen bleiben frei. Mit I05 aus muss I02 ohne Abriss normal abtauen.
- [x] Minimap · [Offline-Tests](../tests/profile_minimap_variants.lua) für Schneefall, Wind, kalten Ruhezustand, Tauen, Wiederaufbau und Regen. [Zapfenbruch, Eisabriss und Trocknen](../tests/profile_minimap_winter.lua) mit aktivem PlayerFrame geprüft.
- [ ] Beide Profile in WoW Forever vom klaren Wetter über Schnee und kalten Ruhezustand bis zum Abtauen in der Sonne und Trocknen prüfen. Zusätzlich Schnee → Regen sowie Wachstum und Bruch desselben Zapfens testen.
- [ ] CPU-Zeit im externen Addon Profiler und FPS separat messen. Szene, Seed, UI-Skalierung und Effektstufe für den Vergleich festhalten. Sichtbaren Schnee, ruhende Auflagen und ausgeblendete Effekte getrennt prüfen. Skycoat enthält keinen internen Benchmark.

### Welle 2 · Abdeckung aller nativen Ziele und Wetterfamilien
- [x] TargetFrame · [Winter V01 für den normalen C60-Rahmen](art/TargetFrame-PortraitOn-C60/Winter/README.md) produziert und offline geprüft. S01–S04, I01–I05, W02 und R03–R05 mit Abriss am rechten Porträtbogen und am linken Leistenende. Zielwechsel und belegte Unterkante im Lua-Test geprüft.
- [x] TargetFrame · [V02–V04 und Vergleich mit V01](art/TargetFrame-PortraitOn-C60/Winter/README.md#vier-schneedecken) für den Testbuild produziert. Vier S02-Konturen mit jeweils neun Stufen, eigener R05-Taufolge, S04-Abriss und drei Reparaturbildern. Alle zwölf Bruchzustände auf beiden Skalen offline geprüft.
- [ ] TargetFrame · V01, anschließend V02–V04 in WoW Forever bei 0,75 und 1,00 mit gefülltem Porträt, Auren, Zauberleiste und Ziel des Ziels prüfen. Zielwechsel im Kampf, Klicks, Reload, Wiederaufbau, Abtauen und CPU/FPS messen. Elite und seltene Ziele brauchen eigene Studioaufnahmen.
- [x] ActionBar · [Winter V01–V04](art/ActionBar-Winter/README.md) für die waagerechte Hauptleiste, die Zwölferreihe, beide C60-Greifen und den nativen EXP-Atlas produziert und offline geprüft. Vier Studio-Kompositionen, neun S02-Stufen mit R05, I01, S01, W02 und loses Pulver am Gefieder. Die EXP-Hälften sind Ausschnitte desselben Motivs.
- [x] XP · [Studio-Master für Vollbreite, rechts und links](art/XP-Bar-Varianten/README.md) mit eigenen Messungen aus Build 71427. Bei beiden Reihen dient eine vierte Ansicht ohne Wetterfläche als Bildkontrolle.
- [ ] ActionBar · V01 in WoW Forever bei 0,75 und 1,00 abnehmen, anschließend V02–V04 prüfen. Rahmenkontakt, Symbole, Tastenbelegung, Procs, Klicks, Reload, Greifen und Wechsel der Leisten 2/3 mit echter EXP-Anzeige prüfen. Der gestreckte Studio-Rahmen belegt die native Größe nicht.
- [x] ActionBar · [Senkrecht 4 und 4 + 5](art/ActionBar-Vertikal/README.md) als technischen Entwurf V01 am nativen Zwölferraster angebunden und offline geprüft. Je Leiste eine Kappe und zwei Seiten für I01, S02 mit R05, S01 und W02. Die eingeklappte Leiste hinterlässt keine Animationen.
- [x] ActionBar · [Lose Schneeklumpen V01](art/ActionBar-Schneerutschen/README.md) an beiden Greifen und den Flanken der Hauptleiste, der waagerechten Zusatzleisten und der senkrechten Leisten 4/5. Drei wettersensitive Häufigkeitsstufen, Pulverzerfall und Schutzbereiche offline geprüft. Ingame-Abnahme bei beiden Skalen offen.
- [ ] ActionBar · Originalaufnahmen und Mess-JSON für 4 allein sowie 4 + 5 nachreichen. Innenkanten, Tasten, Hotkeys, Procs, Klicks und Wechsel der Leisten im Client bei 0,75 und 1,00 prüfen. Keine Freigabe auf Basis des Rasters.
- [x] ActionBar · [Horde-Wyvern links und rechts](art/ActionBar-Horde-Wyvern/README.md) aufgenommen. Originalbild, Messaufnahme, Studio-JSON und zwei getrennte SVG-Vorlagen für die C60-Anker sind vorhanden.
- [x] ActionBar · [Beide Horde-Wyvern](art/ActionBar-Horde-Wyvern/README.md) mit eigenen Konturen produziert und offline geprüft. I01, S02/R05 V01–V04, S01, S04 mit je zwei Rutschbahnen, Eiswind und Schneeverwehung. Gemeinsames Schneemotiv mit Haupt- und EXP-Leiste.
- [ ] ActionBar · Beide Wyvern im vollständigen HUD bei 0,75 und 1,00 prüfen. Zuerst V01, dann V02–V04. Flügelöffnungen, Augen, Seitenwechsel, erste Taste und Abstände zu EXP, Zusatzleisten, Menü und Taschen prüfen.
- [ ] ActionBar · Für weitere senkrechte Leisten, kürzere, mehrreihige und unvollständige Raster fehlen native Bild- und Messreferenzen. Die dynamische Anpassung der Streifen ist im Lua-Test abgedeckt.
- [x] Chatfenster · [Winter V01](art/ChatFrame1-RightRail/Winter/README.md) für die native rechte Kante mit I01, S02/R05, S01, W02 und losem S04. Die obere Auflage bleibt hinter den Reitern, die Unterkante bleibt frei. An- und abgedockt sowie mit Eingabefokus im Lua-Test geprüft.
- [ ] Chatfenster · Andockzustand und Eingabefokus in getrennten Studio-Aufnahmen vermessen. Alpha-Kontur, Filterleiste, Links, Tabs, Scrollen und Größenänderungen bei 0,75 und 1,00 im Client abnehmen.
- [x] Quest Tracker · [C60-Kopf „All Objectives“](art/QuestTracker-PrimaryHeader-C60/README.md) allein und mit einer Zielzeile aufgenommen.
- [ ] Quest Tracker · Weitere Ansichten laut [Vorlagenübersicht](art/README.md) prüfen. Die Klassen des primären Kopfes an beiden Layouts im Client abnehmen.
- [x] [H02 Nebel und Dunst V01–V03](art/Fog/README.md) für Spieler, Ziel, Minimap mit Kopfzeile, Aktionsleisten, Endstücke, XP, Chat, Tracker-Hauptkopf und optionale QuestTargets-Flächen offline geprüft. 21 Konturen mit je 128 nativen Phasen. Abnahme im Client offen.
- [x] [Sand und Sandsturm V01](art/Sand/README.md) für Spieler, normales Ziel C60, Minimap und Kopfzeile, Tracker-Hauptkopf, Chatkanten, Aktionsleisten, EXP und beide Endstückpaare produziert. D02/D03 mit je acht Massenstufen ausschließlich auf tragenden Oberkanten. D01 zeigt Böen, Abrutschen und freien Fall. Die Seiten bleiben bei Windstille frei. Fünf Ansichten der Konzepttafeln und Windstille offline geprüft.
- [ ] Sand V01 bei 0,75 und 1,00 im Client abnehmen. Lesbarkeit, Fokus im Chat, Zielauren, beide Fraktionen, EXP-Teilung, Regen, Innenräume und CPU prüfen. Senkrechte Leisten bleiben bis zur Studio-Messung ein Entwurf.
- [ ] Je Profil Schnee/Eis, Regen/Schmelze, Wind, Sand und Nebel getrennt prüfen. Sturmregen und Blitz in der Vorschau abnehmen.
- [ ] Für jede Klasse in Abschnitt 1 das Formpaket oder gemeinsame Set mit Ankern und Schutzmaske abgleichen. Auch Layouts ohne die jeweilige Klasse gezielt prüfen.
- [ ] Chat separat testen: laufende Nachrichten und Links, Tabs, Eingabe, Scrollen, Resize, abgedockter Chat, transparenter Hintergrund; keine Beeinträchtigung der Lesbarkeit oder Eingabe.
- [ ] Alle definierten gerichteten Übergänge prüfen; Demo-Seed und Intensität im Testprotokoll festhalten. Zusätzlich einen schnellen Wetterwechsel mitten im Übergang und Innenraumwechsel prüfen.

### Welle 3 · Erweiterungen und Freigabe
- [x] [Next! Tracker, Picker und Kompassleiste](effect-architecture.md#next-und-questtargets) mit den vorhandenen Kantenpaletten offline prüfen. Integrationstests mit Next! 1.9.17, 1.9.18 und `main`, zusätzlich 1.9.19 als simulierte Versionsangabe auf dem Stand `d3046ff`.
- [ ] Für [#25](https://github.com/simonjacknine/skycoat/issues/25) Studio-Aufnahmen ergänzen. Position, Eingabe, Kampf, UI-Skalen sowie Reload im Client abnehmen.
- [ ] Next! Master Button und Objective Bar in Forever UI Studio vermessen und die Auflagen im Spiel prüfen.
- [ ] Erweiterte Variantenbudgets erst nach Sichtprüfung erreichen. Varianten nach Silhouette, Ablagerungsrichtung und Material unterscheiden, nicht nur nach Helligkeit.
- [ ] Lesbarkeit auf hellem und dunklem Grund, Ansichten bei mehreren Skalen, keine Alpha-Säume und saubere Loops prüfen. Texturen bei inaktiver Phase nicht neu setzen, Partikelbewegung unabhängig vom Zeichenintervall halten.
- [ ] Jede Linie im Inventar hat: Profil-ID · Effekt-ID · Varianten geplant/abgenommen · Phasen komplett · Übergänge geprüft · Client-Test · Status. Statusfolge: **offen → Referenz verifiziert → produziert → im Client geprüft → freigegeben**.
- [ ] Kein Release, solange ein Pflichtprofil unzugeordnet ist, eine Material-Übergangskette sichtbare Sprünge hat oder Chat/Icons/Klicks beeinträchtigt werden.

### Vorlage für einen konkreten Arbeitsauftrag

- [ ] **Profil / Effekt / Wetter:** `<forever-build>/<ui-profil>/<effekt-id>`
- [ ] **Input:** unveränderte Referenz, Koordinaten-JSON, erlaubte Fläche, Schutzmaske, Material- und Lichtreferenz
- [ ] **Output:** `N` zusammengehörige Varianten, je `Phasenliste`; RGBA-Master, WoW-Export, Kontaktbogen, Vorschau-Loop
- [ ] **Prüfung:** transparente Kanten, korrekte Anker, stabile Variante, Übergänge mit Vorgänger/Nachfolger, Ingame-Abnahme bei drei Skalen
- [ ] **Status / Belege:** `offen` · Prüflink · Freigabe

Die [Zielschlüssel](../Skycoat/Model.lua), die [Ladereihenfolge der Paletten](../Skycoat_Palettes/Skycoat_Palettes.toc) und die [Zeichenklassen](../Skycoat/ProfileClasses.lua) bilden den aktuellen Codebezug. Die [Effektarchitektur](effect-architecture.md) dokumentiert die Profilbindungen.
