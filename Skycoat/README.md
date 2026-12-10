# Skycoat

Skycoat adds lighting, rain, snow, and sand to the UI frames in WoW Forever.

## Installation

Extract the ZIP into `Interface/AddOns` so the addon loads from `Interface/AddOns/Skycoat/Skycoat.toc`. Open **Settings → AddOns → Skycoat** with the minimap button or `/skycoat options`.

**Balanced** is the default and uses the size and density of the Immersive profile from 0.18.2. **Subtle** uses slightly smaller effects and fewer particles. **Immersive** adds larger, denser effects and lets deposits extend farther across exposed frame edges. All three profiles use the same material opacity and lighting strength. The **Frames** page controls individual surfaces, and **Demos** selects live weather, a demo, or a manual test.

**Weather effects** controls individual prepared-palette effects and their update rates. The player frame, minimap, experience bar, action bars, end caps and chat windows display weather when their active layouts have matching artwork. The production textures are tracked in issue #5. [Supported layout IDs](../docs/effect-architecture.md)

Each snowflake gets a seeded flight and landing point. Snowbanks, puddles, and dunes form at seeded sites and stay anchored while they grow. Effect intensity allows up to one, two, or four additional deposits of each kind per exposed ledge. Icicles form at surveyed points on the underside of a frame, and mature frost crystals can break away and grow back elsewhere. Live weather and previews share these renderers. Use `/skycoat seed 1729` followed by `/skycoat demo` to replay the same weather journey.

## Commands

| Command | Behavior |
|---|---|
| `/skycoat help` | Show the command reference. |
| `/skycoat options` | Open settings. |
| `/skycoat effect <subtle\|balanced\|immersive>` | Set the effect profile. |
| `/skycoat on` or `/skycoat off` | Toggle all Skycoat effects. |
| `/skycoat module <frame> <on\|off>` | Toggle `minimap`, `tracker`, `player`, `target`, `actionbar`, `xp`, `chat`, `next`, or `nextbar`. The action bar switch covers bars 1–8 and their end caps. Chat covers the selected tab and visible undocked windows. |
| `/skycoat icon <on\|off>` | Toggle the minimap button. |
| `/skycoat motion <reduced\|normal>` | Set the animation level. Reduced motion also suppresses lightning reflections. |
| `/skycoat speed <0-300>` | Set **Effect speed (%)** for live weather and previews. 0 holds particle positions, falling ice, slides and ripples. 100 is normal and 300 runs motion at triple speed. Deposits keep evolving at the selected simulation rate. |
| `/skycoat simulation <0-200>` | Set **Simulation speed (%)** for live weather and previews. At 100, deposits and wind develop at the original rate. At 50 they take twice as long. At 0 buildup and thaw pause, released material can finish its trip, and landed runoff enters its original basin when the simulation resumes. |
| `/skycoat lightning <on\|off>` | Toggle lightning reflections. |
| `/skycoat brush <on\|off>` | Toggle brushing. Move the cursor across deposits without pressing a mouse button. |
| `/skycoat test dusk rain heavy` | Start a manual test. Optional intensity defaults to `light`. |
| `/skycoat time <time>` | Set `morning`, `day`, `dusk`, `night`, or a time such as `06:45`. |
| `/skycoat weather <weather>` | Set `clear`, `rain`, `snow`, `sandstorm`, `other`, `unknown`, `storm`, `fog`, `frost`, `dew`, or `wind`. |
| `/skycoat intensity <light\|moderate\|heavy>` | Set manual weather intensity. Clear and unknown weather have no intensity. |
| `/skycoat temperature <cold\|mild\|auto>` | Set simulated air temperature. |
| `/skycoat humidity <0–100\|auto>` | Set relative humidity or restore the zone value. |
| `/skycoat climate [zone name]` | Show the live climate or try a zone such as `Ironforge`. English and German place names are accepted. |
| `/skycoat status` | Show the mode, climate, frames, and live readings. The numbers after **Action Bars** identify the bars currently carrying weather. |
| `/skycoat measure [light\|moderate\|heavy]` | Show calibration values or record a weather reference in Live mode. |
| `/skycoat seed <number\|fixed\|random>` | Set demo repeatability. A seed change restarts the running demo. |
| `/skybench` | Open the optional Skycoat Benchmark companion. Its controls and results share one window. All benchmark commands below require the companion. |
| `/skycoat benchmark [seconds]` | Measure Skycoat callback time and client frame intervals. Defaults to 30 seconds. Accepts whole numbers from 5 to 120. |
| `/skycoat benchmark detail [seconds]` | Add inclusive timings and counters for effects, layout, and rendering. |
| `/skycoat benchmark stop` or `/skycoat benchmark report` | End the current run or show the last result from this session. |
| `/skycoat live` | Return to your current zone, time, and weather. |

