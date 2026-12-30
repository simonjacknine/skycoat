# Zonenklima in WoW Forever

**Dun Morogh bleibt bei −12 °C und Winterquell bei −18 °C. In Eisenschmiede gelten +42 °C.** Vor dem Stadttor bleibt die Luft kalt. Wärme lässt Schnee und Eis tauen und die Fassung trocknen. Für Dampf und glühendes Metall gibt es keine eigenen Effekte. In Kharanos gilt das Klima von Dun Morogh, in Everlook das von Winterquell.

Mit `/skycoat climate` siehst du am aktuellen Standort die Modelltemperatur und die modellierte relative Luftfeuchte. Die Werte gelten bei Tag und Nacht. Mit `/skycoat climate Stranglethorn`, `/skycoat climate Un'Goro` oder `/skycoat climate Eisenschmiede` kannst du das jeweilige Zonenprofil im Einzeltest aufrufen.

## Eisige Höhlen und Pässe

`IsIndoors()` schützt vor neuem Niederschlag und Wind. In den folgenden Untergebieten bleibt die Luft auch unter einem Dach so kalt wie draußen. `/skycoat climate` zeigt den Ortsnamen und `Frozen shelter` an.

| Zone | Luft | Kalte Untergebiete |
|---|---:|---|
| Dun Morogh | −12 °C | Eisklamm, Südtorpass, Nordtorpass, Höhle der Frostmähnen, Der Graufelsbau |
| Alteracgebirge | −4 °C | Die Vorgebirgshöhlen, Trümmergrathöhle, Schlächtergrotte, Eisfellhöhle |
| Winterquell | −18 °C | Mazthoril, Eisdistelberge, Mondschreckensbau |
| Alteractal | −14 °C | Eisschwingenpass, Frostdolchpass, Eisschwingenhöhle, Frostwolfpass, Pass von Dun Baldar, Höhle der Wildpfoten |

Beim Betreten stoppt die Schneeschmelze sofort. Reif, Eisplatten und Eiszapfen tauen ebenfalls nicht weiter. Die Fassung kühlt allmählich ab. Sobald sie unter den Gefrierpunkt fällt, kann übriges Wasser wieder gefrieren. Ausgewachsene Zapfen können weiterhin abbrechen. Die Schneedecke behält ihr Muster.

Die Zuordnung erfordert eine passende Zone und einen bekannten Ortsnamen. Skycoat liest die lokalisierten Namen mit `C_Map.GetAreaInfo` und kennt zusätzlich deutsche und englische Bezeichnungen. Für Nord- und Südtorpass gilt die Ausnahme nur auf der Seite von Dun Morogh. In anderen oder unerkannten Innenräumen gilt weiter mindestens +20 °C, etwa in der Brauerei Donnerbräu. Eisenschmiede bleibt bei +42 °C.

