# Skycoat

Installierbarer Prototyp **0.16.0** für WoW Forever, Interface 16001. Auf der Minimap, am Questtracker, an Spieler- und Zielrahmen und auf der Hauptaktionsleiste folgt das Wetter der Form des Metalls. In Tanaris baut der Wind Sandkämme auf. Feuchte Dschungelluft beschlägt die Fassung, in Eisenschmiede erwärmt sie sich bis zur Glut. Der optionale Wischmodus macht Schnee, Sand und Wasser unter dem Mauszeiger beweglich.

## Installieren und ausprobieren

Den Ordner `Skycoat` aus dem ZIP in das Verzeichnis `Interface/AddOns` der Forever-Installation entpacken. Die Datei muss direkt unter `Interface/AddOns/Skycoat/Skycoat.toc` liegen. In der Addon-Liste **Skycoat** aktivieren.

Beim ersten Login öffnet Skycoat seine Seite unter **Einstellungen → AddOns → Skycoat**. Dort wählst du die **Effektstärke**. **Balanced** ist voreingestellt. Die Wahl wird kontoweit gespeichert und gilt sofort im Live-Modus und in allen Demos.

Ein Linksklick auf das Skycoat-Symbol am Minimaprand öffnet dieselbe Seite. Ziehe es am Kartenrand entlang, um seine Position zu speichern. Übernimmt ein UI-Addon das Symbol in seine Minimap-Leiste, bestimmt dessen Layout die Position. Über `/skycoat optionen` erreichst du sie auch bei ausgeblendetem Symbol. Das Optionenmenü verwendet die nativen Kategorien, Kontrollkästchen und Auswahlmenüs von WoW Forever. [Settings-API im Forever-Export 1.60.1.71309](https://github.com/reckhou/WoWBlzCode/tree/ded54d8e699a1e63bd85c6e53bedbb4bcaaf4493/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_Settings_Shared)

| Kategorie | Einstellungen |
|---|---|
| **Skycoat** | Rahmenwetter, Effektstärke, weniger Bewegung, Blitzreflex, Wischen und Sichtbarkeit des Minimap-Symbols. |
| **Rahmen** | Wetter für Minimap, Questtracker, Spieler, Ziel, Aktionsleiste und die beiden Next!-Flächen. |
| **Vorführungen** | Live-Modus, Demos, Zufallsmuster und Einzeltest. Im Einzeltest lassen sich Tageszeit, Wetter und Wetterstärke getrennt wählen. |

| Profil | Wirkung bei gleichem Wetter |
|---|---|
| **Gering** | Dezentes Licht, vereinzelte Tropfen, flache Pfützen und dünnere Ablagerungen. |
| **Balanced** | Die gewohnte Darstellung mit gut sichtbarem Licht, einzelnen Abläufen und mäßigen Schnee- und Sandauflagen. |
| **Immersiv** | An freien Rahmenkanten tropft Regen an zusätzlichen Stellen ab. Pfützen nehmen mehr Platz ein, Schnee liegt dicker und Sand bildet höhere Wehen. Der verfügbare Abstand zu Text, Pins und Tasten begrenzt die Ausdehnung. |

Zum Vergleichen `/skycoat test tag regen stark` und `/skycoat temperatur mild` eingeben, bis sich die Pfützen füllen. Anschließend zwischen `/skycoat effekt gering`, `/skycoat effekt balanced` und `/skycoat effekt immersiv` wechseln. Die Wetterstärke und das angesammelte Material bleiben während des Profilwechsels erhalten. `/skycoat live` beendet den Test.

Beim ersten Start ist das Wetter für alle unterstützten Rahmen eingeschaltet. Wischmodus und lokaler Blitzreflex sind standardmäßig aus. Der letzte Live-Materialzustand gehört zum Charakter. Nach Login oder Reload wird er mit frisch gelesenen Clientdaten fortgeführt.

| Befehl | Was zu sehen ist |
|---|---|
| `/skycoat material` | 128 Sekunden bei Mittagslicht. In Tanaris folgen zwei Stürme und ein Schauer aufeinander. Anschließend führt die Demo durch Regen im Wald von Elwynn, Kälte in Dun Morogh und die Hitze von Eisenschmiede. |
| `/skycoat klimawechsel` | 104 Sekunden im Kreis. Beschlag und einzelne Tropfen im Dschungel, Trocknen und Sandansatz in Tanaris, dann ein leichter und ein starker Sandsturm. |
| `/skycoat sandsturm` | 64 Sekunden bei Mittagslicht in Tanaris. Auf sechs ruhige Sekunden folgen leichter, mittlerer und starker Sandsturm. Ab Sekunde 52 flaut der Wind ab und die Wehen bleiben liegen. |
| `/skycoat schmiede` | 84 Sekunden im Kreis bei gleichem Mittagslicht. Schnee und gefrierender Regen in Dun Morogh, Eintritt in Eisenschmiede bei Sekunde 28, Abkühlung in Winterquell ab Sekunde 72. Mit `/skycoat status` die Temperatur der Fassung ablesen. |
| `/skycoat kanten` | 84 Sekunden. Trockener Reif, Schneefall mit Verwehungen, Schmelzwasser, Regen, Zufrieren derselben Pfützen und erneutes Auftauen. |
| `/skycoat demo` | 28 Sekunden im Kreis. Klarer Morgen, heller Tag, Regen in kupferner Dämmerung, Schneefall bei Nacht. |
| `/skycoat lang` | 96 Sekunden im Kreis. Regen in der Dämmerung, nasse Mondnacht, Schnee, Morgensonne und Schmelze, Nebel, Sand und schließlich Regen auf staubigen Kanten. |
| `/skycoat loop` | Exakt fünf Sekunden. Der Regen lässt auf dem Weg in die Mondnacht nach, die Fassung bleibt nass. Rückkehr zur regnerischen Dämmerung. |
| `/skycoat schmelze` | 48 Sekunden im Kreis. Zunächst zwölf Sekunden Schneefall. Anschließend kommen Morgensonne, glänzende Kruste, Schmelzwasser und trockene Kanten. |
| `/skycoat test 19:30 regen stark` | Einzeltest mit starker Wetterzufuhr. `/skycoat effekt leicht` macht denselben Zustand dezenter. |
| `/skycoat live` | Beendet die Vorführung und liest Spielerzone, Zeit und Wetter sofort neu ein. |
| `/skycoat klima` | Zeigt Spielerzone, modellierte Lufttemperatur und relative Luftfeuchte. In sandigen Gebieten erscheint ein Bodenhinweis. Im Live-Modus wird auch die Temperatur der Fassung angezeigt. |
| `/skycoat klima Eisenschmiede` | Probiert das Klima dieses Ortes an den vorhandenen Ablagerungen aus. Der Befehl versteht auch englische Zonennamen, etwa `Ironforge` oder `Winterspring`. |
| `/skycoat status` | Modus, aktives Zonenklima, Flächen, Zeitsignale, Live-Wettertyp, Rohstärke, Referenzwerte und Zahl empfangener Wetterereignisse. |

### Einzeltests und Schalter

| Befehl | Werte und Verhalten |
|---|---|
| `/skycoat wischen an` | Aktiviert das Wischen mit freiem Mauszeiger für Live-Modus und Demos. `wischen aus` beendet die Interaktion. `wischen` zeigt die aktuelle Einstellung. |
| `/skycoat zeit nacht` | `morgen`, `tag`, `dämmerung`, `nacht` oder eine Uhrzeit wie `06:45`. Wechselt in den Einzeltest. |
| `/skycoat wetter schnee` | `klar`, `regen`, `schnee`, `sandsturm`, `sonstiges`, `unbekannt`, `gewitter` (auch `sturm`), `nebel`, `frost`, `tau`, `wind`. |
| `/skycoat temperatur kalt` | Simulierte Luft unabhängig von Tageszeit, Wetter und Effektstärke. Mit `mild` beginnt das Auftauen. `auto` koppelt die Materialkälte wieder an simulierten Frost oder Schneefall. Aus dem Live-Modus kopiert der Befehl die gerade sichtbaren Wetterspuren in den Einzeltest. |
| `/skycoat feuchte 95` | Setzt im Einzeltest die relative Luftfeuchte auf 95 %. Ganze Zahlen von 0 bis 100 sind möglich. `feuchte auto` gibt den Wert des gewählten Zonenprofils wieder frei. |
| `/skycoat stärke mittel` | Wetterstärke `leicht`, `mittel` oder `stark`. Bestimmt Aufbaurate, Anzahl und Bewegung. Klar und Unbekannt haben keine Stufe. |
| `/skycoat optionen` | Öffnet die native Skycoat-Optionsseite. Mit `/skycoat symbol aus` oder `an` lässt sich ihr Minimap-Symbol umschalten. |
| `/skycoat effekt` | Öffnet dieselbe Optionsseite mit der Profilauswahl. Direktwahl mit `gering`, `balanced` oder `immersiv`. Die bisherigen Namen `leicht`, `mittel` und `stark` funktionieren weiterhin. |
| `/skycoat seed 1729` | Setzt den festen Aufnahme-Seed. `seed zufall` wählt bei jedem Demostart einen neuen. `seed fest` aktiviert wieder die gespeicherte Zahl. Ein Seedwechsel startet die laufende Simulation neu. |
| `/skycoat modul ziel aus` | Einzeln schaltbar sind `minimap`, `tracker`, `spieler`, `ziel` und `aktionsleiste`. Für die letzten drei gehen auch `player`, `target` und `actionbar`. Mit `an` wieder einblenden. |
| `/skycoat bewegung weniger` | Beruhigt Tropfen, Flocken und Dampf. Im Sandsturm sitzen die Körner ruhig am Auftreffpunkt. Die Wehen wachsen weiter, die schnellen Sprünge und Drehbewegungen entfallen. `bewegung normal` stellt die Animation wieder her. |
| `/skycoat blitz an` | Erlaubt einen kurzen lokalen Gewitterreflex in der Simulation. `blitz aus` ist die Voreinstellung. „Weniger Bewegung“ unterdrückt ihn immer. |
| `/skycoat aus` und `/skycoat an` | Blendet sämtliche Skycoat-Effekte sofort aus oder gibt die einzeln aktivierten Module wieder frei. |
| `/skycoat hilfe` | Kurzübersicht im Chat. Umlaute in den Befehlen lassen sich als `ae` schreiben. |

Für den Übergang von Staub zu Regen zuerst `/skycoat test tag sandsturm stark` ausführen und rund 20 Sekunden verstreichen lassen. Dann `/skycoat wetter regen` und `/skycoat zeit dämmerung` wählen. Der Staub wird abgewaschen, der Glanz nimmt zu. Mit `/skycoat wetter klar` und `/skycoat zeit nacht` lässt sich dieselbe nasse Fassung im Mondlicht betrachten. Die Befehle ändern einzelne Zielwerte im laufenden Einzeltest.

Für den Layoutvergleich `/skycoat seed 1729`, `/skycoat effekt stark` und `/skycoat test nacht schnee stark` eingeben. Nach etwa 20 Sekunden Spieler und Ziel im Bearbeitungsmodus versetzen oder skalieren. Die Hauptleiste von zwölf Tasten in einer Reihe auf zwei Reihen umstellen, dann mit sechs Tasten senkrecht anordnen. Die Änderungen jeweils übernehmen und den Bearbeitungsmodus schließen. Die Wetterlage läuft weiter. Ziel abwählen und erneut anvisieren, um das Ausblenden und die Rückkehr seiner Effekte zu prüfen.

### Mit der Maus wischen

`/skycoat wischen an` eingeben. Den Mauszeiger ohne gedrückte Taste quer über eine sichtbare Ablagerung bewegen. Schnee löst sich in kleinen Flocken. Wasser spritzt in Tropfen weg. Im Sand verdrängt der Strich lose Körner bis zu seinem Endpunkt, wo ein Wall entsteht. Ein dunkler, feuchter Fleck hält besser zusammen. Mit `/skycoat bewegung weniger` bleiben Furche und Wall auch ohne umherfliegende Körner sichtbar.

| Material | Versuch im Einzeltest |
|---|---|
| Schnee | `/skycoat test nacht schnee stark` eingeben und bei Bedarf `/skycoat klima Dun Morogh` wählen. Sobald auf der Aktionsleiste ein Schneehaufen liegt, nur über eine der beiden Ecken streichen. Bei weiterem Schneefall wächst die Stelle wieder zu. |
| Wasser | `/skycoat test tag regen stark` und `/skycoat temperatur mild` wählen. Über eine Pfütze an der unteren Rahmenkante streichen. Bei teilweise gefrorenem Wasser bleibt die Eisschicht sichtbar. |
| Sand | `/skycoat test tag sandsturm stark` und `/skycoat klima Tanaris` wählen. Sobald eine Wehe sichtbar ist, die Böen mit `/skycoat wetter klar` abklingen lassen. Erst über eine kurze Strecke nach rechts streichen, dann zurück nach links. Anschließend den Sandsturm wieder einsetzen lassen und die Windseite der Furche beobachten. |

Die Fassung reagiert auf die Bewegung. Der ruhende Zeiger lässt Material anwachsen. Beim Ziehen eines Gegenstands, mit gedrückter Maustaste und im Kampf ruht die Erkennung. Die Abfrage liest Cursorposition und Skalierung. Klicks, Mausrad und Tastatur verarbeitet die gewohnte UI. `/skycoat live` wechselt zu den Spieldaten. [Cursor-API im Forever-Export](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/InputDocumentation.lua)

Das 24-Sekunden-GIF **Wischmodus** zeigt denselben Mausweg mit aktiviertem und deaktiviertem Modus nebeneinander. Um Sekunde 3 löst sich der lockere Schnee über der ersten Aktionstaste. Um Sekunde 11 spritzt Wasser unter der Leiste hervor. Um Sekunde 19 weht Sand von der oberen Kante. Die Aktionsleiste ist unter der Nahaufnahme in Spielgröße zu sehen.

### Beschlag, Kondenswasser und Sand testen

1. Mit `/skycoat test 12:00 klar` beginnen und `/skycoat klima Stranglethorn` eingeben. Bei 95 % modellierter Luftfeuchte bilden sich auf der Metallfassung feine Wasserperlen. An den Abläufen sammeln sie sich, bis sich ein Tropfen löst. Im Krater von Un’Goro gelten 96 %. Mit `/skycoat klima Ungoro` lässt sich der Übergang bei gleichem Wetter verfolgen.
2. Mit `/skycoat klima Tanaris` in 18 % Luftfeuchte wechseln. Der vorhandene Film trocknet. An den geschützten Stellen lagert sich allmählich Sand ab. Wer nur den Einfluss der Feuchte vergleichen möchte, kann sie mit `/skycoat feuchte 95` erhöhen und mit `/skycoat feuchte auto` wieder auf den Zonenwert setzen.
3. `/skycoat wetter sandsturm` wählen. Mit `/skycoat stärke leicht`, `mittel` und `stark` lassen sich die Einschläge an der angeströmten Seite vergleichen. Auf der windabgewandten Seite wächst die Wehe. Nach `/skycoat wetter klar` enden die Stöße, der abgelagerte Sand bleibt liegen. Mit `/skycoat wetter regen` lässt sich das Abspülen beobachten.

Die Demo `/skycoat klimawechsel` hält das Mittagslicht konstant. Nach 28 Sekunden wechselt sie vom Schlingendorntal nach Un’Goro, bei Sekunde 48 nach Tanaris. Der leichte Sandsturm setzt bei Sekunde 68 ein, der starke bei Sekunde 76. Ab Sekunde 88 klärt sich die Luft. `/skycoat live` beendet die Simulation.

Das 104-Sekunden-GIF **Dschungel und Wüste** zeigt beide Enden derselben Aktionsleiste. Um Sekunde 20 löst sich unter der ersten Taste ein Kondenswassertropfen. Ab Sekunde 76 lassen sich auf den beiden Seiten die Kornstöße und der Aufbau der geschützten Sandwehe gleichzeitig beobachten. Spielerrahmen und Aktionsleiste sind zum Vergleich auch in Spielgröße zu sehen.

### Sandböen und Verwehungen

Im Live-Modus setzt der Wind ein, sobald Forever am Standort der Spielfigur `Enum.WeatherType.Sandstorm` meldet. Das gilt auch beim Betreten eines neuen Gebiets und bei unbekannter Karten-ID. Ein klarer Tag in Tanaris kann eine dünne Ablagerung aus dem sandigen Bodenprofil hinterlassen. „Sonstiges“, eine fehlende Wettermeldung und das Bodenprofil lösen jeweils keinen Sandsturm aus. Die dokumentierte Abfrage liefert Wettertyp und Intensität. Windrichtung, Böen und Wirbel berechnet das Addon für die Darstellung. [Forever-Wetterabfrage](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/WeatherScriptDocumentation.lua) · [Wettertypen im Clientexport](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/WeatherConstantsDocumentation.lua)

Die kleinen „Windrosen“ sind offene Staubkringel. Sie ziehen mit einer Böe entlang des Kartenrings oder einer freien Leiste. Ein Eckwirbel bleibt dagegen kurz an einer windabgewandten Schulter und löst sich dort wieder auf. Die Kornsprünge dicht am Metall greifen die **Saltation** auf. Feiner Staub bildet eine dünne Fahne. Wo die Fassung den Wind abschirmt, wächst eine Wehe mit flachem Fuß und steilerer Flanke. Nach dem Sturm klärt sich die Luft zuerst. Regen und der optionale Mauswischer tragen die verbliebene Wehe ab. [National Park Service zu Sandtransport](https://www.nps.gov/articles/aeolian.htm) · [USGS-Feldbeispiele zu Ablagerungen im Windschatten, Abb. 8](https://pubs.usgs.gov/pp/1825/pp1825.pdf#page=29) · [WMO zu sichtbaren Staubwirbeln](https://cloudatlas.wmo.int/en/dust-whirl-or-sand-whirl.html)

Für den direkten Vergleich `/skycoat sandsturm` eingeben. Bei Sekunde 6 setzt der leichte Sturm ein, bei 18 die mittlere und bei 30 die starke Stufe. Die Windseite zeigt die auftreffenden Körner. Auf der gegenüberliegenden Seite wächst der Kamm. Mit `/skycoat effekt leicht` und `/skycoat effekt stark` lässt sich dieselbe Ablagerung während der Vorführung unterschiedlich deutlich betrachten. Für einen beliebig langen Einzeltest `/skycoat test tag sandsturm stark` verwenden. `/skycoat wetter regen` zeigt anschließend, wie dieselbe Ecke freigespült wird.

Das separate 64-Sekunden-GIF **Sandsturm** verwendet `/skycoat seed 1701`, `/skycoat effekt stark` und `/skycoat sandsturm`. Es zeigt beide Leistenenden in fester Vergrößerung. So lässt sich auch nach dem Abflauen erkennen, wie viel Sand auf derselben Ecke zurückbleibt.

### Die 128-sekündige Materialstudie

`/skycoat seed 1701` und `/skycoat material` starten die Vorführung. Das Mittagslicht bleibt für den Vergleich auf derselben Fassung stehen. Die fünf Kapitel laufen ohne Zurücksetzen der Ablagerungen ineinander. Das 128-Sekunden-GIF wurde mit Version 0.11.0 und der damaligen Stufe Stark aufgenommen. Die aktuelle Gegenüberstellung der drei Profile zeigt denselben Wetterzustand jeweils bei Gering, Balanced und Immersiv.

| Zeit | Beobachtung |
|---|---|
| 0–24 s · Tanaris | Die windabgewandte Flanke wird steiler und gibt nach. Am Kamm fehlt anschließend ein Stück. Dieselben Körner bilden weiter unten einen flacheren Fuß. Am Minimapring führt der Weg um den Bogen. |
| 24–40 s · Tanaris | Einzelne dunkle Stellen entstehen im Sand. Neben ihnen können trockene Körner weiter abrutschen. Ab Sekunde 27 legt der Regen eine kurze Pause ein. An den feuchten Stellen bilden sich Trocknungsränder. Der kräftige Schauer ab Sekunde 30 trägt ockerfarbenes Sediment bis zur nächsten Mulde. |
| 40–68 s · Tanaris | Der Wind dreht. Mit `/skycoat wischen an` über die neue Wehe streichen. Am Ende des Strichs liegt ein kleiner Wall. Bei weiterem Sandtransport füllt sich zuerst die dem Wind zugewandte Seite der Furche. Im GIF fährt der Zeiger ab Sekunde 54 über die rechte Schulter der Aktionsleiste. Die Vergleichsansicht zeigt dieselbe Stelle mit ausgeschaltetem Wischen. |
| 68–91 s · Wald von Elwynn | An der Unterkante sammelt sich Regen. Trifft eine weitere Wasserperle in die Pfütze, läuft von ihrer Auftreffstelle eine Welle bis zum unregelmäßigen Rand. Bei voller Mulde kann sich unten ein Tropfen lösen. |
| 91–128 s · Dun Morogh und Eisenschmiede | In Dun Morogh kühlt das Metall ab. Hängendes Wasser friert am Auslass fest. In Eisenschmiede ab Sekunde 114 taut die Spitze. Beobachte erst die Wasserperle am Zapfen und dann den Dampf am wärmer werdenden Rahmen. |

Für den Einzeltest `/skycoat test tag regen stark` eingeben und mit `/skycoat klima Wald von Elwynn` die Ecken volllaufen lassen. Bei gleichem Regen mit `/skycoat klima Dun Morogh` abkühlen. Sobald ein Zapfen sichtbar ist, `/skycoat wetter klar` und `/skycoat klima Ironforge` wählen. `/skycoat live` beendet auch diesen Test und liest Zeit, Standort und Wetter neu ein.

### Regen, Eis und Tauwasser an derselben Ecke testen

1. `/skycoat test dämmerung regen stark` und `/skycoat temperatur mild` eingeben. Etwa 15 bis 20 Sekunden lang die Unterkante der Hauptaktionsleiste beobachten. Zufließende Tropfen füllen eine flache Pfütze.
2. `/skycoat wetter klar` und `/skycoat temperatur kalt` wählen. Der Zufluss lässt nach, Wasser bleibt zurück. In den nächsten 10 bis 20 Sekunden wächst Eis vom Metall in die Pfütze. Lässt man den Regen eingeschaltet, kann auch nachfließendes Wasser auf der kalten Kante anfrieren.
3. `/skycoat temperatur mild` und `/skycoat zeit tag` wählen. Die Eisgrenze zieht sich zurück, ein Teil des Schmelzwassers läuft über dieselbe Lippe ab. `/skycoat live` holt die aktuellen Spieldaten zurück.

Für trockenen Reif `/skycoat kanten` neu starten und die ersten zehn Sekunden beobachten. Ab Sekunde 10 setzt Schnee ein. Ab Sekunde 30 schmilzt die Auflage, ab Sekunde 42 füllt Regen die Ecken. Die Kältephase beginnt bei Sekunde 56, das Tauwetter bei Sekunde 72. Mit einem festen Seed lässt sich der erste Durchlauf bei jedem Neustart wiederholen. In weiteren Umläufen wirken verbliebene Ablagerungen fort.

### Vom Schneeberg in die Schmiede

Im Live-Modus in Dun Morogh `/skycoat klima` eingeben und durch das Tor nach Eisenschmiede gehen. Die modellierte Lufttemperatur wechselt von −12 °C auf +42 °C, sobald der Client die Stadt meldet. Das Metall erwärmt sich langsamer. Schnee und Eis tauen an derselben Stelle. Ab 23 °C Metalltemperatur steigt dort Dampf auf, wo Schnee, Reif, Eis oder ein Wasserfilm Masse verlieren. Bei trockener Ankunft bleibt die Luft über der Fassung klar.

Ab 32 °C beginnt die Fassung von dunklem Kupfer ins Orange zu glühen. Auf Spielerrahmen, Zielrahmen und Aktionsleiste folgt das Licht der sichtbaren Metallkante. Die Transparenz der Originalgrafik und Aussparungen für benachbarte Inhalte begrenzen den Schimmer. Ein weicher Schein reicht über die Fassung hinaus. Die Glut hält sich auch am trockenen Rahmen und klingt beim Verlassen der Hitze mit der Metalltemperatur ab. Diese Schwellen sind für die Darstellung gewählt. Sie gelten für alle Zonenprofile. In Winterquell beträgt die Lufttemperatur dauerhaft −18 °C. Niederschlag und Tageszeit kommen weiterhin aus ihren eigenen Clientabfragen.

Die gleiche Abfolge lässt sich an jedem Standort ausprobieren. Mit `/skycoat test nacht regen stark` beginnen, dann `/skycoat klima Dun Morogh` eingeben. Wenn die Tropfen gefroren sind, mit `/skycoat wetter klar` den Regen beenden und `/skycoat klima Eisenschmiede` wählen. Mit `/skycoat klima Winterquell` friert zurückgebliebenes Wasser wieder an. Auf bereits getrocknetem Metall wächst Reif. `/skycoat live` kehrt zum Klima des tatsächlichen Standorts zurück. [Orte und Modelltemperaturen](Zonenklima.md)

Das separat mitgelieferte GIF **Zonenklima** zeigt 68 Sekunden bei klarem Himmel und festem Mittagslicht. Schnee und gefrorener Regen stammen aus einem Vorlauf in Dun Morogh. Bei Sekunde 8 wechselt die simulierte Spielerzone nach Eisenschmiede, bei Sekunde 48 nach Winterquell. Feste Ausschnitte zeigen dieselbe Aktionsleistenecke und denselben Minimapbogen während des gesamten Übergangs. Lufttemperatur, Metalltemperatur und der Zustand der Ablagerungen stammen aus dem laufenden Addon.

## Was Forever liefert

Geprüfter Clientexport **1.60.1.71139**. `C_Weather.GetCurrentWeather()` liefert `type` und `intensity`. `WEATHER_CHANGED` besitzt keine Nutzlast. Das Addon fragt beim Login, beim Betreten der Welt, bei Wetter- und Zonenwechseln erneut ab. Ein langsames Nachlesen aktualisiert auch die Uhr. Dokumentiert sind Klar, Regen, Schnee, Sandsturm und Sonstiges. Sonstiges erhält keine spezifische Wettergrafik. Bei fehlender API, unlesbaren Daten oder einer neuen Typ-ID meldet der Status „Unbekannt“. Vorhandene Spuren können in beiden Fällen weiter abklingen. [Wetterabfrage und Ereignis](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/WeatherScriptDocumentation.lua) · [Wettertypen](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/WeatherConstantsDocumentation.lua)

**Live-Stärke messen.** Der Export nennt eine Zahl ohne Wertebereich oder Stufengrenzen. Bis drei echte Referenzen für denselben Wettertyp vorliegen, verwendet Skycoat Leicht. Im Live-Modus bei sichtbar leichtem, mittlerem und starkem Wetter jeweils `/skycoat messen leicht`, `/skycoat messen mittel` und `/skycoat messen stark` eingeben. Jeder Befehl übernimmt den gerade gelesenen Rohwert. Erst aus drei aufsteigend oder absteigend geordneten Messungen entstehen die beiden Grenzen als Mittelpunkte benachbarter Referenzen. `/skycoat messen` zeigt den Stand. Ein fehlender Intensitätswert bei bekanntem Wetter ergibt immer Leicht.

**Licht.** `GetGameTime()` liefert Stunde und Minute. `C_DateAndTime.IsDayTime()` beeinflusst die Mischung und ermöglicht bei fehlender Uhr ein einfaches Tag- oder Nachtlicht. `DIEL_CYCLE_CHANGED` stößt eine neue Abfrage an. 06:30 und 19:30 sind künstlerische Farbanker. Die tatsächlichen Dämmerungsfarben und Zeiten der jeweiligen Zone brauchen einen Sichtabgleich im Client. [Realm-Uhr](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/SystemTimeDocumentation.lua) · [Tag/Nacht-Signal](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/DateAndTimeDocumentation.lua)

**Zonentemperatur.** Die Karte der Spielerfigur, Ortsnamen und Instanzkennung liefern den Standort. Jeder katalogisierte Ort hat einen festen Klimawert. Untergebiete können den Wert ihrer übergeordneten Zone erben. Der Wechsel setzt eine neue Zieltemperatur für das Material. Diese gilt bei Tag und Nacht. Fehlt vorübergehend der Standort, klingt die vorhandene Wärme oder Kälte aus, bis eine neue Zuordnung gelingt. Für einen unbekannten Ort zeigt der Status „Klimaprofil offen“. Bestätigter Schneefall kann die Fassung auch dann abkühlen. [Karten-API](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua) · [Instanzkennung](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/InstanceDocumentation.lua) · [Klimakatalog und Datenquellen](Zonenklima.md)

Relative Luftfeuchte und die Menge losen Sands am Boden sind Eigenschaften des Zonenprofils. Das Addon schätzt aus Lufttemperatur und Feuchte den Taupunkt. Kühlere Metallkanten beschlagen zuerst. In feuchter Luft bleibt der Wasserfilm länger erhalten. Auch bei einer unbekannten Wettermeldung kann ein bekanntes Gebiet die Fassung beschlagen lassen. Für harte Sandtreffer verwendet der Live-Modus den Wettertyp Sandsturm. [Klimaprofile](Zonenklima.md) · [Felder der Wetterabfrage](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/WeatherScriptDocumentation.lua)

## Wo die Effekte sitzen

Flocken landen von außen, Frost wächst aus der Kante, Dunst zieht seitlich daran entlang. Für die äußeren Effekte verwendet Lua kleine transparente Texturen hinter dem jeweiligen Rahmen. Bis zu 22 lokale UI-Einheiten entlang der Flächennormale stehen ihnen zur Verfügung. Beim Skalieren wachsen Abstand, Schneehöhe und Fallstrecke mit. Belegt ein Nachbarelement den Platz, entfällt dort die betreffende Textur. Nässe, Schnee, Frost, Staub, Dunst und Wind folgen eigenen Zielwerten. Ein fester Seed hält die Form eines sichtbaren Hügels auch nach einem Wetter- oder Zielwechsel wiedererkennbar.

Jede Fassung besitzt getrennte Abläufe an beiden Seiten. Die Windrichtung bestimmt, wie viel Schnee an der jeweiligen Schulter liegen bleibt. An Rundungen rieselt bereits lockeres Material ab, bevor die größere Wehe bricht. Auf waagerechten Absätzen bewegt sich das Wasser langsam. An steileren Flanken nimmt es Fahrt auf. Unter einer belegten Stelle läuft der Bewegungsverlauf weiter, bis die Spur wieder freiliegt. Die unteren Ecken halten Wasser zurück, bis es überläuft. Ort und Umriss einer Pfütze bleiben während des Gefrierens erhalten. Nach einem Reload werden auch laufende Rinnsale und vereiste Pfützen wiederhergestellt.

| Blizzard-Modul | Fläche und Aussparungen |
|---|---|
| **Minimap** | Schnee und Wasser gleiten auf den beiden Seiten des runden Metallrings. Die Kompassspitzen unterbrechen die sichtbare Spur. Überlappende Buttons und der rotierende Kompass erhalten eigene Aussparungen. |
| **Questtracker** | Ober- und Unterkante der nativen Quest-Kopfzeile. Alternativ dient die Hauptüberschrift als Anker. Überschrift, Schalter und benachbarte Questzeilen werden berücksichtigt. |
| **Spieler und Ziel** | Ein Ablauf folgt der Rundung des Portraits, der andere der Kante der Balkenfassung. Namen, Ressourcen, Stufenplaketten, Zielsymbole und Zauberleisten erhalten Aussparungen. Beim Abwählen des Ziels verschwindet dessen Ebene sofort. |
| **Hauptaktionsleiste** | Die obere Lippe führt zur abgeschrägten Ecke und weiter zur unteren Fassung. Bei sichtbaren Greifenskulpturen sucht der Ablauf den ersten freien Absatz auf derselben Leiste. Die Kontur passt sich auch an mehrere Reihen und senkrechte Leisten an. |

Die Effektebenen nehmen Maus und Mausrad durch. Eigentümer aller Änderungen ist Skycoat. Die nativen Frames liefern nur Geometrie und Sichtbarkeit. Im Kampf ruhen die Effekte. Die Aktionsleiste pausiert auch im aktiven Bearbeitungsmodus und bei Fahrzeug- oder Ersatzleisten. Unbekannte Vorlagen und unlesbare Schutzbereiche werden übersprungen. Blendet man alle sichtbaren Module aus, pausiert die Demo und setzt anschließend am selben Zustand fort.

Vorlagen aus dem untersuchten Build. [Minimap](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_Minimap/Camelot/Minimap.lua) · [Questtracker](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_ObjectiveTracker/Blizzard_ObjectiveTrackerModule.xml) · [Spielerrahmen](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_UnitFrame/Mainline/PlayerFrame.xml) · [Zielrahmen](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_UnitFrame/Mainline/TargetFrame.xml) · [Hauptaktionsleiste](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_ActionBar/Mainline/MainActionBar.xml)

## FlareUI und DaylightUI

Skycoat wählt für Minimap, Questtracker, Spielerrahmen, Zielrahmen und Hauptaktionsleiste einzeln den sichtbaren Rahmen. So kann etwa der Questtracker von DaylightUI stammen, während die Aktionsleiste ihr Blizzard-Layout verwendet. Das funktioniert in der Demo und im Live-Modus. Änderungen am Layout werden auch nach dem Login erkannt.

| Adapter | Unterstützte Flächen |
|---|---|
| **FlareUI 7.2.7** | Die runde und die eingefasste quadratische Minimap, der eingerahmte Questtracker, Porträtringe und rechteckige Spieler- und Zielrahmen sowie die sichtbare Fassung der Hauptaktionsleiste. [FlareUI-Quellstand](https://github.com/malkkav/FlareUI/tree/0dad274a941449801c8bebf98e97ddc9b0886724) |
| **DaylightUI 2.6.3** | Die äußere Fassung des Infopanels bei eckiger oder runder Karte, der freistehende Kartenring, der Questtracker mit Rahmen oder sichtbarer Kopfzeilenlinie, Spieler- und Zielrahmen sowie die Hauptleiste mit gemeinsamer Fassung oder sichtbaren rechteckigen Tastenrändern. [DaylightUI-Quellstand](https://github.com/dayightt/DaylightUI/tree/fb12c7f2307644f7e246e84dcc68e7119cfe3fee) |

Bei schrägen DaylightUI-Rahmen werden die messbaren geraden Abschnitte verwendet. Auf einzelnen Kanten sammeln sich Tropfen und Schnee. Umlaufende Schmelzwasserspuren benötigen eine zusammenhängende Fassung. Bei ausgeblendeter Zierkante und bei freistehenden polygonalen DaylightUI-Tasten ruht der betreffende Effekt.

Mit `/skycoat status` lässt sich die Zuordnung außerhalb des Kampfes prüfen. Bei einem erkannten Ersatzrahmen steht der Name des Adapters hinter „aktiv“. Zum Sichttest ein Ziel anwählen und `/skycoat test nacht schnee stark` eingeben. Nach einem Wechsel des Layouts sollte die Schneekante am neuen Rahmen sitzen. Mit `/skycoat live` endet der Test.

Weitere UI-Suiten lassen sich wie [FlareUI.lua](FlareUI.lua) und [DaylightUI.lua](DaylightUI.lua) über [UIAdapters.lua](UIAdapters.lua) anbinden. Jeder Adapter identifiziert die sichtbare Fassung und meldet deren nutzbare Kanten und Aussparungen. Beanspruchen zwei Suiten gleichzeitig dasselbe Modul, pausiert dessen Wetter.

## Next!

Skycoat erkennt Next! über den Ordner `QuestTargets`. Das Questfenster und die Zielleiste können gleichzeitig Wetter tragen, auch wenn ein weiterer Questtracker aktiv ist. Beim Verschieben und Skalieren folgt das Wetter der sichtbaren Fassung. Im Transparenzmodus des Questfensters verschwindet das Wetter zusammen mit dessen Rand. [Adapter](Next.lua) · [Untersuchter Quellstand von Next! 1.9.1](https://github.com/simonjacknine/next/tree/c5919be120d53e497b26f35fdf2e3d948d7e47de/QuestTargets)

| Befehl | Wirkung |
|---|---|
| `/skycoat modul next an` oder `aus` | Wetter für beide Next!-Flächen gemeinsam umschalten. |
| `/skycoat modul nextleiste an` oder `aus` | Wetter für die Zielleiste separat umschalten. |
| `/skycoat status` | Zeigt, welche Flächen gerade aktiv sind. |

Zum Ausprobieren das Questfenster mit `/qt` öffnen und `/skycoat test nacht schnee stark` eingeben. Den Größenanfasser unten rechts ziehen, dann das Auge für die Transparenz betätigen. Die Zielleiste braucht einen sichtbaren Rand oder eine sichtbare Hintergrundplatte. Bei allein eingeblendeten Trennstegen ruht ihr Wetter. `/skycoat live` schaltet zurück zum Spielwetter.

## Prüfstand

| Kategorie | Stand |
|---|---|
| **Im Client verifiziert** | Hier stand kein spielbarer Forever-Client zur Verfügung. |
| **Nur simuliert und offline geprüft** | Lua 5.1 mit nachgebildeten Client-Frames. Für die Optionen wurden auch die originalen Lua-Definitionen des Forever-Einstellungsmenüs ausgeführt. Die Tests decken Erstöffnung, Profilwechsel, Slash-Befehle, verschiebbare Minimap-Symbole und die Übergabe an eine fremde Symbolleiste ab. Die Materialstudie folgt dem Sand vom Kamm über einzelne nasse Stellen bis ins Auffangbecken. Zwei Durchläufe mit identischem Wetter zeigen die Wischfurche und ihren Endwall. Weitere Prüfungen verfolgen die Wasserperle bis zur Ringwelle sowie den Übergang vom nassen zum gefrorenen und wieder erwärmten Rand. Das 128-Sekunden-GIF zeigt die vom Addon gezeichneten Texturen in Spielgröße und in festen Nahansichten. |
| **Noch offen** | Sicht- und Bedienprobe für das Minimap-Symbol und die native Optionsseite im Forever-Client, auch mit FlareUI und DaylightUI. Außerdem Bedienprobe mit physischer Maus, Keybinds, Next!, UI-Skalierung und Kampfhinweisen im laufenden Forever-Client. Auch die echten Intensitätswerte je Wettertyp und das zonenspezifische Licht benötigen einen Clienttest. |
| **Verfügbarkeit im Wetterexport** | Forever meldet Wettertyp und Intensität. Der Klimakatalog liefert Modellwerte für Temperatur, Luftfeuchte und Bodensand. Kondensation, Ablagerung, Verwehung und Abtrag berechnet das Addon. |

Die GIFs visualisieren die Texturaufrufe des Addons über einer nachgestellten UI. **Kantenwetter** dauert 84 Sekunden. Feste Detailansichten zeigen den westlichen Minimapbogen und die linke Ecke der Hauptleiste. In dieser Aufnahme sind die optionalen Leisten-Endstücke ausgeblendet, damit der Weg um die Ecke zu sehen ist. Die Wetterstudie dauert 96 Sekunden, der Layouttest 72 Sekunden, die Schmelze 48 Sekunden und der nahtlose Regenloop 5 Sekunden. Für Spieler und Ziel zeigt die Vorschau gemeinsam genutzte Blizzard-Grafiken in den Forever-Abmessungen. Die Camelot-Grafik kann im Spiel abweichen. [Blizzard-Texturspiegel](https://github.com/Gethe/wow-ui-textures/tree/04522546e468ac33a7685d5ee5a5f47a9404da76) · [Atlasdaten](https://github.com/Ketho/BlizzardInterfaceResources/blob/bac27281b3eefc8d1cce526c96ad63a2039d41ad/Resources/AtlasInfo.lua)

Für die Bedienprobe `/skycoat effekt stark` und `/skycoat schmelze` wählen. Einen Kartenpin anfahren, zoomen, eine Quest aufklappen, Spieler oder Ziel anklicken und eine Aktion per Maus und per Keybind auslösen. Einen bekannten Next!-Button und Tooltip prüfen. Mit `/skycoat aus` direkt vergleichen. Nach Zonenwechsel, Kampf, UI-Skalierung und `/reload` den Status erneut aufrufen.