**Weather journey** runs for 129 seconds. Set `/skycoat seed 1729` and start it with `/skycoat demo`. The seed determines chapter order and visual variations. Each lap visits winter and the forge, desert dunes and rainfall, a thunderstorm, and mist and sunlight. Local brush strokes displace snow, sand and water. The current chapter appears in `/skycoat status`. Choose `/skycoat live` to return to the game weather.

The journey clock uses real preview time. Both speed sliders, the effect profile, frame visibility, reduced motion and lightning preferences apply during the journey. For the full motion preview choose Immersive, both speeds at 100%, normal motion and lightning enabled. Thawing wet snow can drip from an exposed lower edge in every profile. Rain in every profile drains through exposed outlets. Other demos are `extended`, `edges`, `loop`, `thaw`, `forge`, `climate-tour`, `sandstorm`, and `material`. Earlier German commands still work in saved macros.

For slower buildup, leave **Effect speed (%)** at 100 and lower **Simulation speed (%)**. This spaces out Lua material updates for accumulation, melting, drying, and wind changes. The renderer continues to animate existing airborne effects between updates. The optional `/skycoat benchmark detail 30` reports material simulation calls separately from rendering and records the selected percentage.

To try light snowfall, use `/skycoat test day snow light` and `/skycoat climate Dun Morogh`. Watch the exposed edges as deposits build, ice breaks off, and fresh snow replaces earlier drifts. Switch to `/skycoat climate Ironforge` to warm the same deposits. Use `/skycoat live` to resume local conditions.

## Technical notes and test scenarios (German)

### Innenräume

Im Live-Modus liest Skycoat bei Gebietswechseln und bei der regulären Wetterabfrage `IsIndoors()`. In Innenräumen klingt der Niederschlag ab. Schnee taut auf den Rahmen, Wasser trocknet und Sand rieselt langsam ab. Das Modell verwendet mindestens 20 °C und übernimmt höhere lokale Temperaturen wie die Schmiedehitze in Ironforge. Beim Hinausgehen wirken das aktuelle Außenwetter und das Zonenklima wieder auf die vorhandenen Beläge. `/skycoat status` zeigt den Innenraumzustand und das vom Client gemeldete Wetter.

### Mit der Maus wischen

`/skycoat brush on` eingeben. Den Mauszeiger ohne gedrückte Taste quer über eine sichtbare Ablagerung bewegen. Schnee löst sich in kleinen Flocken. Wasser spritzt in Tropfen weg. Im Sand verdrängt der Strich lose Körner bis zu seinem Endpunkt, wo ein Wall entsteht. Ein dunkler, feuchter Fleck hält besser zusammen. Mit `/skycoat motion reduced` bleiben Furche und Wall auch ohne umherfliegende Körner sichtbar.

| Material | Versuch im Einzeltest |
|---|---|
| Schnee | `/skycoat test night snow heavy` eingeben und bei Bedarf `/skycoat climate Dun Morogh` wählen. Sobald auf der Aktionsleiste ein Schneehaufen liegt, nur über eine der beiden Ecken streichen. Bei weiterem Schneefall wächst die Stelle wieder zu. |
| Wasser | `/skycoat test day rain heavy` und `/skycoat temperature mild` wählen. Über eine Pfütze an der unteren Rahmenkante streichen. Bei teilweise gefrorenem Wasser bleibt die Eisschicht sichtbar. |
| Sand | `/skycoat test day sandstorm heavy` und `/skycoat climate Tanaris` wählen. Sobald eine Wehe sichtbar ist, die Böen mit `/skycoat weather clear` abklingen lassen. Erst über eine kurze Strecke nach rechts streichen, dann zurück nach links. Anschließend den Sandsturm wieder einsetzen lassen und die Windseite der Furche beobachten. |

Die Fassung reagiert auf die Bewegung. Der ruhende Zeiger lässt Material anwachsen. Beim Ziehen eines Gegenstands, mit gedrückter Maustaste und im Kampf ruht die Erkennung. Die Abfrage liest Cursorposition und Skalierung. Klicks, Mausrad und Tastatur verarbeitet die gewohnte UI. `/skycoat live` wechselt zu den Spieldaten. [Cursor-API im Forever-Export](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/InputDocumentation.lua)

Das 24-Sekunden-GIF **Wischmodus** zeigt denselben Mausweg mit aktiviertem und deaktiviertem Modus nebeneinander. Um Sekunde 3 löst sich der lockere Schnee über der ersten Aktionstaste. Um Sekunde 11 spritzt Wasser unter der Leiste hervor. Um Sekunde 19 weht Sand von der oberen Kante. Die Aktionsleiste ist unter der Nahaufnahme in Spielgröße zu sehen.