[Ortsliste mit AreaTable-IDs](Climate/ClimateCatalog.lua) · [Gebietszuordnung in Forever](https://github.com/arithmandar/LibBabble-SubZone-3.0/blob/6306fdfc2b800339709f84ce1b9dc1c8de08b6b8/Data/LocalizedNameIndexes_ClassicForever.lua) · [Test der Ortswechsel](https://github.com/simonjacknine/skycoat/blob/main/tests/climate/icy_interiors.lua)

## Native Wetterstärke

Skycoat liest `C_Weather.GetCurrentWeather()` beim Wetterwechsel, bei Ortswechseln und im aktiven Betrieb alle vier Sekunden. Der [Forever-Export](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/WeatherScriptDocumentation.lua#L12-L43) nennt eine Zahl für `intensity`. Der Bereich 0 bis 1 ist eine Arbeitsannahme von Skycoat. Bei Regen, Schnee und Sandsturm liefert 0,283 direkt 28,3 % der Modellstärke. Die Bezeichnung folgt den drei Dichtestufen. Bis einschließlich ⅓ gilt „Light“, bis einschließlich ⅔ „Moderate“, darüber „Heavy“. Bei 0 endet die Zufuhr und bestehende Beläge entwickeln sich weiter.

Ohne lesbaren, endlichen Wert im Bereich 0 bis 1 nutzt Skycoat bei aktivem Niederschlag vorläufig 32 %. Klar, Sonstiges und unbekannte Wettertypen führen keinen Niederschlag zu. Vollständige manuelle Messreihen haben pro Wettertyp Vorrang und können auch eine absteigende Skala abbilden. `/skycoat measure auto` umgeht sie, `/skycoat measure manual` aktiviert sie wieder. Beide Befehle erhalten die drei Werte. `/skycoat status` zeigt die Herkunft der Stärke, den Rohwert und die wirksame Zufuhr einschließlich des Innenraumschutzes.

## Ortsnebel

Der Ortsnebel ist eine gestalterische Vorgabe. Die Werte bestimmen die Zielstärke der H02-Palette. Nebel erscheint auf unterstützten Spieler- und Zielrahmen, am Minimap-Ring und seiner Zonenleiste sowie am Kopf des Questtrackers. Er folgt auch den Kanten der Aktionsleisten, ihren Endstücken und dem freien Abschnitt der XP-Leiste. Bei den Chatfenstern 1–10 kann er an der Oberkante und der freien rechten Schiene erscheinen. Beim Tippen ruht er an beiden Kanten des aktiven Fensters.

| Außenbereich | Nebel | Dungeon | Nebel |
| --- | ---: | --- | ---: |
| Dämmerwald | 75 % | Scharlachrotes Kloster · nur Friedhof | 50 % |
| Tirisfal | 50 % | Ruinen von Lordaeron | 50 % |
| Sümpfe des Elends | 28 % | Versunkener Tempel | 24 % |
| Düstermarschen | 25 % | Tiefschwarze Grotte | 18 % |
| Krater von Un'Goro | 18 % | Burg Schattenfang | 16 % |
| Dunkelküste | 14 % | Höhlen des Wehklagens | 14 % |

Der stärkere Wert aus Ortsnebel und Wetterdunst bestimmt die Zielstärke. Der bestehende Verlauf blendet sie beim Betreten und Verlassen weich ein und aus. Die aufgeführten Dungeonbereiche behalten ihren Nebel auch bei `IsIndoors()`. Normale Innenräume und eisige Pässe unterdrücken den Außennebel. Der Nebel erzeugt weder Wasserfilm noch Wind oder Niederschlag. Über `/skycoat climate` ist der Ortswert als „Local fog“ sichtbar.

**Unterstadt** hat keinen eigenen Ortsnebel. Die 50 % der Ruinen von Lordaeron gelten in der Instanz 2999. Vor dem Eingang gilt das jeweils erkannte Außen- oder Stadtprofil.

**Scharlachrotes Kloster** hat für alle vier Flügel dieselbe Karte 189. Nur ein erkannter Friedhof erhält Nebel. Bibliothek, Waffenkammer, Kathedrale und ein unbekannter Flügel bleiben frei von Ortsnebel. Der Wechsel zwischen Flügeln aktualisiert das Profil auch bei unveränderter Karten-ID. Mit `/skycoat climate Scharlachrotes Kloster - Friedhof` lässt sich der Effekt mit dem allgemeinen Profil `/skycoat climate Scharlachrotes Kloster` vergleichen.

Skycoat prüft in dieser Instanz zuerst eine zugängliche Spielerposition auf Karte 189. Der Friedhof liegt beim [Eingang](https://github.com/azerothcore/azerothcore-wotlk/blob/master/data/sql/base/db_world/areatrigger_teleport.sql) bei rund 1689 / 1053 und reicht bis hinter Thalnos bei rund 1820 / 1416. Fehlt die Position, folgen die optionale [Dungeonkennung](https://github.com/azerothcore/azerothcore-wotlk/blob/master/data/sql/base/db_world/lfg_dungeon_template.sql) aus `GetInstanceInfo()` und eindeutige deutsche oder englische Ortsnamen. Die Vergleichsdaten stammen aus der klassischen Klostergeometrie in AzerothCore. Welche Signale der Forever-Client tatsächlich liefert, muss im Spiel geprüft werden. [Tests der Flügelerkennung](https://github.com/simonjacknine/skycoat/blob/main/tests/climate/monastery_fog.lua)

## Luftfeuchte und Bodensand

Die Spalte **Feuchte / Sand** nennt zuerst die relative Luftfeuchte in Prozent. Daneben steht das modellierte Angebot an losem Sand auf einer Skala von 0 bis 100. Bei 0 kann der Untergrund keinen Sand nachliefern. Hohe Werte stehen für reichlich lose Körner, die sich in geschützten Ecken sammeln können.

Im **Schlingendorntal** beträgt die Luftfeuchte **95 %**, im **Krater von Un'Goro** **96 %**. Die modellierte Feuchte dient der Klimaanzeige. Sichtbares Wasser entsteht durch Regen oder Schmelze. **Tanaris** hat **18 %** Luftfeuchte und **96** Punkte Bodensand, **Silithus** **15 %** und **90** Punkte. In den heißen Hallen von **Eisenschmiede** liegen die Werte bei **23 %** und **0**. Über dem **Großen Meer** beträgt die Luftfeuchte **91 %**. Das offene Wasser liefert keinen Bodensand.

Der Forever-Client meldet über `C_Weather.GetCurrentWeather()` den Wettertyp und seine Intensität. So kann er einen tatsächlichen Sandsturm melden. Für relative Luftfeuchte und verfügbaren Bodensand enthält der geprüfte API-Export keine Messwerte am Spielerstandort. Beide Größen stammen aus dem Ortsprofil. [Wetterabfrage und Felder in Build 71139](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/WeatherScriptDocumentation.lua) · [Wettertypen einschließlich Sandsturm](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/WeatherConstantsDocumentation.lua)

Bei 0 % erzeugt die Wetterart Schnee für sich genommen keine neue Kälte. Fehlt der Standort, klingt die gespeicherte Kälte allmählich ab. Ein bekanntes kaltes Ortsprofil lässt weiterhin Reif entstehen. Bei widersprüchlichen Kartenangaben hat ein bestätigter Außenweltort Vorrang vor einer alten Schlachtfeldkarte. Im Alteractal bleibt der Eisschwingenpass auch dann kalt, wenn die Unterzone nur das Schlachtfeld benennt und der Pass auf der Minimap steht.

### Simulierter Wind

Ab 50 % Intensität setzt bei Regen und Schnee leichter Wind ein. Ab 80 % weht bei Schnee mäßiger Wind, bei Regen starker Wind. Skycoat verwendet den Messwert des Clients oder bei manueller Kalibrierung die gewählte Stärke. Die Windanimation blendet beim Wechsel der Stufe sanft über.

Ab 50 Punkten Bodensand zählt der Ort als Sandgebiet. Bei klarem Wetter oder 0 % Niederschlag weht im Freien etwas Sand über trockenen Boden. Auf den Rahmen setzt sich dabei höchstens die erste von acht Sandstufen ab. Sowohl dieser leichte Sandflug als auch Sandstürme verwenden ausschließlich die eigene Animation D01. Beide lassen sich mit der Option **Sandstorm** steuern. Ein vorhandener höherer Belag aus einem Sandsturm baut sich allmählich ab. Bei Regen, Schneefall und in Gebäuden kommt kein neuer Bodensand hinzu.

## Landschaften

Jede der 44 Landschaften besitzt eine eigene Gebietskarte. Die UI-ID bezeichnet die Karte, die der Client für den Spieler meldet. Der Einzeltest versteht deutsche und englische Namen, etwa „Winterquell“ oder „Winterspring“.

| Östliche Königreiche | UI-ID | °C | Feuchte / Sand | Kalimdor und Insel Zephras | UI-ID | °C | Feuchte / Sand |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: |
| Alteracgebirge | 1416 | −4 | 62 % / 0 | Azshara | 1447 | +20 | 74 % / 0 |
| Arathihochland | 1417 | +14 | 60 % / 0 | Brachland | 1413 | +30 | 38 % / 10 |
| Brennende Steppe | 1428 | +46 | 19 % / 0 | Desolace | 1443 | +24 | 39 % / 14 |
| Dämmerwald | 1431 | +10 | 86 % / 0 | Dunkelküste | 1439 | +11 | 84 % / 0 |
| Dun Morogh | 1426 | −12 | 68 % / 0 | Durotar | 1411 | +34 | 32 % / 26 |
| Flusslande | 2548 | +20 | 78 % / 0 | Düstermarschen | 1445 | +28 | 94 % / 0 |
| Gebirgspass der Totenwinde | 1430 | +5 | 57 % / 0 | Eschental | 1440 | +17 | 83 % / 0 |
| Hinterland | 1425 | +11 | 76 % / 0 | Feralas | 1444 | +23 | 87 % / 0 |
| Loch Modan | 1432 | +9 | 71 % / 0 | Hyjal | 2482 | +5 | 73 % / 0 |
| Ödland | 1418 | +35 | 24 % / 45 | Insel Zephras | 2521 | +14 | 69 % / 0 |
| Östliche Pestländer | 1423 | +8 | 59 % / 0 | Krater von Un'Goro | 1449 | +34 | 96 % / 0 |
| Rotkammgebirge | 1433 | +21 | 59 % / 0 | Mondlichtung | 1450 | +13 | 82 % / 0 |
| Schlingendorntal | 1434 | +32 | 95 % / 0 | Mulgore | 1412 | +19 | 59 % / 0 |
| Sengende Schlucht | 1427 | +41 | 22 % / 0 | Shen'dralas | 2652 | +22 | 55 % / 4 |
| Silberwald | 1421 | +10 | 81 % / 0 | Silithus | 1451 | +36 | 15 % / 90 |
| Sümpfe des Elends | 1435 | +27 | 96 % / 0 | Steinkrallengebirge | 1442 | +9 | 61 % / 0 |
| Sumpfland | 1437 | +16 | 93 % / 0 | Tanaris | 1446 | +38 | 18 % / 96 |
| Tirisfal | 1420 | +9 | 83 % / 0 | Tausend Nadeln | 1441 | +33 | 26 % / 34 |
| Verwüstete Lande | 1419 | +31 | 28 % / 11 | Teldrassil | 1438 | +15 | 82 % / 0 |
| Vorgebirge des Hügellands | 1424 | +17 | 66 % / 0 | Teufelswald | 1448 | +8 | 76 % / 0 |
| Wald von Elwynn | 1429 | +18 | 72 % / 0 | Winterquell | 1452 | −18 | 64 % / 0 |
| Westfall | 1436 | +23 | 49 % / 2 |  |  |  |  |
| Westliche Pestländer | 1422 | +12 | 64 % / 0 |  |  |  |  |

## Hauptstädte und Schlachtfelder

Die sechs Hauptstädte führen eigene Profile. Wechselt die Ortsbezeichnung vor der Gebietskarte, kann das Addon die Stadt auch an ihrem vollständigen Namen in der angrenzenden Landschaft erkennen. Der Text „Tore von Ironforge“ bezeichnet weiterhin das Freiland.

| Hauptstadt | Englischer Name | UI-ID | °C | Feuchte / Sand |
| --- | --- | ---: | ---: | ---: |
| Darnassus | Darnassus | 1457 | +16 | 79 % / 0 |
| Donnerfels | Thunder Bluff | 1456 | +17 | 54 % / 0 |
| Eisenschmiede | Ironforge | 1455 | +42 | 23 % / 0 |
| Orgrimmar | Orgrimmar | 1454 | +37 | 28 % / 0 |
| Sturmwind | Stormwind City | 1453 | +20 | 64 % / 0 |
| Unterstadt | Undercity | 1458 | +12 | 88 % / 0 |

Bei Schlachtfeldern kann der Client sowohl eine UI-Karte als auch eine physische Karten-ID liefern. Die Wintervariante der Kriegshymnenschlucht ist an ihrer physischen Karten-ID zu erkennen.

| Ort | UI-ID | Physische Karten-ID | °C | Feuchte / Sand |
| --- | ---: | ---: | ---: | ---: |
| Alteractal | 1459 | 30 | −14 | 63 % / 0 |
| Kriegshymnenschlucht | 1460 | 489 | +17 | 66 % / 0 |
| Arathibecken | 1461 | 529 | +16 | 65 % / 0 |
| Darkspear-Inseln | 2524 | 2997 | +29 | 84 % / 23 |
| Die Schlacht um Gilneas | — | 3005 | +11 | 84 % / 0 |
| Warsongschlucht (Winter) | — | 2996 | −11 | 72 % / 0 |

## Dungeons und Schlachtzüge

Die folgenden Nummern sind die physischen Karten-IDs aus `GetInstanceInfo()`. Das Addon unterscheidet den Eingang in der Außenwelt vom Aufenthalt in der Instanz. Flügel derselben Karte teilen grundsätzlich das Klima. Der [Ortsnebel](#ortsnebel) im Friedhof des Scharlachroten Klosters ist eine Ausnahme.

### Die neun neuen Forever-Dungeons

| Deutscher Name | Englischer Name | Karten-ID | °C | Feuchte / Sand |
| --- | --- | ---: | ---: | ---: |
| Halle der Thanen | The Hall of Thanes | 3065 | +25 | 54 % / 0 |
| Ruinen von Lordaeron | Ruins of Lordaeron | 2999 | +8 | 84 % / 0 |
| Ausgrabungsstätte: Sumpfland | Excavation Site: Wetlands | 2998 | +17 | 82 % / 0 |
| Stadt Dalaran | City of Dalaran | 2959 | +17 | 58 % / 0 |
| Die Versunkene Stadt | The Drowned City | 2970 | +23 | 98 % / 0 |
| Festung Krol'dok | Krol'dok Stronghold | 3039 | +22 | 68 % / 0 |
| Alcaz-Gefängnis | Alcaz Prison | 2994 | +20 | 83 % / 0 |
| Schwarzschlundfeste | Blackmaw Hold | 2974 | +10 | 77 % / 0 |
| Terrasse des Formers | The Shaper's Terrace | 3001 | +25 | 65 % / 0 |

### Instanzen der ursprünglichen Kontinente

| Ort | Karten-ID | °C | Feuchte / Sand | Ort | Karten-ID | °C | Feuchte / Sand |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: |
| Burg Schattenfang | 33 | +9 | 79 % / 0 | Ruinen von Ahn'Qiraj | 509 | +36 | 19 % / 84 |
| Das Scharlachrote Kloster | 189 | +14 | 61 % / 0 | Scholomance | 289 | +4 | 87 % / 0 |
| Der Flammenschlund | 389 | +49 | 18 % / 0 | Schwarzfelsspitze | 229 | +39 | 27 % / 0 |
| Düsterbruch | 429 | +17 | 81 % / 0 | Schwarzfelstiefen | 230 | +48 | 21 % / 0 |
| Geschmolzener Kern | 409 | +62 | 12 % / 0 | Stratholme | 329 | +30 | 33 % / 0 |
| Gnomeregan | 90 | +24 | 51 % / 0 | Tempel von Ahn'Qiraj | 531 | +28 | 48 % / 14 |
| Höhlen des Wehklagens | 43 | +24 | 93 % / 0 | Tiefschwarze Grotte | 48 | +12 | 95 % / 0 |
| Hügel der Klingenhauer | 129 | +16 | 68 % / 0 | Todesminen | 36 | +13 | 84 % / 0 |
| Kral der Klingenhauer | 47 | +26 | 65 % / 0 | Uldaman | 70 | +18 | 36 % / 18 |
| Maraudon | 349 | +20 | 89 % / 0 | Verlies von Sturmwind | 34 | +15 | 77 % / 0 |
| Naxxramas | 533 | −9 | 54 % / 0 | Versunkener Tempel | 109 | +21 | 97 % / 0 |
| Onyxias Hort | 249 | +47 | 53 % / 0 | Zul'Farrak | 209 | +39 | 17 % / 92 |
| Pechschwingenhort | 469 | +43 | 32 % / 0 | Zul'Gurub | 309 | +32 | 95 % / 0 |

### Weitere Instanzkarten in den Clientdateien

Diese Liste umfasst auch Titel und Varianten aus früheren Spielmodi. Das Profil greift, wenn ein Realm die jeweilige Karte meldet. Die tatsächliche Freischaltung liegt beim Spielserver.

| Ort | Karten-ID | °C | Feuchte / Sand | Ort | Karten-ID | °C | Feuchte / Sand |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: |
| Alptraumhain | 2832 | +10 | 86 % / 0 | Grabhügel von Starfall | 2817 | −7 | 72 % / 0 |
| Anwesen der Mistmantles | 3109 | +12 | 75 % / 0 | Höhlen der Zeit | 269 | +19 | 54 % / 12 |
| Brand von Andorhal | 2807 | +29 | 35 % / 0 | Karazhangruften | 2875 | +5 | 86 % / 0 |
| Das Kristalltal | 2804 | +36 | 26 % / 74 | Naxxramas | 2921 | −9 | 54 % / 0 |
| Das Sengende Becken | 2720 | +44 | 18 % / 0 | Scharlachrote Enklave | 2856 | +12 | 63 % / 0 |
| Demonfall-Canyon | 2784 | +26 | 70 % / 0 | Schattenfeste | 2806 | +10 | 78 % / 0 |
| Die Faulende Narbe | 2789 | +34 | 36 % / 0 | Smaragdgrüner Traum | 169 | +19 | 90 % / 0 |
| Die Skarabäushöhe | 2902 | +37 | 17 % / 90 | Sturmklippen | 2791 | +15 | 79 % / 0 |
| Gebirgspass der Totenwinde | 2853 | +5 | 57 % / 0 |  |  |  |  |

Für **Hyjalgipfel** (Instanz-ID 2981, −8 °C, 62 % Luftfeuchte) und **Tiefengrabhügel** (Instanz-ID 3052, +8 °C, 86 %) enthält die Erfolgstabelle der Forever-Builds 71139 und 71309 die physische Instanz-ID. Sie steht im Feld `Instance_ID` der Bossstatistiken 63580 und 63581. Fehlt die ID beim Betreten, erkennt Skycoat weiterhin die deutschen, englischen, französischen, spanischen, portugiesischen, russischen, koreanischen sowie vereinfachten und traditionellen chinesischen Instanznamen. [Erfolgstabelle für Build 71139](https://wago.tools/db2/Achievement?build=1.60.1.71139) · [Erfolgstabelle für Build 71309](https://wago.tools/db2/Achievement?build=1.60.1.71309)

Für die **Taverne zur halben Maß (+21 °C, 55 %)** ist ein Gebietseintrag erhalten. Hier greift der genaue Name in einer bestätigten Instanz. Alle drei Orte haben ein Sandangebot von 0. [Gebietseinträge des Builds](https://foreverdiff.com/zones/)

## Berge, Übergänge und Gewässer

Diese 18 Ortsnamen besitzen eigenständige Gebietseinträge in der Außenwelt. Die Nummern in dieser Tabelle sind `AreaTable`-IDs. Derselbe Ort kann als Untergebiet mehrerer Landschaften auftreten. So liegt der Schwarzfels an der Sengenden Schlucht und der Brennenden Steppe, der Thandolübergang am Arathihochland und am Sumpfland. Für ältere Inseleinträge wie Gillijims Insel beschreibt die Tabelle die Zuordnung im Client.

| Ort | Gebiets-ID | °C | Feuchte / Sand | Ort | Gebiets-ID | °C | Feuchte / Sand |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: |
| Das große Meer | 214 / 332 | +17 | 91 % / 0 | Haiverseuchte Gewässer | 17066 | +24 | 94 % / 0 |
| Das Verbotene Meer | 308 | +14 | 89 % / 0 | Höhlen der Zeit | 1941 | +19 | 54 % / 12 |
| Das verhüllte Meer | 457 | +15 | 92 % / 0 | Insel des Doktor Lapidis | 409 | +27 | 89 % / 17 |
| Der Lordameresee | 170 | +9 | 90 % / 0 | Kul Tiras | 21 | +14 | 82 % / 0 |
| Der Schwarzfels | 25 | +48 | 16 % / 0 | Ruinen von Gilneas | 16756 | +11 | 84 % / 0 |
| Der Südstrom | 377 | +25 | 83 % / 0 | Thandolübergang | 330 | +12 | 83 % / 0 |
| Dun Algaz | 269 | +8 | 68 % / 0 | Thoradinswall | 293 | +13 | 64 % / 0 |
| Gillijims Insel | 408 | +28 | 88 % / 15 | Tore von Ahn'Qiraj | 3478 | +38 | 16 % / 88 |
| Gilneas | 17065 | +13 | 82 % / 0 | Whelgars Ausgrabungsstätte | 16876 | +17 | 81 % / 0 |

**Gadgetzan** (Gebiets-ID 976) zählt auch innerhalb der Stadtmauern zum Sandgebiet Tanaris. Mit `/skycoat climate Gadgetzan` erhältst du dasselbe Klima wie in Tanaris mit **+38 °C**, **18 %** Luftfeuchte und **96** Punkten Bodensand. In Gebäuden greift weiterhin der Innenraumschutz.

Beim benannten Untergebiet **Dalaran** im Alteracgebirge (Gebiets-ID 279) gelten **+17 °C**, **58 %** Luftfeuchte und **0** Bodensand. Untergebiete ohne eigenes Profil übernehmen Temperatur, Luftfeuchte und Sandangebot der aktuellen Landschaft oder Stadt. Bei einzelnen Kartenetagen sucht das Addon auch in den übergeordneten Karten. Für einen unbekannten Ort ohne verlässliche Zuordnung bleiben alle drei Größen offen.

## Weitere physische Weltkarten

Die Tiefenbahn und die PvP-Hallen besitzen eigene physische Karten. Ihre Kennung kann auch erscheinen, wenn das Spiel den Aufenthalt als Außenwelt meldet. Dalarans Stadtkarte 2980 und seine Dungeonkarte 2959 teilen sich ein Klimaprofil. Für die Insel Zephras bezeichnet 2991 die physische Karte zur UI-Karte 2521. Die Wintervariante der Kriegshymnenschlucht (2996) steht bei den Schlachtfeldern.

| Ort | Karten-ID | °C | Feuchte / Sand | Ort | Karten-ID | °C | Feuchte / Sand |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: |
| Dalaran | 2980 | +17 | 58 % / 0 | Himmelsschneider von Dalaran | 3217 | +9 | 52 % / 0 |
| Der Hyjalkrater | 2995 | +5 | 73 % / 0 | Himmelsschneider von Mulgore | 3218 | +12 | 47 % / 0 |
| Die Tiefenbahn | 369 | +17 | 57 % / 0 | Krater von Azshara | 37 | +19 | 72 % / 0 |
| Halle der Champions | 449 | +20 | 57 % / 0 | Östliche Pestländer (Scharlachrote Schlachtzugsphase) | 2868 | +8 | 59 % / 0 |
| Halle der Legenden | 450 | +31 | 34 % / 0 |  |  |  |  |

## Datenstand und Nachweise

Der Katalog wurde für **1.60.1.71139** geprüft. Für einzelne Kennungen, Gebietseltern und Übersetzungen wurden zusätzlich Tabellen aus den Forever-Builds 70532, 70707 und 70862 herangezogen. Beim nachfolgenden Build 71309 meldet Zephras denselben Kartenstand. [Tabellenpaket mit Map und AreaTable](https://github.com/fitzforge/polestar/releases/tag/data-pack) · [UI-Kartentabelle mit getrennten Welt- und Flugkarten](https://github.com/Osso/wow-ui-sim/blob/c11379795a15b24945ecc64d83211c2321924e8a/data/db2/wowforever-1.60.1.70707/UiMap.csv) · [Stand der übersetzten Ortsnamen](https://github.com/arithmandar/LibBabble-SubZone-3.0/blob/6306fdfc2b800339709f84ce1b9dc1c8de08b6b8/Docs/Changelog.md) · [Kartenabgleich für Build 71309](https://zephras.com/builds/1.60.1.71309/)

- **Gebietskarten.** In Build **1.60.1.71139** gehören 54 der 60 UI-Karten zu den 44 Landschaften, sechs Hauptstädten und vier Schlachtfeldern. Drei Karten sind Welt- oder Kontinentübersichten (947, 1414, 1415), drei weitere Flugkarten (1463, 1464, 2665). Dungeons besitzen in dieser Version eigene physische Karten. [Gebietsverzeichnis des Builds](https://foreverdiff.com/zones/) · [Tabellenstand](https://foreverdiff.com/builds/1.60.1.71139/) · [Gebietskarten, Regionen und Grenzen aus dem Client](https://github.com/Everloot/everloot/blob/61512b74584692f54e05e0ebb4875b2b9070d4d9/web/src/data/game-data/map.json) · [UI-Kartennummern und ihre Gebiets-IDs](https://github.com/Questie/QuestieDB/blob/8f7fcc96b2a7571d2f7a30c64e03818ebb4d17d4/support/Forever/Zones/uiMapIdToAreaId.lua)
- **Physische Karten.** 59 Instanz-IDs führen zu einem Klimaprofil. Der Build enthält 39 benannte Dungeon-, 13 Schlachtzugs- und fünf Schlachtfeldkarten außerhalb der Testeinträge. Zwei weitere Schlachtzüge sind über ihre Bossstatistiken belegt. Weitere elf physische Karten führen ein Weltkartenprofil. Kontinente mit mehreren Klimazonen, Entwicklungskopien und interne Testorte erhalten keinen pauschalen Wert. [Instanzbestand](https://foreverdiff.com/dungeons/) · [Karten- und Gebietskennungen für Forever](https://github.com/Questie/QuestieDB/blob/ac6eab9369a1d611942a3b858d98b1700d75e7b4/support/Forever/Zones/instanceIdToAreaId.lua) · [Physische Karten des Builds](https://wago.tools/db2/Map?build=1.60.1.71139)
- **Ortsnamen und Untergebiete.** Der Client liefert für die aktuellen UI-Karten und Gebietseinträge Namen in der eingestellten Sprache. Der Katalog ergänzt deutsche und englische Schreibweisen. Bei eigenständigen Übergängen prüft er zusätzlich den Namen im Gebietskontext. Temperatur, relative Luftfeuchte und Sandangebot wurden für dieses Addon festgelegt. [Untergebiete aus Build 71139](https://github.com/Everloot/everloot/blob/61512b74584692f54e05e0ebb4875b2b9070d4d9/web/src/data/game-data/client-places.json) · [Erkundbare Gelände des Builds](https://github.com/brikr/ExploreAzerothForever/tree/d75bd84abb438b285955cbdf1ca1e4418f14c4e5/output/1.60.1.71139) · [Deutsche Ortsnamen](https://github.com/arithmandar/LibBabble-SubZone-3.0/blob/6306fdfc2b800339709f84ce1b9dc1c8de08b6b8/Locale/deDE.lua) · [Blizzards deutsche Dungeonnamen](https://news.blizzard.com/de-de/article/24301455/erkundet-die-neuen-dungeons-von-world-of-warcraft-forever)