### Beschlag, Kondenswasser und Sand testen

1. Mit `/skycoat test 12:00 clear` beginnen und `/skycoat climate Stranglethorn` eingeben. Bei 95 % modellierter Luftfeuchte bilden sich auf der Metallfassung feine Wasserperlen. An den Abläufen sammeln sie sich, bis sich ein Tropfen löst. Im Krater von Un’Goro gelten 96 %. Mit `/skycoat climate Ungoro` lässt sich der Übergang bei gleichem Wetter verfolgen.
2. Mit `/skycoat climate Tanaris` in 18 % Luftfeuchte wechseln. Der vorhandene Film trocknet. An den geschützten Stellen lagert sich allmählich Sand ab. Wer nur den Einfluss der Feuchte vergleichen möchte, kann sie mit `/skycoat humidity 95` erhöhen und mit `/skycoat humidity auto` wieder auf den Zonenwert setzen.
3. `/skycoat weather sandstorm` wählen. Mit `/skycoat intensity light`, `mittel` und `stark` lassen sich die Einschläge an der angeströmten Seite vergleichen. Auf der windabgewandten Seite wächst die Wehe. Nach `/skycoat weather clear` enden die Stöße, der abgelagerte Sand bleibt liegen. Mit `/skycoat weather rain` lässt sich das Abspülen beobachten.

Die Demo `/skycoat climate-tour` hält das Mittagslicht konstant. Nach 28 Sekunden wechselt sie vom Schlingendorntal nach Un’Goro, bei Sekunde 48 nach Tanaris. Der leichte Sandsturm setzt bei Sekunde 68 ein, der starke bei Sekunde 76. Ab Sekunde 88 klärt sich die Luft. `/skycoat live` beendet die Simulation.

Das 104-Sekunden-GIF **Dschungel und Wüste** zeigt beide Enden derselben Aktionsleiste. Um Sekunde 20 löst sich unter der ersten Taste ein Kondenswassertropfen. Ab Sekunde 76 lassen sich auf den beiden Seiten die Kornstöße und der Aufbau der geschützten Sandwehe gleichzeitig beobachten. Spielerrahmen und Aktionsleiste sind zum Vergleich auch in Spielgröße zu sehen.

### Sandböen und Verwehungen

Im Live-Modus setzt der Wind ein, sobald Forever am Standort der Spielfigur `Enum.WeatherType.Sandstorm` meldet. Das gilt auch beim Betreten eines neuen Gebiets und bei unbekannter Karten-ID. Ein klarer Tag in Tanaris kann eine dünne Ablagerung aus dem sandigen Bodenprofil hinterlassen. „Sonstiges“, eine fehlende Wettermeldung und das Bodenprofil lösen jeweils keinen Sandsturm aus. Die dokumentierte Abfrage liefert Wettertyp und Intensität. Windrichtung, Böen und Wirbel berechnet das Addon für die Darstellung. [Forever-Wetterabfrage](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/WeatherScriptDocumentation.lua) · [Wettertypen im Clientexport](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/WeatherConstantsDocumentation.lua)

Die kleinen „Windrosen“ sind offene Staubkringel. Sie ziehen mit einer Böe entlang des Kartenrings oder einer freien Leiste. Ein Eckwirbel bleibt dagegen kurz an einer windabgewandten Schulter und löst sich dort wieder auf. Die Kornsprünge dicht am Metall greifen die **Saltation** auf. Feiner Staub bildet eine dünne Fahne. Wo die Fassung den Wind abschirmt, wächst eine Wehe mit flachem Fuß und steilerer Flanke. Nach dem Sturm klärt sich die Luft zuerst. Regen und der optionale Mauswischer tragen die verbliebene Wehe ab. [National Park Service zu Sandtransport](https://www.nps.gov/articles/aeolian.htm) · [USGS-Feldbeispiele zu Ablagerungen im Windschatten, Abb. 8](https://pubs.usgs.gov/pp/1825/pp1825.pdf#page=29) · [WMO zu sichtbaren Staubwirbeln](https://cloudatlas.wmo.int/en/dust-whirl-or-sand-whirl.html)

Für den direkten Vergleich `/skycoat sandstorm` eingeben. Bei Sekunde 6 setzt der leichte Sturm ein, bei 18 die mittlere und bei 30 die starke Stufe. Die Windseite zeigt die auftreffenden Körner. Auf der gegenüberliegenden Seite wächst der Kamm. Mit `/skycoat effect subtle` und `/skycoat effect immersive` lässt sich dieselbe Ablagerung während der Vorführung unterschiedlich deutlich betrachten. Für einen beliebig langen Einzeltest `/skycoat test day sandstorm heavy` verwenden. `/skycoat weather rain` zeigt anschließend, wie dieselbe Ecke freigespült wird.

Das separate 64-Sekunden-GIF **Sandsturm** verwendet `/skycoat seed 1701`, `/skycoat effect immersive` und `/skycoat sandstorm`. Es zeigt beide Leistenenden in fester Vergrößerung. So lässt sich auch nach dem Abflauen erkennen, wie viel Sand auf derselben Ecke zurückbleibt.

### Die 128-sekündige Materialstudie

`/skycoat seed 1701` und `/skycoat material` starten die Vorführung. Das Mittagslicht bleibt für den Vergleich auf derselben Fassung stehen. Die fünf Kapitel laufen ohne Zurücksetzen der Ablagerungen ineinander. Das 128-Sekunden-GIF wurde mit Version 0.11.0 und der damaligen Stufe Stark aufgenommen. Die aktuelle Gegenüberstellung der drei Profile zeigt denselben Wetterzustand jeweils bei Gering, Balanced und Immersiv.

| Zeit | Beobachtung |
|---|---|
| 0–24 s · Tanaris | Die windabgewandte Flanke wird steiler und gibt nach. Am Kamm fehlt anschließend ein Stück. Dieselben Körner bilden weiter unten einen flacheren Fuß. Am Minimapring führt der Weg um den Bogen. |
| 24–40 s · Tanaris | Einzelne dunkle Stellen entstehen im Sand. Neben ihnen können trockene Körner weiter abrutschen. Ab Sekunde 27 legt der Regen eine kurze Pause ein. An den feuchten Stellen bilden sich Trocknungsränder. Der kräftige Schauer ab Sekunde 30 trägt ockerfarbenes Sediment bis zur nächsten Mulde. |
| 40–68 s · Tanaris | Der Wind dreht. Mit `/skycoat brush on` über die neue Wehe streichen. Am Ende des Strichs liegt ein kleiner Wall. Bei weiterem Sandtransport füllt sich zuerst die dem Wind zugewandte Seite der Furche. Im GIF fährt der Zeiger ab Sekunde 54 über die rechte Schulter der Aktionsleiste. Die Vergleichsansicht zeigt dieselbe Stelle mit ausgeschaltetem Wischen. |
| 68–91 s · Wald von Elwynn | An der Unterkante sammelt sich Regen. Trifft eine weitere Wasserperle in die Pfütze, läuft von ihrer Auftreffstelle eine Welle bis zum unregelmäßigen Rand. Bei voller Mulde kann sich unten ein Tropfen lösen. |
| 91–128 s · Dun Morogh und Eisenschmiede | In Dun Morogh kühlt das Metall ab. Hängendes Wasser friert am Auslass fest. In Eisenschmiede ab Sekunde 114 taut die Spitze. Beobachte erst die Wasserperle am Zapfen und dann den Dampf am wärmer werdenden Rahmen. |

Für den Einzeltest `/skycoat test day rain heavy` eingeben und mit `/skycoat climate Wald von Elwynn` die Ecken volllaufen lassen. Bei gleichem Regen mit `/skycoat climate Dun Morogh` abkühlen. Sobald ein Zapfen sichtbar ist, `/skycoat weather clear` und `/skycoat climate Ironforge` wählen. `/skycoat live` beendet auch diesen Test und liest Zeit, Standort und Wetter neu ein.

### Regen, Eis und Tauwasser an derselben Ecke testen

1. `/skycoat test dusk rain heavy` und `/skycoat temperature mild` eingeben. Etwa 15 bis 20 Sekunden lang die Unterkante der Hauptaktionsleiste beobachten. Zufließende Tropfen füllen eine flache Pfütze.
2. `/skycoat weather clear` und `/skycoat temperature cold` wählen. Der Zufluss lässt nach, Wasser bleibt zurück. In den nächsten 10 bis 20 Sekunden wächst Eis vom Metall in die Pfütze. Lässt man den Regen eingeschaltet, kann auch nachfließendes Wasser auf der kalten Kante anfrieren.
3. `/skycoat temperature mild` und `/skycoat time day` wählen. Die Eisgrenze zieht sich zurück, ein Teil des Schmelzwassers läuft über dieselbe Lippe ab. `/skycoat live` holt die aktuellen Spieldaten zurück.

Für trockenen Reif `/skycoat edges` neu starten und die ersten zehn Sekunden beobachten. Ab Sekunde 10 setzt Schnee ein. Ab Sekunde 30 schmilzt die Auflage, ab Sekunde 42 füllt Regen die Ecken. Die Kältephase beginnt bei Sekunde 56, das Tauwetter bei Sekunde 72. Mit einem festen Seed lässt sich der erste Durchlauf bei jedem Neustart wiederholen. In weiteren Umläufen wirken verbliebene Ablagerungen fort.

### Vom Schneeberg in die Schmiede

Im Live-Modus in Dun Morogh `/skycoat climate` eingeben und durch das Tor nach Eisenschmiede gehen. Die modellierte Lufttemperatur wechselt von −12 °C auf +42 °C, sobald der Client die Stadt meldet. Das Metall erwärmt sich langsamer. Schnee und Eis tauen an derselben Stelle. Ab 23 °C Metalltemperatur steigt dort Dampf auf, wo Schnee, Reif, Eis oder ein Wasserfilm Masse verlieren. Bei trockener Ankunft bleibt die Luft über der Fassung klar.

Ab 32 °C beginnt die Fassung von dunklem Kupfer ins Orange zu glühen. Auf Spielerrahmen, Zielrahmen und Aktionsleiste folgt das Licht der sichtbaren Metallkante. Die Transparenz der Originalgrafik und Aussparungen für benachbarte Inhalte begrenzen den Schimmer. Ein weicher Schein reicht über die Fassung hinaus. Die Glut hält sich auch am trockenen Rahmen und klingt beim Verlassen der Hitze mit der Metalltemperatur ab. Diese Schwellen sind für die Darstellung gewählt. Sie gelten für alle Zonenprofile. In Winterquell beträgt die Lufttemperatur dauerhaft −18 °C. Niederschlag und Tageszeit kommen weiterhin aus ihren eigenen Clientabfragen.

Die gleiche Abfolge lässt sich an jedem Standort ausprobieren. Mit `/skycoat test night rain heavy` beginnen, dann `/skycoat climate Dun Morogh` eingeben. Wenn die Tropfen gefroren sind, mit `/skycoat weather clear` den Regen beenden und `/skycoat climate Eisenschmiede` wählen. Mit `/skycoat climate Winterquell` friert zurückgebliebenes Wasser wieder an. Auf bereits getrocknetem Metall wächst Reif. `/skycoat live` kehrt zum Klima des tatsächlichen Standorts zurück. [Orte und Modelltemperaturen](Zonenklima.md)

Das separat mitgelieferte GIF **Zonenklima** zeigt 68 Sekunden bei klarem Himmel und festem Mittagslicht. Schnee und gefrorener Regen stammen aus einem Vorlauf in Dun Morogh. Bei Sekunde 8 wechselt die simulierte Spielerzone nach Eisenschmiede, bei Sekunde 48 nach Winterquell. Feste Ausschnitte zeigen dieselbe Aktionsleistenecke und denselben Minimapbogen während des gesamten Übergangs. Lufttemperatur, Metalltemperatur und der Zustand der Ablagerungen stammen aus dem laufenden Addon.

## Was Forever liefert

Geprüfter Clientexport **1.60.1.71139**. `C_Weather.GetCurrentWeather()` liefert `type` und `intensity`. `WEATHER_CHANGED` besitzt keine Nutzlast. Das Addon fragt beim Login, beim Betreten der Welt, bei Wetter- und Zonenwechseln erneut ab. Ein langsames Nachlesen aktualisiert auch die Uhr. Dokumentiert sind Klar, Regen, Schnee, Sandsturm und Sonstiges. Sonstiges erhält keine spezifische Wettergrafik. Bei fehlender API, unlesbaren Daten oder einer neuen Typ-ID meldet der Status „Unbekannt“. Vorhandene Spuren können in beiden Fällen weiter abklingen. [Wetterabfrage und Ereignis](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/WeatherScriptDocumentation.lua) · [Wettertypen](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/WeatherConstantsDocumentation.lua)

**Live-Stärke messen.** Der Export nennt eine Zahl ohne Wertebereich oder Stufengrenzen. Bis drei echte Referenzen für denselben Wettertyp vorliegen, verwendet Skycoat Leicht. Im Live-Modus bei sichtbar leichtem, mittlerem und starkem Wetter jeweils `/skycoat measure light`, `/skycoat measure moderate` und `/skycoat measure heavy` eingeben. Jeder Befehl übernimmt den gerade gelesenen Rohwert. Erst aus drei aufsteigend oder absteigend geordneten Messungen entstehen die beiden Grenzen als Mittelpunkte benachbarter Referenzen. `/skycoat measure` zeigt den Stand. Ein fehlender Intensitätswert bei bekanntem Wetter ergibt immer Leicht.

**Licht.** `GetGameTime()` liefert Stunde und Minute. `C_DateAndTime.IsDayTime()` beeinflusst die Mischung und ermöglicht bei fehlender Uhr ein einfaches Tag- oder Nachtlicht. `DIEL_CYCLE_CHANGED` stößt eine neue Abfrage an. 06:30 und 19:30 sind künstlerische Farbanker. Die tatsächlichen Dämmerungsfarben und Zeiten der jeweiligen Zone brauchen einen Sichtabgleich im Client. [Realm-Uhr](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/SystemTimeDocumentation.lua) · [Tag/Nacht-Signal](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/DateAndTimeDocumentation.lua)

**Zonentemperatur.** Die Karte der Spielerfigur, Ortsnamen und Instanzkennung liefern den Standort. Jeder katalogisierte Ort hat einen festen Klimawert. Untergebiete können den Wert ihrer übergeordneten Zone erben. Der Wechsel setzt eine neue Zieltemperatur für das Material. Diese gilt bei Tag und Nacht. Fehlt vorübergehend der Standort, klingt die vorhandene Wärme oder Kälte aus, bis eine neue Zuordnung gelingt. Für einen unbekannten Ort zeigt der Status „Klimaprofil offen“. Bestätigter Schneefall kann die Fassung auch dann abkühlen. [Karten-API](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua) · [Instanzkennung](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/InstanceDocumentation.lua) · [Klimakatalog und Datenquellen](Zonenklima.md)

Relative Luftfeuchte und die Menge losen Sands am Boden sind Eigenschaften des Zonenprofils. Das Addon schätzt aus Lufttemperatur und Feuchte den Taupunkt. Kühlere Metallkanten beschlagen zuerst. In feuchter Luft bleibt der Wasserfilm länger erhalten. Auch bei einer unbekannten Wettermeldung kann ein bekanntes Gebiet die Fassung beschlagen lassen. Für harte Sandtreffer verwendet der Live-Modus den Wettertyp Sandsturm. [Klimaprofile](Zonenklima.md) · [Felder der Wetterabfrage](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/WeatherScriptDocumentation.lua)

## Wo die Effekte sitzen

Flocken landen von außen, Frost wächst aus der Kante, Dunst zieht seitlich daran entlang. Für die äußeren Effekte verwendet Lua kleine transparente Texturen hinter dem jeweiligen Rahmen. Bis zu 22 lokale UI-Einheiten entlang der Flächennormale stehen ihnen zur Verfügung. Beim Skalieren wachsen Abstand, Schneehöhe und Fallstrecke mit. Belegt ein Nachbarelement den Platz, entfällt dort die betreffende Textur. Nässe, Schnee, Frost, Staub, Dunst und Wind folgen eigenen Zielwerten. Ein fester Seed hält die Form eines sichtbaren Hügels auch nach einem Wetter- oder Zielwechsel wiedererkennbar.

Jede Fassung besitzt getrennte Abläufe an beiden Seiten. Die Windrichtung bestimmt, wie viel Schnee an der jeweiligen Schulter liegen bleibt. An Rundungen rieselt bereits lockeres Material ab, bevor die größere Wehe bricht. Auf waagerechten Absätzen bewegt sich das Wasser langsam. An steileren Flanken nimmt es Fahrt auf. Unter einer belegten Stelle läuft der Bewegungsverlauf weiter, bis die Spur wieder freiliegt. Die unteren Ecken halten Wasser zurück, bis es überläuft. Ort und Umriss einer Pfütze bleiben während des Gefrierens erhalten. Nach einem Reload werden auch laufende Rinnsale und vereiste Pfützen wiederhergestellt.

| Blizzard-Modul | Fläche und Aussparungen |
|---|---|
| **Minimap** | Die feste Karte und die rotierende Karte haben eigene Wetterprofile. Bei Rotation sitzt die Auflage auf dem stillstehenden Ring. Die Buttons bleiben bedienbar und beeinflussen die Profilwahl nicht. |
| **Questtracker** | Der Belag bleibt an der Hauptüberschrift „All Objectives“, auch beim Aus- und Einklappen der Quests. Text, Schalter und benachbarte Questzeilen bleiben frei. |
| **Spieler** | Vorgefertigte Auflagen folgen der originalen Rahmentextur für das Spielerporträt. Bei einem unbekannten Layout oder fehlender Grafik bleibt der Rahmen frei. |
| **Ziel** | Das Kantenwetter folgt der Fassung und hält Platz für die geschützte Aurazeile frei. |
| **Aktionsleisten** | Waagerechte Leisten tragen eine durchgehende Wetterkante. Senkrechte Leisten tragen einen Kopf und zwei Außenstreifen. Die sichtbaren Greifen oder Wyvern verwenden pro Seite eine eigene Palette. |
| **XP-Leiste** | Leiste 3 belegt rechts, Leiste 4 links. Bei beiden aktiven Leisten pausiert das XP-Wetter. Skycoat merkt sich den XP-Schalter. |
| **Chatfenster** | Wetter sitzt an der freien rechten Außenkante des ausgewählten Chatfensters und sichtbarer abgedockter Fenster. Eingabe und Mausrad bleiben bedienbar. |

Die Effektebenen lassen Maus und Mausrad durch. Im Kampf zeichnet Skycoat auf bereits erkannten Rahmen weiter. Geschützte Layouts werden nach Kampfende neu eingelesen. Änderungen aus dem HUD-Editor übernimmt Skycoat nach dem Schließen. Unbekannte Vorlagen und unlesbare Schutzbereiche werden übersprungen. Blendet man alle sichtbaren Module aus, pausiert die Demo und setzt anschließend am selben Zustand fort.

Vorlagen aus dem untersuchten Build. [Minimap](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_Minimap/Camelot/Minimap.lua) · [Questtracker](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_ObjectiveTracker/Blizzard_ObjectiveTrackerModule.xml) · [Spielerrahmen](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_UnitFrame/Mainline/PlayerFrame.xml) · [Zielrahmen](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_UnitFrame/Mainline/TargetFrame.xml) · [Hauptaktionsleiste](https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_ActionBar/Mainline/MainActionBar.xml)

## FlareUI und DaylightUI

Skycoat wählt für Minimap, Questtracker, Spielerrahmen, Zielrahmen und Hauptaktionsleiste einzeln den sichtbaren Rahmen. So kann etwa der Questtracker von DaylightUI stammen, während die Aktionsleiste ihr Blizzard-Layout verwendet. Das funktioniert in der Demo und im Live-Modus. Änderungen am Layout werden auch nach dem Login erkannt.

| Adapter | Unterstützte Flächen |
|---|---|
| **FlareUI 7.2.7** | Vorbereitete Profile für den linken Spielerporträtring und die quadratische 244er-Minimap mit Bronzefassung. Questtracker und Zielrahmen verwenden weiterhin den Konturpfad. Eigene Aktionsleisten-Skins benötigen passende Palettenprofile. [FlareUI-Quellstand](https://github.com/malkkav/FlareUI/tree/0dad274a941449801c8bebf98e97ddc9b0886724) |
| **DaylightUI 2.6.3** | Vorbereitete Profile für das linke Spielerporträtband und den freistehenden runden Kartenring. Questtracker und Zielrahmen verwenden weiterhin den Konturpfad. Eigene Aktionsleisten-Skins benötigen passende Palettenprofile. [DaylightUI-Quellstand](https://github.com/dayightt/DaylightUI/tree/fb12c7f2307644f7e246e84dcc68e7119cfe3fee) |

Bei schrägen DaylightUI-Rahmen werden die messbaren geraden Abschnitte verwendet. Auf einzelnen Kanten sammeln sich Tropfen und Schnee. Umlaufende Schmelzwasserspuren benötigen eine zusammenhängende Fassung. Bei ausgeblendeter Zierkante und bei freistehenden polygonalen DaylightUI-Tasten ruht der betreffende Effekt.

Mit `/skycoat status` lässt sich die Zuordnung außerhalb des Kampfes prüfen. Für eine gebundene Palette nennt die Ausgabe die Layout-ID. Bei einem aktiven Konturadapter steht dort sein Name. Zum Sichttest ein Ziel anwählen und `/skycoat test night snow heavy` eingeben. Nach einem Wechsel des Layouts sollte die Schneekante am neuen Rahmen sitzen. Mit `/skycoat live` endet der Test.

Weitere Palettenprofile können über `SkycoatWeatherProfiles` einen Anker und eine Bildfolge registrieren. Die Profilwahl und die Maße der unterstützten Layouts sind in der [Effektarchitektur](../docs/effect-architecture.md) dokumentiert.

Weitere Adapter für den Konturpfad lassen sich wie [FlareUI.lua](FlareUI.lua) und [DaylightUI.lua](DaylightUI.lua) über [UIAdapters.lua](UIAdapters.lua) anbinden. Jeder Adapter identifiziert die sichtbare Fassung und meldet deren nutzbare Kanten und Aussparungen. Beanspruchen zwei Suiten gleichzeitig dasselbe Modul, pausiert dessen Wetter.

## Next!

Skycoat erkennt Next! über den Ordner `QuestTargets`. Das Questfenster und die Zielleiste können gleichzeitig Wetter tragen, auch wenn ein weiterer Questtracker aktiv ist. Beim Verschieben und Skalieren folgt das Wetter der sichtbaren Fassung. Im Transparenzmodus des Questfensters verschwindet das Wetter zusammen mit dessen Rand. [Adapter](Next.lua) · [Untersuchter Quellstand von Next! 1.9.1](https://github.com/simonjacknine/next/tree/c5919be120d53e497b26f35fdf2e3d948d7e47de/QuestTargets)

| Befehl | Wirkung |
|---|---|
| `/skycoat module next on` oder `aus` | Wetter für beide Next!-Flächen gemeinsam umschalten. |
| `/skycoat module nextbar on` oder `aus` | Wetter für die Zielleiste separat umschalten. |
| `/skycoat status` | Zeigt, welche Flächen gerade aktiv sind. |

Zum Ausprobieren das Questfenster mit `/qt` öffnen und `/skycoat test night snow light` eingeben. Den Größenanfasser unten rechts ziehen, dann das Auge für die Transparenz betätigen. Bei ausgeblendeter Hintergrundplatte nutzt Skycoat die sichtbaren Kompassränder der Next!-Zielleiste. `/skycoat live` schaltet zurück zum Spielwetter.

## Prüfstand

| Kategorie | Stand |
|---|---|
| **Im Client verifiziert** | Hier stand kein spielbarer Forever-Client zur Verfügung. |
| **Nur simuliert und offline geprüft** | Lua 5.1 mit nachgebildeten Client-Frames. Für die Optionen wurden auch die originalen Lua-Definitionen des Forever-Einstellungsmenüs ausgeführt. Die Tests decken Erstöffnung, Profilwechsel, Slash-Befehle, verschiebbare Minimap-Symbole und die Übergabe an eine fremde Symbolleiste ab. Die Materialstudie folgt dem Sand vom Kamm über einzelne nasse Stellen bis ins Auffangbecken. Zwei Durchläufe mit identischem Wetter zeigen die Wischfurche und ihren Endwall. Weitere Prüfungen verfolgen die Wasserperle bis zur Ringwelle sowie den Übergang vom nassen zum gefrorenen und wieder erwärmten Rand. Das 128-Sekunden-GIF zeigt die vom Addon gezeichneten Texturen in Spielgröße und in festen Nahansichten. |
| **Noch offen** | Sicht- und Bedienprobe für das Minimap-Symbol und die native Optionsseite im Forever-Client, auch mit FlareUI und DaylightUI. Außerdem Bedienprobe mit physischer Maus, Keybinds, Next!, UI-Skalierung und Kampfhinweisen im laufenden Forever-Client. Auch die echten Intensitätswerte je Wettertyp und das zonenspezifische Licht benötigen einen Clienttest. |
| **Verfügbarkeit im Wetterexport** | Forever meldet Wettertyp und Intensität. Der Klimakatalog liefert Modellwerte für Temperatur, Luftfeuchte und Bodensand. Kondensation, Ablagerung, Verwehung und Abtrag berechnet das Addon. |

Die GIFs visualisieren die Texturaufrufe des Addons über einer nachgestellten UI. **Kantenwetter** dauert 84 Sekunden. Feste Detailansichten zeigen den westlichen Minimapbogen und die linke Ecke der Hauptleiste. In dieser Aufnahme sind die optionalen Leisten-Endstücke ausgeblendet, damit der Weg um die Ecke zu sehen ist. Die Wetterstudie dauert 96 Sekunden, der Layouttest 72 Sekunden, die Schmelze 48 Sekunden und der nahtlose Regenloop 5 Sekunden. Für Spieler und Ziel zeigt die Vorschau gemeinsam genutzte Blizzard-Grafiken in den Forever-Abmessungen. Die Camelot-Grafik kann im Spiel abweichen. [Blizzard-Texturspiegel](https://github.com/Gethe/wow-ui-textures/tree/04522546e468ac33a7685d5ee5a5f47a9404da76) · [Atlasdaten](https://github.com/Ketho/BlizzardInterfaceResources/blob/bac27281b3eefc8d1cce526c96ad63a2039d41ad/Resources/AtlasInfo.lua)

Für die Bedienprobe `/skycoat effect immersive` und `/skycoat thaw` wählen. Einen Kartenpin anfahren, zoomen, eine Quest aufklappen, Spieler oder Ziel anklicken und eine Aktion per Maus und per Keybind auslösen. Einen bekannten Next!-Button und Tooltip prüfen. Mit `/skycoat off` direkt vergleichen. Nach Zonenwechsel, Kampf, UI-Skalierung und `/reload` den Status erneut aufrufen.
