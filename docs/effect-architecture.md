# Skycoat-Effektarchitektur und Ingame-Benchmark

## Vorbereitete Wetterprofile · Issue #7

Ab 0.19.0 verwenden Live-Wetter, manuelle Tests und Demos denselben Palettenrenderer. Der Treiber bindet eine Fläche erst, wenn ein Grafikanbieter ein passendes Layout registriert hat. Fehlt es, bleibt die Fläche frei. Der Zweig enthält die Bindungen und den optionalen Benchmark mit eigenem Teststreifen. Die Freigabe und Auslieferung der Grafiken für das Spiel-HUD erfolgt in Issue #5. [Produktionsmatrix](Skycoat-Wetterpaletten-Matrix.md) · [Teststreifen und Messergebnis](performance-0.19.0.md) · [Code-Review und Regressionstests](code-review-0.19.0.md)

| Oberfläche | Layout-ID für die Grafikproduktion | Anker |
| --- | --- | --- |
| Nativer Spielerrahmen | `UI-HUD-UnitFrame-Player-PortraitOn` | Die 198 × 71 Einheiten große Rahmentextur im Spielerrahmen. Fahrzeug- und Ersatzrahmen benötigen eigene Profile. |
| Nativer Zielrahmen | `UI-HUD-UnitFrame-Target-PortraitOn` und `-C60`; passende Gold-, geflügelte und seltene Varianten nach Originalatlas | Originaltextur im Zielrahmen, 192 × 67 bzw. 194 × 68. Texturdatei, Porträtmaske und sichtbares Eliteornament bestimmen das Profil. [IDs und Ornamentmaße](../Skycoat/ProfileTarget.lua) |
| Nativer Questtracker | `UI-QuestTracker-Primary-Objective-Header` bzw. `-C60` | 300 × 40 große Titelgrafik. Der Anker bleibt bei Änderungen der Questliste stabil. [Trackerbindung](../Skycoat/ProfileTracker.lua) |
| Native Minimap | `UI-HUD-Minimap-Frame` bei fester Karte, `UI-HUD-Minimap-Frame-Circle` bei rotierender Karte | Bei Rotation trägt die stehende Ringunterlage die Auflage. Eine ausdrücklich mit `-C60` benannte Atlasvariante benötigt ihre eigene Layout-ID mit diesem Suffix. |
| Obere Gebietsleiste der Minimap | `minimapHeader` mit `ui-hud-minimap-header-button` | [Eigene Ankertextur](../Skycoat/ProfileMinimapHeader.lua) mit 152 × 23 UI-Einheiten am festen Standardring. Der Schalter `minimap` steuert beide Flächen. Nur bei Änderungen am Ring werden beide Profile erneut geprüft. Ein abweichender Header lässt den Ring aktiv. |
| Native XP-Leiste | `UI-HUD-ExperienceBar-Frame` | Die Rahmenkunst der tatsächlich angezeigten XP-Leiste. Beim Wechsel zu Ruf verschwindet das Wetter auf der Leiste. |
| Hauptleiste mit Rahmen | `UI-HUD-ActionBar-Frame-Horizontal`, `UI-HUD-ActionBar-Frame-Vertical` | `MainActionBar.BorderArt`, Referenz 572 × 56 bzw. 55 × 573. |
| Leisten 1–8 ohne Rahmengrafik | `Blizzard-ActionBar-Horizontal`, `Blizzard-ActionBar-Vertical` | Der gesamte native Leistenrahmen. Eine Reihe oder Spalte aus zwölf Feldern mit zwei Einheiten Abstand ergibt 562 × 45 bzw. 45 × 562. Die Form folgt der Ausrichtung im Bearbeitungsmodus. |
| Greif oder Wyvern | `UI-HUD-ActionBar-Gryphon-Left-C60`, `UI-HUD-ActionBar-Gryphon-Right-C60`, entsprechend `Wyvern` | Jeweils die eigene sichtbare Textur des linken oder rechten Endstücks, 154 × 95. |
| Chatfenster 1–10 | `Blizzard-Chat-Docked`, `Blizzard-Chat-Undocked`, bei Eingabefokus jeweils mit `-Typing` | Die Oberkante hinter den Reitern (`-Top`) und die 16 Einheiten breite rechte Außenkante folgen dem Fenster. Angedockt zeichnet nur der ausgewählte Tab. |
| FlareUI 7.2.7, Spieler und Minimap | `FlareUI-7.2.7-Player-Ring-Left`, `FlareUI-7.2.7-Minimap-Bronze-244` | Linker Porträtring ohne Stufenscheibe bzw. quadratische Minimap mit sichtbarer Bronzefassung in der 244er-Größe. |
| FlareUI 7.2.7, Zielrahmen | `FlareUI-7.2.7-Target-Ring-Right` | Rechte, ungespiegelte Ringtextur beim vorhandenen Ziel. Platte, Stufenscheibe, PvP-Wappen und Rangdrache müssen ausgeblendet sein. |
| FlareUI 7.2.7, Questtracker | `FlareUI-7.2.7-Tracker-Title-250`, `FlareUI-7.2.7-Tracker-Title-250-C60` | Dreiteilige Titelgrafik im 250 Einheiten breiten Tracker. Leinwand ist der 234 × 27 große Kopf. Die C60-Grafik hat eine eigene Atlasdatei. |
| FlareUI 7.2.7, XP | `FlareUI-7.2.7-XP-Thin-568` | Sichtbare dünne Fassung um ein einzelnes XP-Feld von 560 × 14, außen 568 × 22. Für Teilflächen gelten die Suffixe `-Left` und `-Right`. |
| FlareUI 7.2.7, Leisten 1–8 | `FlareUI-7.2.7-ActionBar-Frames-Horizontal`, `FlareUI-7.2.7-ActionBar-Frames-Vertical` | Eine ganze Reihe oder Spalte aus zwölf sichtbaren FlareUI-Frames-Fassungen von je 45 × 45 mit zwei Einheiten Abstand, bei ausgeblendeter Blizzard-Rahmengrafik. Der Leistenhalter trägt eine durchgehende Palette. |
| DaylightUI 2.6.3, Spieler und Minimap | `DaylightUI-2.6.3-Player-Portrait-Band`, `DaylightUI-2.6.3-Minimap-Bare-Ring` | Angedocktes linkes Porträtband bzw. freistehender Kartenring mit runder Maske. |
| DaylightUI 2.6.3, Zielrahmen | `DaylightUI-2.6.3-Target-Portrait-Band` | Rechtes angedocktes Porträt mit sichtbarem Originalband. Eliteverzierung, Maske und abgelöste Porträts geben diese Fläche frei. |
| DaylightUI 2.6.3, Questtracker | `DaylightUI-2.6.3-Tracker-Quest-Rule`, `DaylightUI-2.6.3-Tracker-Box-Top` | Ohne Kasten trägt die vollständig sichtbare, zwei Einheiten hohe Linie im Questkopf die Palette. Mit Kasten dient dessen gerades oberes Randstück zwischen den Ecken als Leinwand. |
| DaylightUI 2.6.3, Leisten 1–8 mit Hintergrund | `DaylightUI-2.6.3-ActionBar-Panel-Horizontal`, `DaylightUI-2.6.3-ActionBar-Panel-Vertical` | Rechteckiges Einzelpanel mit eckigen Enden, sichtbaren Randstreifen und vier Einheiten Abstand zum Halter. Gruppierte Panels bleiben frei. |
| DaylightUI 2.6.3, Leisten 1–8 ohne Hintergrund | `DaylightUI-2.6.3-ActionBar-Square70-Horizontal`, `DaylightUI-2.6.3-ActionBar-Square70-Vertical` | Zwölf sichtbare, eckige Tastenfassungen bei 70 % Größe und zwei Einheiten Abstand. Eine durchgehende Leinwand misst 400 × 31,5 oder 31,5 × 400. |

### Next! und QuestTargets

[Issue #25](https://github.com/simonjacknine/skycoat/issues/25) · Die Anzeige heißt **Next!**, der Addon-Ordner `QuestTargets`. Geprüft wurden der [Originalcode von v1.9.17](https://github.com/simonjacknine/next/tree/af59d24d70a632cd87a169d36b72e475286cf927/QuestTargets) und die lokalen Lua-Tests. Der Vergleich der Geometrie im Quellcode umfasst 1.9.1 bis 1.9.17 einschließlich 1.9.3-hotfix. Die vorhandene Erkennung der datierten 1.9.7-Preview bleibt bestehen. Unbekannte Versionen oder abweichende Anker erhalten keine Auflage.

| Oberfläche und Schalter | Validiertes Profil | Freie Flächen |
| --- | --- | --- |
| [Target Tracker](https://github.com/simonjacknine/next/blob/af59d24d70a632cd87a169d36b72e475286cf927/QuestTargets/UI.lua#L850-L891) · `next` | `QuestTargets-Window-Metal-Bottom` folgt dem unteren Metallsegment der NineSlice. Die Standardgröße ist 282 × 354, der Bereich 282–700 × 198–900. Ein explizit registriertes `QuestTargets-Window-Metal-<Breite>x<Höhe>` hat Vorrang. | Text, Ziehbereich, Zeilen und Größenänderungsgriff. Bei transparentem Rahmen ruht das Wetter. |
| [Target Picker](https://github.com/simonjacknine/next/blob/af59d24d70a632cd87a169d36b72e475286cf927/QuestTargets/TargetPicker.lua#L428-L562) · `nextpicker` unter `next` | `QuestTargets-Picker-Header-268x31` nutzt die feste obere Linie des gemeinsamen Kopfes von Titel und Kampfhinweis. Suche, persönliche Liste, Seiten und Gamepad verändern die Höhe des Fensters. | Die Auflage reicht von X 6 bis 230 und höchstens 1,61 UI-Einheiten unter die Oberkante. Die Tasten beginnen bei Y 4, das vergrößerte Schließen-Symbol bei X 237,5. Liste und Eingabe bleiben frei. |
| Kompass und Objective Bar · `nextbar` | `QuestTargets-Compass`, gruppierte horizontale und vertikale Kompasse mit oder ohne Platte. Die Prüfung umfasst Rahmen, Abstand und Trenner. | Freie Zwischenräume der Kompasse und Picker-Pfeile. Die Leiste kann bei geschlossenem Tracker sichtbar bleiben. |

Der [Adapter](../Skycoat/ProfileNext.lua) prüft in lokalen UI-Einheiten. Das [Palettenmodul](../Skycoat_Palettes/NextWeather.lua) verwendet die vorhandenen Metall- und Kantenmotive mit eigenen Ankern und Abmessungen. Die beiden Fenster erhalten je eine mausdurchlässige Ebene unter `UIParent`. Vor dem ersten Öffnen kann der Picker noch ohne Bildschirmposition sein. Skycoat prüft dann den lokalen TOPLEFT-Anker, hält die Ebene verborgen und kann sie während des Kampfes ohne erneute Vermessung einblenden. Bei einem unbekannten Layout wartet Skycoat auf die nächste sichere Prüfung.

**Reproduzierbare Offline-Prüfung.** `python tests/run.py` prüft die Skycoat-Bindungen und die tatsächlichen Paletten. Mit einem lokalen Checkout von Next! v1.9.17 führt `python tests/next_integration.py ../next` zusätzlich dessen 39 Eingabe- und Fenstertests mit eingebautem Skycoat-Adapter aus. Dafür ergänzt der [Test](../tests/next_integration.py) das Next!-Testmodell um fehlende Frame-Methoden und ersetzt die Zeichenwarteschlange durch eine Layoutprüfung.

**Offene Abnahme in WoW Forever.** Die Maße stammen aus dem Quellcode und dem Next!-Testmodell. Pixelreferenzen aus Forever UI Studio und die Prüfung im Spiel stehen aus.

1. Ohne Next! nach `/reload` den Blizzard-Tracker und die übrigen HUD-Flächen prüfen. Mit Next! und `/skycoat test night snow heavy` bei UI-Skala 0,75 und 1,00 wiederholen.
2. Tracker verschieben, skalieren, in der Größe ändern, transparent schalten und schließen. Auf Deckung, Doppelbilder und freie Griffe achten.
3. Picker jeweils vor und erstmals im Kampf öffnen. Suchfeld, persönliche Liste, Gamepad, Seitenwechsel, Zielklick, Tastenkürzel, Escape und Schließen prüfen. Die Auflage muss sofort mit dem Fenster verschwinden.
4. Mit `/skycoat module next off`, `/skycoat module nextbar on` und `/skycoat module next on` die Belegung über `/skycoat status` prüfen. Nach `/reload` wiederholen, dann `/skycoat live`.

Die Bindung prüft die benannte Originalgrafik und ihre Maße bei einer Layoutänderung. Bei mehrdeutiger Zuständigkeit bleibt die Auflage ausgeblendet. Weder Bewegungen der Minimap-Buttons noch normale Änderungen am Porträtinhalt erfordern eine Profilauflösung. Mehrere Strukturänderungen im selben Spielbild teilen sich einen Aufruf des Treibers. Geometrie und Aussparungen der späteren Wettergrafik werden in der Grafikproduktion festgelegt. [Spielerrahmen](../Skycoat/ProfilePlayer.lua) · [Minimap](../Skycoat/ProfileMinimap.lua) · [XP-Leiste](../Skycoat/ProfileBindings.lua) · [Addon-Layouts](../Skycoat/ProfileSkins.lua)

### Unterkante des Zielrahmens

Für [Winter V01–V04 am normalen C60-Zielrahmen](art/TargetFrame-PortraitOn-C60/Winter/README.md) liegt das Wetter auf der Ebene des Containers. Darüber bleiben die nativen Inhalte und Statussymbole sichtbar. Der [Adapter](../Skycoat/ProfileTarget.lua) beobachtet Sichtbarkeit und Größenänderungen von `spellbar`, `totFrame` und dem Auracontainer. Ein leerer Auracontainer misst 1 × 1. Bei belegter oder unklarer Unterkante liefert das Profil über `targetFoot` eine Menge von Klassen mit dem Wert `"hide"`.

Der [Treiber](../Skycoat/ProfileDriver.lua) setzt die Maske nur für diese Ansicht. Er beendet die betroffenen Bewegungen und lässt das Wettermodell, laufende Animationen der Oberkante sowie andere Rahmen unverändert. Beim Freigeben der Kante fragt er die aktuelle Materialphase erneut ab. Verpasste Brüche werden dabei übersprungen. Einzelne Auren werden nie aufgezählt. Ein tatsächlicher Ziel- oder Layoutwechsel nutzt weiter die reguläre Profilprüfung außerhalb des Kampfes.

### Belegung der XP-Leiste

Leiste 2 (`MultiBarBottomLeft`) belegt links, Leiste 3 (`MultiBarBottomRight`) rechts. Bei einem Wechsel prüft Skycoat die WoW-Schalter 2 und 3 sowie die Sichtbarkeit der beiden Leisten. Eine vorübergehend ausgeblendete Leiste gibt ihre Hälfte frei. Die senkrechten Leisten 4 und 5 haben keinen Einfluss. Die gespeicherten Skycoat-Schalter für Aktionsleisten und XP bleiben unabhängig. Die Belegung gilt auch für ein per Addon registriertes XP-Profil. Der Anbieter liefert immer den vollständigen Anker und seine Maße. [XP-Bindung](../Skycoat/ProfileBindings.lua) · [Test aller vier Kombinationen](../tests/profile_xp_split.lua)

| Leiste 2 links | Leiste 3 rechts | XP-Fläche bei eingeschaltetem XP-Wetter | Layout-ID |
| --- | --- | --- | --- |
| aus | aus | volle Breite | Basis-ID |
| an | aus | rechte Hälfte | Basis-ID mit `-Right` |
| aus | an | linke Hälfte | Basis-ID mit `-Left` |
| an | an | XP-Wetter pausiert | keine Bindung |

Die ersten beiden Werte von `GetActionBarToggles()` entsprechen den WoW-Schaltern 2 und 3. Fehlt bei der Initialisierung ein Schalter, kann der vorhandene Rahmen über seine Sichtbarkeit Auskunft geben. Die Prüfung erfolgt bei Layout- und Sichtbarkeitsänderungen.

Solange die native XP-Leiste sichtbar ist, pausiert Skycoat die äußere Auflage der Hauptleiste. In [Immersive](art/Immersive.md) bleiben die Innenflächen der Tasten aktiv. In Subtle und Balanced bleibt Leiste 1 dabei frei. Das gilt in allen vier Varianten, auch bei ausgeschaltetem XP-Wetter. Verschwindet die XP-Leiste oder wechselt die Anzeige zu Ruf, erhält Leiste 1 wieder ihre Effekte. Leisten 2 und 3 tragen jeweils eine eigene Auflage, einzeln und gemeinsam. Die Seitenleisten und beide Verzierungen behalten ihre eigenen Paletten. Die [vier Studio-Ansichten](art/XP-Bar-Varianten/README.md) zeigen die Belegung. Der [Test des breiten Rahmens](../tests/profile_xp_forever.lua) prüft zusätzlich die Kontaktkante und den Wechsel im Kampf.

Beide Hälften haben eigene Paletten. Skycoat setzt ihre Zeichenfläche am jeweiligen Außenrand an und schützt die Naht zur belegten Hälfte. Beim Ausschalten einer Leiste kann die freie Hälfte sofort wieder Wetter tragen. Bei ausgeschaltetem XP-Wetter bleibt sie frei.

### Paletten für Aktionsleisten und Chat

Ein Grafikpaket registriert mit `SkycoatWeatherProfiles.RegisterActionBarPalette(layoutID, strips)` einmal die passenden Streifen für alle Leisten dieser Form. Jede reguläre Zeile enthält die Effektklasse `class` und einen Streifen `top`. Senkrechte Formen benötigen zusätzlich `left` und `right`. Jeder Streifen hat eine Dicke `depth` in Referenzeinheiten und die vorbereiteten Texturpfade `phases`. Eigene Taubilder (`thaw`) und die Bilddauer (`frameSeconds`) sind optional. Waagerecht läuft ein Streifen über die ganze Breite. Senkrecht schließt der Kopf über beiden Seitenstreifen ab. Die Knöpfe, ihre Texte und der Fuß bleiben frei. Das Profil verwendet die tatsächliche Ausrichtung, auch wenn Leiste 5 oder 6 im Editor gedreht wird. [Leistenprofile](../Skycoat/ProfileActionBars.lua) · [Beispiel mit sichtbaren Testtexturen](../tests/profile_actionbars.lua)

Die [Winterpalette der Aktionsleisten](art/ActionBar-Winter/README.md) verwendet `snowCover=true` auf alternativen horizontalen Zeilen der Klasse `snow`. Alle Leisten teilen die vorbereiteten Texturfolgen. Der Schlüssel der Leiste bestimmt die Auswahl aus `coverSeed` für die Lebensdauer der Auflage. Eine senkrechte Zeile mit drei gleichzeitig benötigten Teilflächen kann keine solche Alternative sein. `minEffect` gilt pro Zeile. `loop` am Streifen beschreibt ein natives FlipBook mit standardmäßig einem Atlas in `phases`. Es schließt `frameSeconds`, `thaw` und `fracture` aus.

Für [lose Schneeklumpen](art/ActionBar-Schneerutschen/README.md) erlaubt `flanks=true` eine zusätzliche Zeile mit genau zwei seitlichen FlipBooks (`left` und `right`, ohne `top`). Bei der waagerechten Hauptleiste nutzen sie den freien Rahmen. Bei den übrigen Formen liegen sie außen. Bei einer verkürzten letzten Reihe oder Spalte passt der Adapter die rechte Bahn an die tatsächlich belegte Kante an.

Mit `loop.byAmount=true` kann `phases` mehrere gleich große Atlanten mit identischem Zeitraster enthalten. Bei einer positiven Intensität bestimmt `ceil(Intensität × Anzahl)` die Stufe. Bei losen Rutschpartikeln gilt diese Stufe als Obergrenze für die aktuelle Auswahl. Das native FlipBook läuft beim Texturwechsel weiter. Der Effektregler bleibt für das Abspieltempo zuständig. Die Simulation bestimmt die Schneemenge und das aktuelle Wettersignal.

Für asymmetrische Motive begrenzt ein optionaler dritter Parameter die Registrierung auf einen Leistenschlüssel. Im [senkrechten Entwurf](art/ActionBar-Vertikal/README.md) registriert `RegisterActionBarPalette("Blizzard-ActionBar-Vertical", strips, "actionbar4")` nur die rechte Spalte. Die linke erhält mit `"actionbar5"` eigene Streifen. `nil` anstelle von `strips` entfernt nur die gewählte Zuordnung. Beide Spalten lesen dieselbe Schneemenge. Kopf und beide Seiten einer Spalte erscheinen gleichzeitig. Die schmalen Innenkanten sind in den Texturen vorbereitet. Das Zuschalten der Nachbarleiste erfordert weder eine Abstandsmessung im Abspielpfad noch einen Motivwechsel.

Mit `top.inset` liegt die Unterkante des Streifens um diesen Betrag unter dem oberen Anker. Die beiden waagerechten Vorlagen erlauben positive Werte. Der Rahmen lässt höchstens 5,5 UI-Einheiten zu, das nackte Raster 1,5. Bei einem Versatz zeichnet Skycoat auf der Ebene des Leistenhalters hinter den Button-Containern. Eine ungültige Zeile verwirft die gesamte neue Registrierung, das vorhandene Profil bleibt aktiv.

#### Raster der acht nativen Aktionsleisten

Die Tabelle zeigt **Spalten × Reihen** für die Einstellung `Horizontal`. Für `Vertical` liest man die beiden Zahlen vertauscht und stellt im Editor die Spaltenzahl ein. Ein Stern kennzeichnet die unvollständige letzte Reihe bzw. Spalte.

| Symbole | 1 | 2 | 3 | 4 |
| ---: | ---: | ---: | ---: | ---: |
| 6 | 6 × 1 | 3 × 2 | 2 × 3 | 2 × 3 |
| 7 | 7 × 1 | 4 × 2\* | 3 × 3\* | 2 × 4\* |
| 8 | 8 × 1 | 4 × 2 | 3 × 3\* | 2 × 4 |
| 9 | 9 × 1 | 5 × 2\* | 3 × 3 | 3 × 3 |
| 10 | 10 × 1 | 5 × 2 | 4 × 3\* | 3 × 4\* |
| 11 | 11 × 1 | 6 × 2\* | 4 × 3\* | 3 × 4\* |
| 12 | 12 × 1 | 6 × 2 | 4 × 3 | 3 × 4 |

Forever rundet die Symbolzahl je Reihe auf. Sechs Symbole mit vier eingestellten Reihen füllen daher bereits drei Reihen zu je zwei Symbolen. Die 56 Kombinationen aus Ausrichtung, Symbolzahl und Reihen- bzw. Spalteneinstellung ergeben mit neun Abständen (2–10) und 16 Größen (50–200 % in Zehnerschritten) 8.064 Einstellungen je Leiste. [Rastertest](../tests/profile_action_grids.lua)

Die Winterpalette gibt ihre Streifen mit `RegisterActionBarPalette(layoutID, strips, onlyKey, true)` für andere Raster derselben Ausrichtung und Rahmenart frei. Ein eigenes Profil für die exakte Layout-ID hat Vorrang. Die Endung `-<Spalten>x<Reihen>-P<Abstand>` beschreibt das physische Raster. Die ID `Blizzard-ActionBar-Horizontal-3x4-P2-N11` enthält zusätzlich die Belegung, weil elf und zwölf Symbole dieselben Außenmaße haben. Ohne passende Freigabe bleibt die Fläche leer.

Waagerechte Leisten wachsen von links unten. Eine kurze obere Reihe lässt eine zweite Auflage eine Reihe tiefer frei. Senkrechte Leisten wachsen von links oben. Die Außenkante springt unter der kurzen rechten Spalte nach links. Beide Teile einer Schneedecke behalten ihr Motiv beim Aufbau und Tauen. Die Hauptleiste mit durchgehendem Rahmen folgt dessen Außenkante. Die Vorbereitung läuft nur beim Layoutwechsel. Kurze Kanten verwenden Ausschnitte der vorhandenen Texturen für Schnee und Eis. Bewegte Streifen behalten ihre nativen FlipBooks.

Die Wetterebene der Leiste hängt an `UIParent` und folgt dem Leistenanker. Dadurch bleibt sie außerhalb von Blizzards Layoutberechnung. Nach dem Schließen des Editors prüft Skycoat auch quadratische Raster erneut. Im Kampf laufen passende Effekte weiter. Für `In Combat` und einen verfügbaren, noch leeren Zielrahmen bereitet Skycoat die Ebenen außerhalb des Kampfes vor. Ausgeblendete Ebenen haben keine aktiven Effekte. Beim Einblenden übernehmen sie den aktuellen Wetterzustand. [Kampftest](../tests/profile_action_combat.lua)

Auch die Wetterebenen der seitlichen Figuren und der XP-Leiste liegen unter `UIParent`. Bei geschützten Leisten beobachtet Skycoat Änderungen über Frame-Ereignisse. Im Kampf können bereits vorbereitete Ebenen ein- und ausgeblendet werden. Die Sichtbarkeit folgt `IsVisible()`, da Forever bei `IsShown()` auch die Einstellung für eine momentan ausgeblendete Leiste zurückgeben kann. Falls WoW eine gesperrte Aktion von Skycoat meldet, zeigt `/skycoat status` die Anzahl und den ersten und letzten gemeldeten Aufruf seit dem Laden an. [Test der geschützten Leisten](../tests/profile_action_lockdown.lua)

Chatpaletten werden mit `RegisterProfile` für `chat`, `chat2` bis `chat10` registriert. Eine Palette lässt sich auf mehreren Fenstern verwenden. Der Anker ist bei einem normalen Fenster von 430 × 120 Einheiten 16 × 121 groß. Die Auflage muss in den freien Teil der rechten Außenkante passen. Beim Binden prüft Skycoat den Abstand zu Tabs, Scrollleiste, Eingabe, Filterleiste des Kampflogs und Größenanfasser. Die [Winterpalette V01](art/ChatFrame1-RightRail/Winter/README.md) verwendet die Studio-Messung 16 × 171 bei einem 430 × 170 großen Fenster. Beide `-Typing`-Profile behalten Reif und Schnee einschließlich der Taustufen. Nur das fokussierte Fenster pausiert die Bewegung. Fehlt die passende Variante beim Tippen, ruht der Effekt. Nachrichten, Links und Eingabetext lösen keine Layoutabfrage aus. [Chatbindung](../Skycoat/ProfileChat.lua) · [Chat-Test](../tests/profile_chat.lua)

Das Hauptfenster erkennt Skycoat am Verweis `GENERAL_CHAT_DOCK.primary` auf `ChatFrame1`. Nur der aktive Reiter erhält Wetter. Eine eigene, mausinaktive Zeichenfläche unter `UIParent` folgt dem Nachrichtenrahmen, auch wenn WoW den übergeordneten Frame wechselt oder die Randtexturen ausblendet. Die Schneeauflage sitzt drei UI-Einheiten über der obersten Nachrichtenzeile. Im Kampflog kommt die Höhe der Filterleiste hinzu. Die Zeichenfläche liegt auf `LOW`, Stufe 0, hinter den Chat-Reitern und nimmt weder Klicks noch Mausradbewegungen an. Die rechte Kante beginnt bei (+3, −1) ab oben rechts gemäß [Originalmessung](art/ChatFrame1-RightRail/studio-export.json). [Test ohne Randtexturen](../tests/profile_chat_dock.lua)

Die Oberkante läuft unabhängig von der rechten Kante. Beim Tippen bleiben die ruhenden Auflagen erhalten. Die Unterkante bleibt immer frei. Liefert `MinimalScrollBar` keine Breite, prüft Skycoat beide Originalanker und hält die gesamte Scrollspalte frei. Bei abweichenden Ankern oder geschützten Koordinaten entfällt die Ausweichberechnung. `/skycoat status` zeigt für `ChatFrame1` das aktive Layout oder den Grund für die fehlende Bindung und die Zahl der sichtbaren Schichten an. [Test des angedockten Standardfensters](../tests/profile_chat_forever.lua)

**Ein neues Layout anbinden.** Ein Addon mit TOC-Abhängigkeit `Skycoat` verwendet die Funktionen von `SkycoatWeatherProfiles` mit Punktnotation. `RegisterTarget(key, resolver)` hinterlegt für einen stabilen Zielschlüssel eine Funktion, die Layout-ID, Elternframe, Ankerregion, Breite und Höhe in lokalen Einheiten des Elternframes zurückgibt. `RegisterProfile(key, layoutID, profile)` ordnet der Layout-ID eine unveränderliche Profiltabelle zu. Beide Registrierungen können in beliebiger Reihenfolge eintreffen. Der Anbieter ruft `Invalidate(key)` bei Austausch, Größen-, Sichtbarkeits- oder Layoutwechsel auf. Gewöhnliches Verschieben folgt dem relativen Anker. Ein neues Tabellenobjekt ersetzt das Profil, `nil` entfernt es. [Ausführbares Integrationsbeispiel](../tests/profile_driver.lua)

**Paletten erstellen.** Ein Profil enthält die Referenzmaße `width` und `height` sowie eine geordnete Liste `layers`. Jede Schicht benennt `class`, `point`, `relativePoint`, `x`, `y`, `width`, `height` und die Texturpfade `phases`. Bei Belägen stehen die Phasen in Reihenfolge zunehmender Masse. `thaw` kann eine eigene Reihe für die verbleibende Restmasse liefern. Ohne eigene Taureihe durchläuft der Belag beim Abbau die Wachstumsphasen rückwärts. Bei Bewegungsfolgen gibt `frameSeconds` die Dauer eines gemalten Bildes auf der Effektuhr an. Der Anker und die vorbereiteten Überhänge werden beim Binden skaliert. Bei einem Phasenwechsel wechselt nur die Textur. [Wiedergabe und Beispielprofile](../tests/profile_playback.lua)

**Partikel.** `RegisterParticleClass` koppelt vorab berechnete Partikelbahnen an Wetterkanäle und optional an eine Materialklasse. Mehrere Zielprofile teilen eine Auswertung. Einmalige Splitter können direkt im Fallclip liegen. [Ereignisse, Export und neue Partikelprofile](art/particles.md)

**Native Bewegungsfolgen.** Für eine wiederholte Atlasanimation enthält `phases` genau einen Texturpfad. `loop={columns=4, rows=8, frames=32, seconds=2.1}` spielt alle 32 Zellen als natives WoW-`FlipBook` mit einer Grunddauer von 2,1 Sekunden ab. Die Schicht verwendet dabei keine eigenen Felder für `frameSeconds`, `thaw`, `fall` oder `fracture`. Wetter und Klassen steuern die Sichtbarkeit. Der Treiber plant keine Lua-Bildwechsel für das FlipBook ein. Bei Effektgeschwindigkeit null pausiert die Gruppe. Startet die Schicht bereits pausiert, zeigt sie die erste Zelle. Beim Ausblenden stoppt die Gruppe. Eine optionale Tönung `tint={r,g,b}` mit Werten von 0 bis 1 gilt für die Auflage und ihr Fragment. [PlayerFrame-Winterpalette](art/PlayerFrame-Winter/README.md) · [Test](../tests/profile_player_winter.lua)

**Optionen.** Die [native Oberfläche](../Skycoat/Options.lua) ordnet die Schalter unter *Weather effects* nach Wetterart. Abhängige Partikel stehen bei ihrem Material, auch wenn ein Grafikpaket sie später registriert. Lose Schneepartikel setzen die Schneedecke voraus, Eissplitter zusätzlich zur Eisfranse den Materialbruch. Beim Abschalten bleiben die gespeicherten Einzelentscheidungen erhalten. Weitere Klassen ohne Materialbezug stehen unter *Additional effects*. Die Anordnung der Schalter ist unabhängig von der Registrierungsfolge im Renderer. [Tests für beide Ladereihenfolgen](../tests/options_layout.lua)

**Taktung und Messung.** Unter *Performance* lassen sich die vier Aktualisierungsgrenzen für `material`, `gentle`, `fast` und `flash` von 1 bis 60 Hz einstellen. Sie beginnen bei 10, 5, 15 und 33 Hz. Die beiden Prozentregler auf der Hauptseite steuern die Entwicklung der Ablagerungen und die Bewegung der Animationen. Weitere Klassen melden sich mit `RegisterClass({id=…, label=…, category=…, sample=…})` an. Die reine Modellfunktion `sample(state)` liefert eine Menge von 0 bis 1 und optional ein Taukennzeichen. Alle gebundenen Ziele einer Klasse teilen sich dieses Ergebnis. Ruhende Phasen brauchen keinen Animationstermin. [Scheduler](../Skycoat/ProfileDriver.lua) · [Klassen und Wetterkanäle](../Skycoat/ProfileClasses.lua)

Mit dem Benchmark-Addon erfasst `/skycoat benchmark detail 30` die Profilauflösungen, Modellabfragen, Wiedergabeaufrufe und tatsächlichen Texturzuweisungen getrennt. Der Detailbericht enthält auch die Zeit für Profilbindung und Wiedergabe. Die Spitzenzahl sichtbarer Regionen zählt die angezeigten Palettentexturen mit. Für einen Vergleich im Client müssen beide Messungen dieselbe Szene, sichtbare Effektstärke, UI-Skalierung und Laufzeit verwenden. Der Lua-Integrationstest verwendet Testgrafiken und zählt bei 5 Hz in zwei Sekunden zehn Regen-Updates, null zusätzliche Wiedergabeaufrufe für ruhenden Schnee und null Layoutabfragen im alleinigen Profilbetrieb. Die CPU-Abnahme mit freigegebenen Grafiken auf zwei UI-Skalierungen steht aus. [Treiber-Test](../tests/profile_driver.lua)

### Zufällige Bewegungsabläufe für Wetterpaletten

[ProfileMotion.lua](../Skycoat/ProfileMotion.lua) steuert die laufenden Wetteranimationen für [#24](https://github.com/simonjacknine/skycoat/issues/24). Die Palette legt sichere Bahnen, Kontaktflächen, passende Varianten und die Grunddauer fest. [ProfilePlayback.lua](../Skycoat/ProfilePlayback.lua) bindet jede wiederholte Spur automatisch an die gemeinsame Steuerung. Die mitgelieferten Ebenen beziehen ihre Vorgaben aus [Motion.lua](../Skycoat_Palettes/Motion.lua). Ein eigener Block `motion` legt das Verhalten der Ebene oder des Streifens fest. Die [Anleitung für Wetterpaletten](art/Motion/README.md) beschreibt alle Felder, Varianten und den Export. Externe Profile ohne Vorgaben erhalten weiterhin die bisherige Zeitvariation.

- **Reproduzierbarkeit.** Jede Spur hat einen eigenen Zufallsstrom aus Szenen-Seed, UI-Schlüssel, Klasse, erstem Texturpfad und laufender Nummer bei identischen Spuren. Die Sortierung anderer Ebenen und die Reihenfolge der Rückrufe ändern die Auswahl nicht. Eine erneute Bindung übernimmt die Position der passenden Spuren des vorigen Layouts. Eine neue Simulation beginnt wieder beim Seed.
- **Zeitpunkt.** Bei Aktivierung und anschließend im nativen `OnLoop` werden die Parameter des nächsten Durchlaufs bestimmt. Ein Wechsel der Effektgeschwindigkeit multipliziert den aktuellen Faktor. Bei 0 % oder reduzierter Bewegung steht die Uhr. D01 wird dabei vollständig ausgeblendet. Die Simulationsgeschwindigkeit steuert weiterhin die Materialentwicklung. Für ältere `frameSeconds`-Folgen interpoliert die vorhandene Effektuhr zwischen zwei reproduzierbaren Zeitgrenzen. Es gibt keinen zusätzlichen Bildtimer.
- **Böen.** W01 (`wind`) und W02 (`snowdrift`) variieren Laufzeit, Deckkraft und Pausen je Fläche. Schwächeres Wetter erhöht die Wahrscheinlichkeit einer Pause. Bei voller Stärke sind es 14 %. Einzelne Spuren dürfen gleichzeitig laufen. W02 wählt aus mindestens drei Blättern und schließt das letzte sichtbare Motiv aus. Die Vorladung besitzt einen separaten Zufallsstrom. Bei einem fehlenden Blatt bleibt die Böe an der transparenten Naht aus.
- **Flanken.** S04 (`snowslide`) und D01 mit `loop.support="sand"` benötigen eine freie, im Profil vorbereitete Bahn und eine sichtbare, freiliegende Auflage auf demselben Ziel. Reiner Sandflug an der Oberkante bleibt unabhängig. Die Flanken beginnen bei 100 % Effektgeschwindigkeit mit 0,45 bis 1,80 Sekunden Vorlauf. Danach können sie einzelne Durchläufe auslassen. Bei mehreren passenden Dichtestufen schließt die Auswahl die vorige aus, sofern eine Alternative verfügbar ist. Die Varianten enthalten die unterschiedlichen Ansatzpunkte und Größen der Schneeklumpen. Der Renderer verschiebt keine Anker. Lose Partikel ändern weder die Materialmasse noch die Bruchpose. Ein tatsächlich herausgelöstes Stück benötigt weiterhin das zusammengehörige Fragment und Restbild aus `fracture`.
- **Sandabwurf.** Kontinuierlichen Wind und sporadisches Rieseln immer getrennt exportieren. Alle Abwurfstellen eines D01-Simses teilen sich eine Spur mit `loop.support="sand"`, `loop.gust=true` und sechs Motiven mit transparenten Enden. Zwei unterschiedlich starke Abwürfe nutzen jeweils denselben Kontakt. Der nächste Abwurf wählt einen anderen Kontakt. Auf jeden Abwurf folgt ein vollständiger, zeitlich variabler Ruhedurchlauf. Nur gezeigte Motive zählen für die Auswahl. Die Vorladung nutzt dieselbe Technik wie W02. [Wiedergabetest](../tests/profile_sand_spills.lua) und [Ladetest](../tests/profile_sand_residency.lua) prüfen Pausen der ganzen Spur, Motivwechsel und verzögerte Texturen bei weiterlaufendem Wind.
- **Durchgehende Effekte.** Regen, Nebel und Sandflug wechseln zwischen vorbereiteten Bildfolgen mit gleichem Raster, gleicher Richtung und passender Dichte. Auf zwei Regionen läuft eine gemeinsame native Uhr. Der Wasserfilm variiert die Abspieldauer. Bei Wasserabläufen dürfen nur Bahnen mit transparenten Enden pausieren. Eissplitter können zwischen den Freigaben ruhen. Beim allgemeinen Schneefall S01 bleiben Bahn, Menge und mittlere Fallgeschwindigkeit erhalten. Nach dem ersten Durchlauf weicht die nächste Zeitgrenze höchstens um 2 % einer Grunddauer vom Sollzeitpunkt ab. Die Abweichung summiert sich nicht. Blitze, einmalige Eiswindstöße und Bruchclips behalten ihre Auslöser. Die synchronen Vergleichskarten im Onboarding haben eine eigene Vorschauuhr.

**Offline prüfen.** [Ereignisfolgen](../tests/profile_motion_sequences.lua) vergleichen pro Spur 96 Durchläufe bei verschiedenen Seeds und Wetterstärken, mit Pausen und in umgekehrter Aufrufreihenfolge. [Neue Klassen](../tests/profile_motion_contract.lua) prüfen zusätzliche Spuren, erneute Bindung, fremde Bildfolgen und den langfristigen S01-Takt. [Materialprüfung](../tests/profile_slide_support.lua) deckt verdeckte, ausgeschaltete und zu dünne Auflagen ab. Der [Ladetest](../tests/profile_texture_lifecycle.lua) prüft verspätete Böen und Rutschblätter.

**Im Client offen.** Mit festem Seed bei UI-Skala 0,75 und 1,00 Schnee aufbauen, bei Kälte Wind zuschalten und beide Flanken mehrerer Leisten verfolgen. Danach dieselbe Prüfung mit Sandsturm ab leerer Auflage wiederholen. Auf die erste sichtbare Bewegung, Pausen, Zonenwechsel, Chat-Eingabe und freie Fallbahnen achten. Mit gleichem Seed und gleichem Wetterablauf wiederholen, dann den Seed wechseln. Auch reduzierte Bewegung und beide Geschwindigkeitsregler getrennt bei null prüfen.

### Texturwechsel ohne Ladelücken

Die [Wiedergabe](../Skycoat/ProfilePlayback.lua) wählt den Ladeweg beim Binden anhand der Ebenendaten. Eine neue Effektklasse erbt diesen Schutz ohne Eintrag in einer Klassenliste. Die Tabelle `materialSeconds` steuert die Dauer der Materialübergänge und die bestehende Restmengenregel beim Tauen.

**Gemeinsame Regel für alle Oberflächen.** Ein erfolgreiches `SetTexture` bestätigt nur die Zuweisung. Erst `IsObjectLoaded()` bestätigt die Ladebereitschaft. Die aktive Region behält ihr Bild, bis die neue Darstellung vollständig ist. Der Renderer tauscht die Rollen der Regionen und gibt das geladene Bild auf derselben Region frei. Beim ersten Laden bleibt die Ebene bis dahin unsichtbar. Ein Profilwechsel übernimmt keine alte Grafik auf einen anderen Anker.

| Ebenendaten | Verhalten |
|---|---|
| Eine Datei, auch ein einzelnes FlipBook | Die Region lädt ohne zweiten Platz. Die native Uhr startet mit dem ersten verfügbaren Bild. Bei Änderungen der Deckkraft während des Ladens gilt der jüngste Wert. |
| Mehrere Stufen, alternative Taubilder oder Kontaktformen | Eine zweite Region mit gleichem Anker und Ausschnitt lädt die nächste Stufe. Neue Anforderungen ersetzen überholte Ziele. Standard ist ein gemeinsamer Wechsel im selben Aufruf. Schnee überblendet in 520 ms, Eis in 400 bis 460 ms und der flache Wasserfilm in 320 ms. |
| Trockener und nasser Sand | Beide Anteile der nächsten Stufe wechseln zusammen. Die Deckkraft bereits vorhandener Körner bleibt erhalten. [Sand und Sandsturm](art/Sand/README.md) |
| `loop.byAmount` für Regen, Schneerutschen und Sandflug | Zwei FlipBooks teilen sich die Uhr. Blattwechsel und das Ein- oder Ausblenden einzelner Flankenbewegungen verwenden eine native Überblendung von 280 ms. Regen behält seinen individuellen Takt. Bei pausiertem Erststart bleiben beide Regionen auf die erste Zelle begrenzt. |
| `loop.gust` für Schneeböen | Die nächste Variante lädt einen Durchlauf im Voraus. Sie wechselt nur an der transparenten Naht. Bei Verspätung entfällt diese Böe. Fehlt das Blatt auch an der nächsten Naht, wird eine andere Variante vorbereitet. |
| `frameSeconds` für einzelne Bilddateien | Eine angeforderte Zelle darf fertigladen. Der nächste Abspieltakt wählt wieder nach der Effektuhr. Für regelmäßige Bewegungen ein natives FlipBook bevorzugen. |
| Blitz, `loop.once` und einzelner Fall ohne Rest | Sobald das Wetter die Impulse zulässt, fordert der Renderer die Blätter für Blitz und Eiswind verdeckt an. Wenn die Datei beim Auslöser fehlt, entfällt dieser Impuls. Ein neuer Auslöser kann die inzwischen geladene Datei verwenden. |
| `fracture` | Rest und Fragment starten gemeinsam. Fehlt eine Datei, bleibt die letzte vollständige Pose stehen. Nach Ablauf der Wartezeit startet dieselbe Anforderung keine neue Warteschleife. |

[ProfileTextures.lua](../Skycoat/ProfileTextures.lua) zählt die Texturzuweisungen und verwaltet einen gemeinsamen Timer für ausstehende Anforderungen. Er prüft alle 25 ms, höchstens 80-mal je Anforderung. Bereits geladene Dateien werden sofort freigegeben. Bei ruhender geladener Auflage gibt es keine laufenden Prüfungen. Abschalten, Abbau auf null und Neubindung verwerfen ausstehende Bilder. Auch die drei [Onboarding-Vorschauen](Skycoat-Onboarding.md) warten gemeinsam auf ihre Dateien. Ohne `IsObjectLoaded` oder `C_Timer.After` bleibt die bisherige direkte Wiedergabe als Kompatibilitätsweg erhalten. Für diesen Weg gibt es keine Zusage zur Ladebereitschaft.

**Prüfung für neue Paletten.** `python tests/run.py` führt den [palettenweiten Test](../tests/profile_palette_residency.lua) mit verzögerter und sofortiger Bereitstellung aus. Er liest die Registrierung des ausgelieferten Grafikpakets einschließlich Varianten, Leisten, kompakter Ebenen und Bruchstufen. [Neue Klassen und Lebensdauer](../tests/profile_texture_lifecycle.lua), [Schnee und Eis](../tests/profile_material_blend.lua) und [Sand](../tests/profile_sand_residency.lua) prüfen zusätzlich Abbruch, Pause, Ausfall und wiederverwendete Plätze.

**Offline-Befund für #23.** Im Vergleich zu `c63aa11` sank die Zahl der vorzeitig gestarteten oder freigegebenen Ebenen beim simulierten Erstladen von 572 auf 0 bei 775 isolierten Ebenendefinitionen. Beim Wechsel einer laufenden Ebene waren es 162 von 365 vor der Änderung und 0 danach. Für diesen Vergleich wird je mehrstufiger Ebene von 5 % auf 60 % gewechselt, bei Böen bis zum nächsten Schleifenende. Die nächste Datei gilt während des Wechsels als ungeladen. Gezählt werden Ebenen, auch wenn sie eine Datei teilen. Das sind keine gezählten Bildfehler im Spiel.

Im Client bei 0,75 und 1,00 zunächst mit frischer Sitzung auf einer leeren Oberfläche starten. Dieselbe Szene nach dem Abbau wiederholen. Auf Spielerrahmen, Ziel, Minimap, Leisten, Tracker und Chat den Aufbau einmal mit und einmal ohne bewegte Partikel ansehen. Wetterwechsel, 0 % Effektgeschwindigkeit, 0 % Simulation und das Aus- und Einschalten der Klasse getrennt prüfen. Zurück mit `/skycoat live`. Die Offline-Tests messen weder die Dateiladezeit in WoW noch das gerenderte Bild.

### Gemeinsames Wetter und Lebensdauer

Bei Tauwetter schmilzt das letzte Zehntel einer Auflage ohne weiteren Schneefall mit gleichbleibender Geschwindigkeit bis auf null. Die Schmelzrate hängt von der Oberflächentemperatur ab. Der letzte Wasserfilm trocknet ab, sobald der Nachschub versiegt. Beim Nachholen einer Ladepause zählt dafür die Zeit seit dem Verschwinden der letzten Auflage. Bei Frost kann das Wasser wieder gefrieren.

Der Renderer blendet die letzten 12,5 % einer tauenden Auflage und die letzten 25 % des flachen Wasserfilms in 16 Deckkraftstufen aus. Zwischen zwei Stufen laufen die vorhandenen nativen Überblendungen. Bei 0 % Effektgeschwindigkeit verschwindet auch ein pausiertes Bruchstück, sobald die Masse auf null fällt. Bei 0 % Simulationsgeschwindigkeit bleibt der Materialzustand erhalten. [Test der vollständigen Schmelze](../tests/profile_clear_thaw.lua)

Der Materialzustand enthält pro Wetterkanal eine Menge, die Oberflächentemperatur und die Wetterepisode. Das Live-Modell behält seine Ablagerungen bei Gebietswechsel, beim Betreten eines Innenraums und während einer Vorschau. Kälte baut Reif auf. Schnee und gefrorenes Wasser liefern beim Tauen den Eingang für die Taupalette. Regen hinterlässt einen eigenen Film. Wind, Sturm, Sand und Nebel verwenden getrennte Eingänge. Hitze und tropische Feuchtigkeit erzeugen keine eigenen Schichten. [Materialmodell](../Skycoat/ProfileWeather.lua) · [Test](../tests/profile_world.lua)

Bei jedem Login und nach `/reload` öffnet Skycoat die Spielwelt mit leeren Oberflächen. Erst beim ersten `PLAYER_ENTERING_WORLD` starten die Live-Simulation und die Animationsuhr bei null. Beläge, Bruchzeiten und ausstehende Berechnungen bleiben auf die aktuelle UI-Sitzung beschränkt. `SkycoatDB` enthält weiterhin die Einstellungen. Alte Daten aus `SkycoatSurface` werden ignoriert. [Test für Login, Reload und Instanzwechsel](../tests/surface_reload.lua)

Die Simulationszeit legt die Anzahl der tatsächlich ausgeführten Modellschritte fest. Die Effektuhr bestimmt den Zeitpunkt innerhalb der Bewegungspalette. Die Kategorie-Hz begrenzen, wie häufig Skycoat einen neuen Bildzustand setzt. Bei ausgeschalteter Simulation bleiben bereits laufende Bewegungen möglich. Bei Effektgeschwindigkeit null können Schnee und Reif weiter wachsen. Ohne registrierte Grafiken wartet der Treiber nach Abschluss ausstehender Klimaarbeit auf Ereignisse. Oberflächen teilen sich die Modellprobe ihrer Klasse. Eine ruhende Phase behält ihre Textur. Die Wetterebenen bleiben dauerhaft [passiv](../tests/passive_weather.lua). Mausbewegungen verändern den Belag in keiner Szene. [Reglertest in Zehnprozentschritten für Live und Vorschau](../tests/profile_cutover.lua) · [Unabhängige Uhren](../tests/independent_clocks.lua)

Ein Profil kann unter `variants` mehrere zusammengehörige Schichtsätze angeben. Zielschlüssel und Seed der laufenden Szene wählen beim Binden genau einen davon. `layers` enthält die gemeinsamen Schichten. `minEffect` schaltet eine Schicht ab der angegebenen Effektstufe (1–3) frei. Für einen fallenden Eiszapfen verwendet die Klasse `icicle` z. B. `fall={x=2,y=-24,seconds=.8,fadeSeconds=.2}`. Der Modellzustand meldet den Bruch. Eine wiederverwendete WoW-Animationsgruppe führt Versatz und Ausblenden entlang des vorgegebenen Wegs aus. [Varianten](../tests/profile_weather_variants.lua) · [Eiszapfen](../tests/profile_icicle.lua)

### Bruchpaletten für I04, I05 und S04

Eine bruchfähige Materialschicht trägt ein optionales Feld `fracture`. Alle Bilder liegen auf derselben transparenten Leinwand und verwenden den Anker der Schicht. `intact` ist der Pfad zur letzten intakten Wachstumsphase. Ein optionales `cracked` folgt ihr als letzte Phase von `phases`. Beim Abriss ersetzt `rest` das bisherige Bild, während `texture` das passende Fragment am selben Ursprung zeigt. Die beiden Bilder sollen an dieser Stelle zusammen die vorher sichtbare Kontur ergeben. `after` enthält die Anschlussbilder in der Reihenfolge von wenig bis viel verbleibendem Material. Bei Menge null verschwindet auch der Rest. [Vollständige Beispieldeklarationen](../tests/addons/Skycoat_FractureTest/Palette.lua)

`x` und `y` geben die Verschiebung des Fragments in Referenz-UI-Einheiten an, `seconds` die Flugdauer und `fadeSeconds` den letzten Flugabschnitt mit Ausblendung. Die WoW-Animationsgruppe übernimmt diese gerade Bahn beim Binden und behält sie für weitere Brüche. Die Palette deklariert sie nur für einen am Original geprüften freien Weg. Kreuzt die Bahn eine belegte XP-Hälfte, eine geschützte Chatfläche oder die Tastenfläche eines Aktionsleistenstreifens, bleibt nur der zulässige Grundbelag aktiv. Er kann auch bei ungültiger Bruchdeklaration weiter aufbauen und tauen. `/skycoat fractures off` schaltet die Übergänge aus. [Wiedergabe](../Skycoat/ProfilePlayback.lua) · [Layoutprüfung für Chatfenster](../Skycoat/ProfileChat.lua)

Eine bruchfähige Klasse liefert mit `sample(state)` die Werte `amount, thaw, serial, broken`. Die Seriennummer steigt einmal pro Bruch. Das Kennzeichen `broken` wählt die Anschlussbilder beim erneuten Einblenden innerhalb derselben Sitzung.

Bei trockener Kälte bildet sich zuerst Reif. Ab 12 % Reif wächst die Eiskante I03 bis zur vollen Ausprägung bei 77 %. Ab Effektstufe 2 wächst zusätzlich der lange Zapfen in zehn Stufen. Spielerrahmen, Zielrahmen und fester Minimapring teilen sich das Bruchereignis I04. Bei voller Länge bestimmen Seed und Bruchnummer einmalig eine Haltezeit von 6 bis 18 Simulationssekunden. `/skycoat fractures off` pausiert die Haltezeit. Wärme lässt den Zapfen abtauen. Ein Reload beendet seinen Zyklus. Nach einem Bruch wächst die Spitze aus dem Rest nach. Für eine trockene Probe aus dem Live-Modus zuerst `/skycoat test night clear` und dann `/skycoat climate Dun Morogh` eingeben. [Test für trockenen Frost](../tests/profile_dry_frost.lua)

I05 und S04 werden ab 75 % Belag bruchbereit. Eine Eisplatte löst sich beim Einsetzen der Tauphase, eine Schneelippe bei Wind- oder Sturmwetter ab Windstärke 0,4 auf der Modellskala von 0 bis 1. Bei S04 erlischt die Bruchbereitschaft unter 75 %. Nach dem Abriss speichern S04 und I05 die geringste verbliebene Menge. Bei erneutem Vollaufbau ist die Kante wieder geschlossen und bleibt bis zum Verbrauch der Auflage gegen einen zweiten Abriss gesperrt. [Modell](../Skycoat/ProfileClasses.lua) · [Integrationstest](../tests/profile_fractures.lua)

**Minimap S02/S04.** Der Ring und die obere Gebietsleiste verwenden dieselbe Reihenfolge von `snowCover`-Schichten und denselben optionalen `snowCoverSalt`. Der Renderer mischt den Ablagerungsseed für die Motivauswahl einmal zusätzlich. Damit sind bei jedem Paar beide Ergebnisse des Windwurfs möglich. Profile ohne diesen Wert behalten ihre bisherige Auswahl. Die Klasse `snow` reagiert über `splitControl` auf `snowlip`. Nur der Ring besitzt eine Bruchbahn. Seine Einträge in `fracture.stages` verweisen auf die zur sichtbaren Wachstumsstufe passende Restkontur. Die letzten drei Wachstumsstufen teilen sich ein fertiges Fragment und ein natives FlipBook. Der sechste Rückgabewert von `sample` steuert die drei vorbereiteten Bilder aus `fracture.rebuild` bei Neuschnee in der höchsten Wachstumsstufe. [Minimap-Master](art/Minimap-Standardring/Winter/README.md) · [Tests](../tests/profile_minimap_variants.lua)

**PlayerFrame I02/I05 und R03/R05.** Die Klasse `glaze` verwendet den Bruchschalter `iceplate` über `splitControl`. Dadurch kann I02 ohne Abriss abtauen. Der fünfte Rückgabewert von `sample` benennt bei S04 die Bruchmasse. Der optionale sechste Wert wählt bei I05 eine von drei Stufen aus `fracture.rebuild`. Der Treiber berücksichtigt die Stufe beim Vergleich ruhender Bilder. `steady` kann eine unveränderte, terminlose Pose bei unverändertem Wetter bestätigen. Schalter, neue Bindungen und laufende Animationen umgehen diesen Schnellpfad. `rainfilm` nutzt Regen- und Tauwasser. Die R05-Reihen folgen dem gewählten S02-Motiv und der verbliebenen S04-Kontur. [Master und Abnahme](art/PlayerFrame-Surface/README.md) · [Test](../tests/profile_player_surface.lua)

**Prüfung in WoW Forever.** Das optionale Addon `tests/addons/Skycoat_FractureTest` neben `Skycoat` installieren und für das native Spielerporträt aktivieren. Für den Test den PlayerFrame mit sichtbarem Porträt, normale Bewegung und 100 % Effekt- und Simulationsgeschwindigkeit verwenden. Eine zweite aktive Palette für dasselbe Layout vorübergehend deaktivieren.

1. Mit `/skycoat test night snow heavy` und `/skycoat temperature cold` warten, bis Eisplatte und Schneelippe ihre volle Kontur zeigen. Beim wachsenden Eiszapfen den Ablösepunkt beobachten.
2. Mit `/skycoat weather wind` die Schneelippe lösen. Danach mit `/skycoat weather clear` und `/skycoat temperature mild` das Abrutschen der Eisplatte auslösen. Ansatz, verbleibende Kante, Abbau und Bedienbarkeit des darunterliegenden Rahmens prüfen.
3. Bei UI-Skalierung 0,75 und 1,00 mit gleichem Seed und gleicher Szene wiederholen. Mit dem Benchmark-Addon je einen eigenen Lauf über eine ruhende Auflage und über den ausgelösten Bruch erfassen (`/skycoat benchmark detail 10`). Spitzenzeit, Texturzuweisungen und Layoutauflösungen getrennt protokollieren. Mit `/skycoat live` die Vorschau beenden.

Die Testgrafiken dienen der Funktionsprüfung. Produktionspaletten und visuelle Freigabe werden in [Issue #5](https://github.com/simonjacknine/skycoat/issues/5) geführt.

### Abnahme von Issue #7

| Prüfung | Stand |
| --- | --- |
| Registrierung, Größenwechsel, Skins, Sichtbarkeit, Kampf, UI-Eingaben und Reload | Im simulierten Lua-5.1-Client geprüft. Referenzgrafiken im Spiel auf Skalierung 0,75 und 1,00 prüfen. |
| Geometrie im Animationspfad, Minimap-Buttons, fehlende Paletten | Tests prüfen unveränderte Anker und ruhende Bindungen. Der Schneereplay zählt Geometrieaufrufe und UI-Schreibzugriffe getrennt. |
| Wetterwechsel, Innenraum, Tauwasser, Rückkehr zur Kälte, Eiszapfenbruch | Automatisierte Modell- und Wiedergabetests. Produktionsgrafiken im Spiel bei raschem Wechsel visuell abnehmen. |
| CPU und Spitzen bei vergleichbarer sichtbarer Belegung | Offline-A/B für die obere Schneekante abgeschlossen. Die Abnahme des vollständigen HUD und des 1–2-%-Ziels in der nativen WoW-Anzeige ist offen. |

Das Messprotokoll nennt Referenzcommit, Seed, sichtbare Schneemenge, getrennte Spitzen während des Übergangs und die Schritte für den Ingame-Vergleich. [Messprotokoll für 0.19.0](performance-0.19.0.md)

<details>
<summary>Historischer Entwurf und Messverfahren für den Konturrenderer bis 0.18.4</summary>

> **Historischer Abschnitt bis „Ingame messen“.** Die folgenden Phasen dokumentieren den abgelösten Konturpfad. Für aktuelle Erweiterungen gilt der [Profilvertrag](#vorbereitete-wetterprofile--issue-7). Die ausführbaren historischen Komponenten und der passende Checkout für die frühere Gesamtsuite stehen im Testarchiv. [Testarchiv](../tests/historical/README.md)

## Aktualisierungsklassen ab 0.18.2

| Klasse | Normale Frist | Beispiele |
| --- | --- | --- |
| `resting` | Bis zur nächsten relevanten Änderung | Ausgewachsener Eiszapfen, gefrorenes Becken, gesetzte Düne |
| `material` | 2 ms bei Simulation 100 % | Schneeaufbau, Frost, feuchte Oberflächen und Wachstum an der Tropfkante |
| `gentle` | 200 ms (5 Hz) | Nebel, Dampf, Luftwirbel und wechselndes Licht |
| `fast` | 1/15 s (rund 66,7 ms, 15 Hz) | Fallender Schnee und Eis, Regentropfen, gleitender Sand und Ringe |

Ein neuer Materialzustand kann nach 2 ms gezeichnet werden, sobald ein Spielbild zur Verfügung steht. Zwischen zwei Materialständen kann der Treiber bis zur nächsten fälligen Animation oder Modellaktualisierung schlafen.

Die Fristen gelten für sichtbare Bewegung. Eine Materialänderung oder neue Geometrie kann einen früheren Zeichenaufruf auslösen. Blitzanfang und Blitzende haben eigene Termine. Ein wachsender und ein fallender Eiszapfen können dieselbe Stelle belegen. Ihr Zustand bestimmt, welche Zeichenarbeit fällig ist. Die vollständige Zuordnung für Innenflächen und Außenkanten steht in der Familientabelle. [Zuordnung und Fristen](https://github.com/simonjacknine/skycoat/blob/488c1918755851f40168da9a1002f7dceb39935c/Skycoat/RenderCadence.lua)

Ein neues Kantenmodul registriert sich mit `A.registerEffect`, nennt seine Eingänge und setzt `cadence="gentle"` für eine feste Klasse. Bei wechselndem Zustand kann `cadence` eine Funktion sein, die aus Modellzustand, Geometrie und Optionen den Klassennamen liefert. Ein ruhendes Modul behält seine Texturen und wird bei einer Änderung seiner Eingänge erneut aufgerufen. Ein ausführbarer Test zeigt alle vier Zustände mit demselben Modul. [Beispiel](https://github.com/simonjacknine/skycoat/blob/a656028479320fd90991d432f812e94382e7dfe6/tests/module_cadence.lua)

Materialzeit steuert die Menge des Belags und die Häufigkeit seiner Aktualisierung. Effektzeit steuert die Bewegung bereits sichtbarer Teilchen. Ein auf 0 % gestellter Simulationsregler kann einen laufenden Fall beenden lassen. Die Landung bleibt dem ursprünglichen Becken zugeordnet, bis das Modell das Material wieder verbucht. Die 129 Sekunden lange Wetterreise verwendet eine dritte Uhr für die Kapitelwahl. [Reglermatrix](../tests/independent_clocks.lua) · [Wetterreise](../Skycoat/WeatherJourney.lua)

Seit 0.17.6 teilen sich Live-Wetter und Vorschauen die Materialsimulation und beide Zeichenpfade. Der Treiber ermittelt Licht und Wetter zentral. Sichtbare Module lesen denselben Zustand. Bei der Rückkehr eines zuvor ausgeblendeten Rahmens werden seine Kontur und sein aktueller Belag neu gebunden. [Messung für 0.17.6](wetter-performance-0.17.6.md)

Ein registriertes Kantenmodul benennt seine Eingänge in `channels` und seine Aktivierungsbedingungen in `activation`. Bei einer gemeinsamen Zeichnung ermittelt die Registry geänderte Kanäle einmal für alle Rahmen. Neu gebundene Module bekommen den vollständigen aktuellen Zustand. `context.phases` beschreibt den sichtbaren Verlauf von Material und Licht mit `inactive`, `building`, `stable` und `decaying`. Für diese Einordnung werden die globalen Mengen in Schritten von 1/1024 verglichen. Die Texturausgabe und die Simulation verwenden weiterhin ihre eigenen genauen Eingänge. Ein bewegter Effekt fordert über seinen nächsten Termin ein Update an. Ein statischer Effekt behält seine letzte Pose bis zur nächsten relevanten Änderung. Bei Innenflächen dienen die getrennten Eingänge für Licht, Ablagerungen und bewegte Partikel als Vorlage. [Registry](https://github.com/simonjacknine/skycoat/blob/488c1918755851f40168da9a1002f7dceb39935c/Skycoat/EffectRegistry.lua) · [Innenflächen](https://github.com/simonjacknine/skycoat/blob/488c1918755851f40168da9a1002f7dceb39935c/Skycoat/Surface.lua) · [Test für ausgeblendete Abonnenten](https://github.com/simonjacknine/skycoat/blob/a656028479320fd90991d432f812e94382e7dfe6/tests/weather_publication.lua)

Ziel ist eine modulare Effektpipeline mit begrenzten Kosten pro Frame. Neue Wetter- und UI-Effekte sollen Arbeit nur auf sichtbaren, betroffenen Rahmen auslösen. Materialübergänge, die rotierende Minimap und die Regeln für geschützte UI im Kampf bleiben Teil der Funktionsprüfung.

**Implementierungsstand.** Alle Außenkanten verwenden das gemeinsame modulare Lua-Schneefallmodul. Pro sichtbarer Kante verwaltet es die Flugphasen und Texturen. Der frühere Vergleich der Tracker-Renderer ist in den Messberichten dokumentiert. Aktuelle Builds werden über dieselbe Schneeszene in `/skybench` verglichen. [Schneefallmodul](https://github.com/simonjacknine/skycoat/blob/488c1918755851f40168da9a1002f7dceb39935c/Skycoat/EffectSnowfall.lua) · [Historischer Vergleich](schnee-performance-0.17.2.md)

**Simulationsgeschwindigkeit.** `/skycoat simulation <0-200>` steuert, wie oft das gemeinsame Materialmodell Schnee, Nässe, Windstärke und Abfluss fortschreibt. 100 % ist die bisherige Schrittfolge. Im Live-Betrieb sammelt der Treiber bei kleineren Werten Bruchteile eines Schritts. Bei einem Wetter- oder Zonenwechsel rechnet er die Restzeit mit den zuvor gültigen Eingaben ab. Neue Effekte verwenden für den Materialaufbau die Modellzeit und für frei fliegende Partikel die Flugphase `flow` bzw. `sandTravel`. Bei 0 % laufen diese Flugphasen mit der zuletzt berechneten Windstärke weiter. [Modell](../Skycoat/Model.lua) · [Treiber](../Skycoat/Skycoat.lua)

Im Lua-5.1-Test mit 60 Bildern/s und zehn Sekunden aktivem Schneefall ergab jede Erhöhung um zehn Prozentpunkte zehn zusätzliche Live-Modellaufrufe, von 0 bis 200. Der manuelle Regentest ergab unter denselben Bedingungen 0 bis 400 Aufrufe in Schritten von 20. Bei konstanten Wind- und Niederschlagswerten stimmten die gemessenen Texturpositionen von Flocken, Tropfen und Sandkörnern über alle 21 Stufen überein. Für einen Vergleich im Client baut der Benchmark **Visible snow** den Schnee zuerst bei 100 % Simulationsgeschwindigkeit auf und verwendet im Messfenster den gewählten Wert. [Messreihe](https://github.com/simonjacknine/skycoat/blob/a656028479320fd90991d432f812e94382e7dfe6/tests/simulation_speed.lua) · [Pausieren und Reload](https://github.com/simonjacknine/skycoat/blob/a656028479320fd90991d432f812e94382e7dfe6/tests/simulation_pause.lua)

| Offline-Prüfung | Ergebnis im Entwicklungsstand |
|---|---|
| Zehn Zielwechsel vor einem Frame in der Unitframe-Fixture | Eine UI-Suche und zwei Aufrufe der Kantenauflösung, einschließlich des vorbereiteten Zielrahmens. |
| Zehn Skalierungsmeldungen vor einem Frame | Eine gemeinsame UI-Suche. Die 17 Rahmen und die Vorbereitung des Zielrahmens verteilen sich auf mehrere Frames. Pro Frame beginnen höchstens zwei Auflösungen. Sobald die Uhr mindestens 0,65 ms meldet, wartet die nächste Auflösung auf das nächste Bild. |
| Texturen der beiden Blizzard-Innenflächen in der trockenen Mittagsszene | Zusammen 12 angelegte Bildtexturen nach sechs Sekunden. Die frühere Implementierung legte beim Binden 228 an. Masken sind getrennt gezählt. |
| 120 Sekunden Pause im Live-Pfad | Höchstens zwei äußere Nachholschritte pro Frame. Die Warteschlange bewahrt die ursprünglichen Wetterdaten bis zum Ende der laufenden UI-Sitzung. |

[Layoutbudget](https://github.com/simonjacknine/skycoat/blob/a656028479320fd90991d432f812e94382e7dfe6/tests/layout_budget.lua) · [Oberflächen](https://github.com/simonjacknine/skycoat/blob/a656028479320fd90991d432f812e94382e7dfe6/tests/surface.lua) · [Materialzeit](https://github.com/simonjacknine/skycoat/blob/a656028479320fd90991d432f812e94382e7dfe6/tests/live_catchup.lua)

## Ausgangslage

Im WoW-Client meldete die native Performance-Anzeige für Skycoat 5–30 %. WoW Forever 1.60.1 (Build 71309) berechnet den relativen Add-on-Wert als `Addonzeit / (Anwendungszeit − Zeit aller Add-ons + Addonzeit)`. Für die aktuelle Anzeige verwendet Blizzard die letzten 60 Profiler-Ticks. Für Vergleiche brauchen wir zusätzlich absolute Millisekunden und dieselbe Szene. [Blizzard-Implementierung][profiler] · [Definition der Profiler-Metriken][profiler-metrics]

Skycoat hat bereits einen gemeinsamen Treiber, wiederverwendete Texturen und Vergleiche vor Textur-Updates. Bei aktivem Wetter zeichnet der Treiber trotzdem alle sichtbaren Oberflächen und Rahmenkanten im selben Durchlauf. Ein Offline-Lauf mit dem simulierten Client zählte bei zehn Sekunden im Live-Pfad für Schnee rund 9.900 Positions- und 10.400 Größenänderungen. Bei klarem Wetter gab es im selben Aufbau keine Draw-Aufrufe, aber weiterhin Layout-Scans. Diese Zahlen sind Aufrufmengen und liefern noch keine Ingame-Zeit pro Teilbereich. [Treiber](../Skycoat/Skycoat.lua) · [Kantenrenderer](https://github.com/simonjacknine/skycoat/blob/488c1918755851f40168da9a1002f7dceb39935c/Skycoat/Overhang.lua) · [Client-Fixture](../tests/client.lua)

## Zielarchitektur

| Baustein | Aufgabe | Auslöser und Begrenzung |
|---|---|---|
| UI-Adapter | Rahmen, Sichtbarkeit, Sperrzonen, Masken und Kantenpfade beschreiben. | Geometrie bei Layout- oder Adapteränderungen neu aufbauen. Langsamen Fallback für fremde UIs beibehalten, wenn Ereignisse fehlen. |
| Scheduler | Fällige Module zentral aufrufen und ungenutzte Module schlafen lassen. | Ein aktiver Treiber mit getrennten Fristen. Pro Frame feste Grenzen für Aufholschritte, Emissionen und sichtbare Regionen. |
| Materialsimulation | Schnee, Flüssigkeit, Eis, Wärme und Abfluss fortschreiben. | Aktive Routen mit festem Zeitschritt. 5–10 Hz als erster Messbereich. Langsame Zustände seltener fortschreiben und nach Ladepausen begrenzt aufholen. |
| Renderer | Geänderte Beläge anzeigen und kurzlebige Effekte aus Texturpools starten. | Statische Beläge bei geändertem Material oder Layout aktualisieren. Dekorative Animationen beim Spawn konfigurieren. |
| Interaktion | Kompassrotation und Kampfzustand behandeln. | Nur bei relevanter Eingabe oder aktivem Rahmen. Geometrieänderungen am geschützten UI außerhalb des Lockdowns verarbeiten. |

Ein Effektmodul beschreibt, welche Eingaben es braucht, wann es aktiv ist und welche Darstellung es erzeugt. Es übernimmt einen gemeinsam bereitgestellten Geometrie-Snapshot und meldet seinen nächsten Aktualisierungszeitpunkt. Der Scheduler gibt ihm ein Budget für Starts und aktive Texturen. Bei ausgeschöpftem Budget entfallen zuerst dekorative Spawns. Das Modell führt die Materialmasse weiter.

Zufallsvariation baut auf dem vorhandenen Seed auf. Aus Szenen-Seed, stabiler Modul- und Effekt-ID, zeitbasierter Emissionsnummer und Eigenschaft entsteht beim Spawn eine reproduzierbare Auswahl von Variante, Position und Dauer. Das Abschalten eines Moduls verschiebt dadurch die Zufallsfolge der anderen Module nicht. Tests mit gleichem Seed vergleichen 30, 60 und 144 FPS sowie einen absichtlich langen Frame. Bei einer verspäteten Aktualisierung bleiben Spawnzahl und Aufholarbeit begrenzt. [Seed-Funktionen](../Skycoat/Model.lua)

### WoW-Technik und Reihenfolge

1. **Schneefall in Lua** aus der gemeinsamen Modellphase zeichnen. Pro Kante bleiben Startstationen und Texturen über mehrere Zeichnungen verfügbar.
2. **Flipbooks und Sprite-Sheets** für Dampf, Spritzer und Wellen vergleichen. Sie können Lua-Aktualisierungen und gleichzeitig aktive Sprites sparen. Große transparente Flächen anhand der Framezeit prüfen.
3. **Vorberechnete Kantenpfade** für Kollisionen, Haften und Schmelzen verwenden. Geänderte Ergebnisse gezielt an den betroffenen Effekt weitergeben.

Die erste Vergleichsgröße ist die Reduktion der gemessenen Zeichenkosten im Schnee-Prototyp bei gleicher Dichte. 50 % weniger Zeit für den ausgewählten Zeichenpfad ist ein vorläufiges Ziel. Zusätzlich dürfen Framezeitspitzen und Kollisionsverhalten im Ingame-Vergleich nicht schlechter werden.

## Phase 2 · Umsetzung der Performance- und Modularchitektur

Der gemeinsame Treiber, das Materialmodell und die vorhandenen Texturpools bedienen beide Zeichenebenen. Eine Zeicheninstanz wird über `(Zielschlüssel, Zeichenebene, Effekt-ID)` identifiziert. `Surface` zeichnet Flocken innerhalb der maskierten Textur. `Overhang` verwendet das Lua-Schneefallmodul für Flocken an allen Außenkanten, auch an Kanten von Drittanbieter-UI. Beide Ebenen sind unabhängig sichtbar. [Innenfläche](https://github.com/simonjacknine/skycoat/blob/488c1918755851f40168da9a1002f7dceb39935c/Skycoat/Surface.lua) · [Kante](https://github.com/simonjacknine/skycoat/blob/488c1918755851f40168da9a1002f7dceb39935c/Skycoat/Overhang.lua)

### Befunde vor dem Umbau

| Beobachtung im aktuellen Code oder in der Lua-Fixture | Konsequenz für den Umbau |
|---|---|
| Außerhalb des Kampfes prüft `paint` die Rahmenmaße frühestens alle 0,20 s. Nach einer Bindung ist die nächste volle UI-Suche regulär nach 0,55 s fällig. Ein aktiver Wetterkanal kann `draw` für sämtliche aktiven Oberflächen und Kanten auslösen. | Layout, Material und Darstellung erhalten eigene Auslöser. Ein geänderter Schneeflug am Tracker weckt nur die dortigen Flocken. |
| Ein zusätzlich registrierter, stets leer antwortender Testadapter erhielt bei **einem** Aufruf von `A.inspectUI()` **17** Anfragen, eine für jeden Eintrag in `A.edgeKeys`. Das ergibt bei den drei vorhandenen Adaptern bereits 51 Inspektoraufrufe je Vollscan. | Adapter nach geladenem Add-on und unterstützten Zielschlüsseln auswählen. So hat ein weiteres, beim Spieler fehlendes UI-Add-on nach der Ladeprüfung keine laufenden Inspektionskosten. |
| `Overhang:draw` erhöht einen gemeinsamen Durchlaufzähler und versteckt am Ende alle in diesem Durchlauf unbenutzten Sprites. Die Kompassprüfung liest denselben Zähler. | Die Sichtbarkeitsverwaltung zuerst entkoppeln. Sonst kann ein einzelnes Regen-Update stehenden Schnee ausblenden oder eine sichtbare Flocke aus dem Treffertest entfernen. |

[Treiber](../Skycoat/Skycoat.lua) · [Adaptersuche](../Skycoat/UIAdapters.lua) · [Kantenrenderer](https://github.com/simonjacknine/skycoat/blob/488c1918755851f40168da9a1002f7dceb39935c/Skycoat/Overhang.lua).

### Vertrag für ein neues Effektmodul

Ein Modul wird beim Laden einmal im privaten Add-on-Namensraum registriert. Die Registry ordnet Materialkanäle und benötigte Geometrie den interessierten Effekten zu. Das folgende Beispiel zeigt die Deklaration für die äußeren Flocken im Tracker-Piloten.

```lua
A.registerEffect({
    id = "snowfall",
    salt = 3109,
    layer = "edge",
    clock = "flow",
    activation = { "fall" },
    channels = { "fall", "fallSeed", "wind", "windX" },
    requires = { "top" },
    isActive = Snowfall.isActive,
    update = Snowfall.update,
    release = Snowfall.release,
})
```

| Teil des Vertrags | Umsetzung |
|---|---|
| `isActive(state)` | `activation` nennt die Größen, die einen ruhenden Effekt wecken dürfen. Beim Wechsel von `fall` über die Sichtbarkeitsschwelle wird einmal für den Effekttyp entschieden, welche sichtbaren Ziele passen. Windänderungen betreffen nur bereits aktive Flocken. Erscheint während des Schneefalls ein neues Ziel, prüft die Registry dessen Kante. Nach Ende des Schneefalls dürfen vorhandene Flüge auslaufen. |
| `update(instance, context)` | Der Kontext enthält die gemeinsame Szenenuhr, lesbaren Materialzustand, Geometrie mit Versionsnummer, Änderungsgrund sowie Zugriff auf Pool und Restbudget. Die Instanz schreibt ausschließlich ihre eigenen Regionen und gibt den nächsten fälligen Zeitpunkt zurück. `nil` bedeutet, bis zu einer Änderung von Material, Layout, Option oder Eingabe zu schlafen. Sichtbare ruhende Regionen dürfen dabei bestehen bleiben. |
| `release(instance)` | Beim Abschalten, Verlust des Ziels oder Wechsel des Besitzers Frist streichen, Animationen stoppen, Regionen zurückgeben und Trefferflächen austragen. Mehrfache Freigabe ist zulässig. Eine verspätete Animationsrückmeldung darf eine inzwischen neu vergebene Region nicht freigeben. |
| Zufall und Zustand | Die bestehende `A.hash`/`A.unit`-Folge aus Episoden-Seed, `A.moduleSalts[key]`, festem Effekt-Salt und logischer Emissionsnummer ableiten. Die Nummer folgt der Szenenzeit und läuft auch bei ausgelassener Dekoration weiter. Poolgröße und Bildrate ändern die Materialbilanz nicht. Bei einem Adapterwechsel darf eine neue Kantenlänge die Reisedauer des Wassers ändern. Vorhandenes Wasser, Eis und Schnee gehören weiterhin zum selben logischen Ziel. |

**So kommt ein Kanteneffekt hinzu.** Die Effektdatei wird nach `EffectRegistry.lua` und vor dem Treiber in die `.toc` eingetragen. Im aktuellen Vertrag gilt `layer = "edge"`. Ein optionales `key = "tracker"` begrenzt die Ziele. Neue skalare Modellkanäle werden vor der Effektregistrierung mit `A.registerEffectChannel(name)` deklariert. Das Modul erhält den lesbaren Modellzustand und die Geometrie in `context.state` und `context.geometry`. Mit `instance:quad(index, layer, asset, x, y, nx, ny, width, height, alpha, red, green, blue)` fordert es eine geprüfte Region seiner eigenen Familie an. Eine endliche Rückgabefrist von `update` ist ein absoluter `GetTime()`-Wert. Ohne Frist bleibt die zuletzt gezeichnete Pose bis zur nächsten relevanten Änderung bestehen. Im Lockdown pausiert die generische Ausgabe. Die vorhandenen inneren Oberflächen und der native Kampf-Zielrahmen behalten ihre eigenen Renderer. [Registry](https://github.com/simonjacknine/skycoat/blob/488c1918755851f40168da9a1002f7dceb39935c/Skycoat/EffectRegistry.lua) · [Schneefall](https://github.com/simonjacknine/skycoat/blob/488c1918755851f40168da9a1002f7dceb39935c/Skycoat/EffectSnowfall.lua) · [Beispiel mit regulärer Aktivierung und Freigabe](https://github.com/simonjacknine/skycoat/blob/a656028479320fd90991d432f812e94382e7dfe6/tests/effect_registry.lua)

### Treiber, Texturen und WoW-Animationen

1. **Arbeit einreihen.** Wetterwechsel, Materialänderung, Layout und Qualität markieren die betroffenen Instanzen. Mehrere Meldungen vor dem nächsten Durchlauf werden je Ziel zusammengeführt. Der Treiber berechnet den gemeinsamen Materialzustand einmal je Simulationsschritt. Er bearbeitet dann fällige Instanzen in einer kompakten Liste. Bei nahen Fristen oder rotierendem Kompass bedient ein gemeinsamer `OnUpdate` die nötigen Prüfungen. Liegt nur eine entfernte Frist an, kann ein einzelner abbrechbarer `C_Timer.NewTimer` den Treiber wecken. Auch das nächste Lesen des Live-Wetters muss ihn wecken können. [Aktueller Treiber](../Skycoat/Skycoat.lua) · [Forever-Timer-API][timer]
2. **Kosten begrenzen.** Pro Effekt und Ziel die Zahl gleichzeitig aktiver Regionen deckeln, treiberweit zusätzlich die Gesamtzahl aktiver Regionen sowie die Starts pro Frame und pro Sekunde. Die Anfangswerte aus der gleich dichten Referenzszene ableiten. Bei Konkurrenz wechselnd mit einem anderen Ziel beginnen. Überfällige dekorative Starts nach einem langen Frame überspringen. Restmaterial und aktive Abflussrouten anhand der verstrichenen Zeit in begrenzten Schritten nachführen. Die Live-Simulation, die 20-Hz-Demonstrationen und die direkt auf einen Zeitpunkt springende Loop-Vorschau behalten ihre jeweiligen Zeitregeln. [Materialmodell](../Skycoat/Model.lua) · [Treiber](../Skycoat/Skycoat.lua)
3. **Texturen je Effekt verwalten.** Jede Instanz führt Buch über ihre aktiven Sprites. Bei der Migration zeichnet und räumt pro Familie genau ein Renderer auf. Treffertests und Kompass lesen denselben aktiven Bestand. Elterngebundene Pools und vorhandene Vergleiche vor `SetPoint`, `SetSize` und Alpha-Änderungen weiterverwenden. Kontext, Arbeitslisten und Animationen wiederverwenden, damit im laufenden Zeichenpfad keine kurzlebigen Tabellen und Rückruffunktionen je Partikel entstehen. Bei Rückgabe Animationen, Masken, UVs, Eckversatz, Farbe, Alpha und Trefferzuordnung zurücksetzen. Nach dem Aufwärmen darf die Wiederholung derselben Szene keine weiteren Texturen anlegen. [Oberflächenrenderer](https://github.com/simonjacknine/skycoat/blob/488c1918755851f40168da9a1002f7dceb39935c/Skycoat/Surface.lua) · [Kantenrenderer](https://github.com/simonjacknine/skycoat/blob/488c1918755851f40168da9a1002f7dceb39935c/Skycoat/Overhang.lua) · [Blizzards Texturpool mit Reset-Funktion][pool]
4. **Schneeflug aus der Modelluhr ableiten.** Seed und Station bestimmen Grafik und Flugparameter. Jeder Zeichenlauf übernimmt die aktuelle Phase und prüft das vollständige Viereck gegen die Geometrie. Bei reduzierter Bewegung behält die Kante die ruhige Pose und zeichnet sie bei relevanten Material- oder Geometrieänderungen erneut. [Schneefallmodul](https://github.com/simonjacknine/skycoat/blob/488c1918755851f40168da9a1002f7dceb39935c/Skycoat/EffectSnowfall.lua)

### Vertrag für externe UI-Adapter

Der [Modullader](../Skycoat/AddonModules.lua) prüft pro Addon-Ordner einmal `C_AddOns.IsAddOnLoaded` oder die globale Funktion `IsAddOnLoaded`. Bei noch ausstehender Initialisierung wartet er auf `ADDON_LOADED`. Mehrere Module können denselben Ordner abonnieren. Jede Registrierung läuft einmal. Der Treiber benötigt dafür weder weitere Addon-Namen noch eine regelmäßige Abfrage.

**Neue eigenständige Fenster** erhalten eine Adapterdatei in der Skycoat-TOC und eine Palettendatei in der Paletten-TOC. Beide verwenden den tatsächlichen Addon-Ordner. Das folgende Beispiel zeigt die Registrierung des Pickers in den beiden getrennten Dateien.

```lua
-- Skycoat/ProfileNext.lua
A.whenAddonLoaded("QuestTargets", function()
    A.registerBuiltinWeatherTarget("nextpicker", picker)
end)

-- Skycoat_Palettes/NextWeather.lua
SkycoatWeatherProfiles.WhenAddonLoaded("QuestTargets", function()
    palette.RegisterProfile("nextpicker", "QuestTargets-Picker-Header-268x31", {
        width=268, height=31, detached=true, layers=palette.fitSill(6,224),
    })
end)
```

- Für ein zusätzliches Fenster den Schlüssel einem Schalter über `A.edgeSettings` zuordnen oder einen eigenen Schalter definieren. Ein Resolver liefert Layout-ID, Besitzer, Anker, Breite und Höhe. Bei unbekannter Geometrie liefert er kein Ziel. Pro Schlüssel ist immer nur ein Resolver aktiv. Ein expliziter Anbieter behält Vorrang, auch wenn der eingebaute Adapter später lädt.
- **Ersetzungen von Blizzard-Flächen** laufen über [ProfileSkins.lua](../Skycoat/ProfileSkins.lua) und [ProfileSkinSurfaces.lua](../Skycoat/ProfileSkinSurfaces.lua). FlareUI benötigt sein geladenes Hauptaddon, DaylightUI zusätzlich das zur Fläche gehörige Untermodul. Ein zufällig vorhandener globaler Name genügt nicht. Bei unklarer oder mehrfacher Zuständigkeit bleibt die Fläche frei. Die ältere [Adapterregistrierung](../Skycoat/UIAdapters.lua) nutzt dieselbe Ladeprüfung und reserviert beanspruchte Schlüssel.
- Nur die betroffenen Flächen bei Erzeugung, Sichtbarkeitswechsel und Layoutänderungen neu prüfen. Im Kampf bereits vorbereitete Ebenen ein- oder ausblenden. Bei einem neuen Besitzer die bisherige Bindung aussetzen und nach `PLAYER_REGEN_ENABLED` prüfen. Keine geschützten Eingaben, Klickflächen, Attribute oder Tastenzuweisungen verändern.
- [Ladereihenfolge und Besitzwechsel](../tests/addon_modules.lua), [Tracker](../tests/next_adapter.lua), [Picker](../tests/next_picker.lua) und [Kompassleiste](../tests/next_bar.lua) sind Referenztests. Die [Medienprüfung](../dev/audit_weather_assets.py) aktiviert offline alle optionalen Module, damit ihre Grafiken im Inventar bleiben.

**EllesmereUI als späteres Beispiel.** In der untersuchten Version v10.0.7 werden unter anderem Tracker und Minimap als eigene Add-ons ausgeliefert. Der Tracker kann den Blizzard-Rahmen gestalten oder einen eigenen Rahmen samt separat verankerten Gegenstandsschaltflächen aufbauen. Außerdem meldet der Unlock-Modus sein Ende, bevor sämtliche Anker wiederhergestellt sind. Ein späterer Adapter muss deshalb die Zuständigkeit pro Modul prüfen, abgesetzte Bedienelemente als Hindernisse erfassen und das Layout nach einer Meldung im nächsten sicheren Durchlauf lesen. Eine EllesmereUI-Anbindung ist erst für eine spätere Phase vorgesehen. [Paketaufteilung][eui-pack] · [Tracker-Modi][eui-tracker] · [Separater Button-Layer][eui-items] · [Reihenfolge beim Schließen][eui-unlock]

### Reihenfolge und Abnahme

| Schritt | Änderung beim späteren Umbau | Prüfkriterium |
|---|---|---|
| 1. Referenz erfassen | Mit dem vorhandenen `/skycoat benchmark 60` klare Szene, Regen, Schnee und Sand auf demselben Layout messen. Zusätzlich eine Referenz mit allein aktiviertem Blizzard-Tracker erfassen. Den Lua-Anteil der Tracker-Flocken bereits im alten Zeichenpfad separat instrumentieren. | Je Szene Seed, Dichte, Optionen, sichtbare Ziele, Build, ms/s und längsten Frame festhalten. Referenz und Pilot müssen dieselbe Arbeit bei gleicher Bildratenbegrenzung messen. |
| 2. Layout absichern | Ereignisse bündeln, die Geometrieversion einschließlich der Sperrflächen bestimmen und zunächst einen vorhandenen Adapter umstellen. Alte und neue Auflösung mit derselben Fixture vergleichen. | Der mit Paketnamen registrierte, abwesende Testanbieter erhält nach der Ladeprüfung 0 statt 17 Anfragen je voller Layoutaktualisierung. Eine Meldungsserie hinterlässt höchstens einen ausstehenden Neuaufbau je betroffenem Ziel. Ein verschobener Nachbar sperrt seine neue Position auch bei dort abgeschaltetem Wetter und gibt die alte frei. |
| 3. Registry und Pool trennen | Die äußeren Flocken je Kante als Lua-Instanz mit eigenem Startbudget verwalten. | Ein Update eines zweiten Effekts lässt sichtbare Flocken und gültige Trefferflächen intakt. Das Ausblenden einer Kante gibt ihre Flocken frei. |
| 4. Builds im Spiel vergleichen | Dieselbe Schneeszene auf beiden Builds mit festem Seed aufnehmen. | Sichtbare Dichte, Bildzeiten und Skycoat-ms/s vergleichen. Masken und Kampf separat prüfen. |

Die schlanke Messung erfasst die äußersten Treiber- und Ereignisrückrufe. Im Detaillauf erscheinen zusätzlich inklusive Teilzeiten, Adapteraufrufe und tatsächliche Texturänderungen. Die Referenzläufe für historische Versionen müssen mit dem jeweiligen Build erfolgen. [Benchmark-Implementierung](../Skycoat_Benchmark/Profiler.lua)

Das 95. Perzentil der Client-Framezeit über alle im Messfenster beobachteten Frameintervalle erheben, auch wenn der Effekt schläft. Zähler und Zeitmessung ausschließlich während eines Laufs aktivieren. Vorher/Nachher nach Möglichkeit abwechselnd messen und den Median aus mindestens drei Läufen je Variante zusammen mit der Spannweite ausweisen. Sichtbare Flockenzahl bzw. Starts pro Sekunde mitprotokollieren, damit geringere Effektdichte den Vergleich nicht verfälscht.

Die vorhandenen Lua-Fixtures decken Anbieterwechsel, Kampf, Materialerhalt und Schneeverläufe ab. Ergänzende Regressionstests beim Umbau prüfen das Aufwachen ohne Vollscan, die getrennte Lebensdauer zweier Effekte sowie die Emissionsfolge bei verschiedenen Bildraten und erschöpftem Budget. Für diesen Architekturstand liegen Quellcodebefunde und Offline-Aufrufzahlen vor. Die Zeitersparnis und die Darstellungsqualität sind mit dem folgenden Ingame-Protokoll zu prüfen. [Adapter und Material](https://github.com/simonjacknine/skycoat/blob/a656028479320fd90991d432f812e94382e7dfe6/tests/adapter_material.lua) · [Schneezyklen](https://github.com/simonjacknine/skycoat/blob/a656028479320fd90991d432f812e94382e7dfe6/tests/snow_cycles.lua) · [Benchmark-Tests](../tests/benchmark.lua)

## Phase 3

### Ist die Architektur bereit zur Entwicklung?

Die folgenden Fragen dokumentieren die Entscheidungen der Entwurfsprüfung. Die Darstellung auf geschützter UI und die Gesamtzeit im realen Client bleiben Teil der Freigabe.

Die folgenden Referenzversuche liefen vor dem Umbau auf Basis von Skycoat 0.17.1. Die Lua-5.1-Client-Fixture lud die Module aus der `.toc`. Gezählt wurden Aufrufe und Regionen in der Simulation.

| Prüffrage | Ergebnis | Entscheidung |
|---|---|---|
| Fasst Skycoat mehrere Layoutmeldungen bereits zusammen? | Zehn `PLAYER_TARGET_CHANGED` vor dem nächsten Frame lösten außerhalb des Kampfes **10 UI-Suchen und 180 Aufrufe von `resolveEdges`** aus, jeweils für 17 Schlüssel und den vorbereiteten Zielrahmen. Zehn `UI_SCALE_CHANGED` ergaben vor dem nächsten Frame 0 Suchen, danach 1. | Den verzögerten Pfad auch für Zielwechsel verwenden. Die alte Zielzeichnung beim Wechsel sofort ungültig machen. Im Kampf nur den bereits sicher vorbereiteten Zielrahmen verwenden, die Geometrie nach dem Kampf neu lesen. |
| Reicht `A.sameEdges` als Cache-Schlüssel? | Zwei synthetische Geometrien mit identischen Segmenten und Rechtecken, aber unterschiedlicher Kreissperre, ergaben `sameEdges == true`. `A.edgeClear` erlaubte dieselbe Flocke nur in der ersten. | Vor Aktivierung des Caches alle Felder einbeziehen, die Ausgabe, Kollision oder Routen beeinflussen. |
| Sind Speicher- und Frame-Spitzen schon begrenzt? | Beim ersten Binden zählte die Fixture **114 gewöhnliche Texturen je Innenfläche** für Minimap und Tracker, zusätzlich zu den Masken. Ein simulierter Live-Zeitsprung von 120 s löste in einem Frame **80 positive Materialschritte** aus. | Sowohl die Anzahl neu angelegter Regionen als auch die Aufholarbeit pro Frame begrenzen. Aktuell sichtbare Partikel allein erklären keine dieser Spitzen. |
| Verwendet die Demo dieselbe Uhr wie der Live-Client? | Im manuellen Schneetest bewirkten 0,5 s Verzögerung zehn Modellschritte. Bei 2,5 s pausierte die Demo und führte null Schritte aus. Der Fünf-Sekunden-Loop kann direkt auf seine aktuelle Phase springen. | Die bestehende Zeitsemantik pro Modus im Test festhalten. |

[Fixture und Ereignisse](../tests/client.lua) · [Treiber und Zeitregeln](../Skycoat/Skycoat.lua) · [Geometrievergleich und Kollisionsprüfung](https://github.com/simonjacknine/skycoat/blob/488c1918755851f40168da9a1002f7dceb39935c/Skycoat/EdgeLayout.lua) · [Texturanlage](https://github.com/simonjacknine/skycoat/blob/488c1918755851f40168da9a1002f7dceb39935c/Skycoat/Surface.lua) · [Loop-Sampling](../Skycoat/Model.lua)

### Was muss der Treiber in WoW und Lua 5.1 garantieren?

- **Ein Weckzeitpunkt je Treiber.** Fristen gelten als absolute Sekunden der WoW-Laufzeituhr (`GetTime()`). Materialphase und Wiedergabezeit stehen separat im Kontext. `nil` erlaubt Schlafen. Eine bereits abgelaufene Frist kommt frühestens im nächsten Frame wieder an die Reihe. Bei einer früheren Meldung den ausstehenden Timer ersetzen. Beim Abschalten, Szenenwechsel oder Verlassen der Welt seine Generation ungültig machen. Ein alter Rückruf darf den neuen Lauf nicht wecken. Wenn `NewTimer` fehlt, prüft derselbe Frame die nächste Frist. Die Kompassprüfung läuft bei der betroffenen rotierenden Karte. [Timer-API][timer]
- **Arbeit auf mehrere Frames verteilen.** Pro Durchlauf zuerst ungültige Treffer und Zeichnungen sperren, dann Layout, Material und fällige Zeichnung bedienen. Meldungen je Ziel zusammenfassen. Während des Durchlaufs eingehende Meldungen bleiben in einem zweiten wiederverwendbaren Puffer. Nach einem globalen Skalierungswechsel zunächst höchstens zwei vollständige Zielgeometrien je Frame neu aufbauen. Sichtbare Ziele zuerst bedienen. Noch ungeprüfte Flächen bleiben gesperrt. Für 17 Schlüssel genügen numerische Listen mit expliziter Länge und fester Reihenfolge. Eine beim Durchlauf freigegebene Instanz darf ihren Nachfolger nicht überspringen. Das Budget wird vor einer Texturanlage geprüft.
- **Modellzeit nachführen.** Zunächst höchstens zwei der bisherigen äußeren Nachholschritte je Frame ausführen. Verbleibende Schritte mit ursprünglicher Schrittweite und damals gültigen Wetterdaten in zeitlicher Reihenfolge weiterführen. Auch die inneren Schritte von `advanceRunoff` messen. Beim Ausloggen oder Neuladen der UI endet die Simulation einschließlich der noch offenen Schritte. [Live-Treiber](../Skycoat/Skycoat.lua) · [Nachholen während der Sitzung](../tests/live_catchup.lua) · [Neustart](../tests/surface_reload.lua)
- **Allokationen kontrollieren.** Die vorhandenen elterngebundenen Pools bei Bedarf erweitern. Ein Limit für insgesamt angelegte Texturen und Animationsgruppen gilt auch für gerade freie Objekte. Der erste Start einer Familie und die Rückkehr zur schon aufgewärmten Szene werden getrennt gemessen. In Blizzards Forever-Pool reserviert eine endliche `capacity` beim Anlegen den ganzen Vorrat durch `Acquire` und `ReleaseAll`. Ein großer Pool je Effekt und Rahmen würde die Arbeit auf den ersten Bindevorgang verlagern. [Pool-Reservierung im Client][pool-reserve]

### Kann man einen neuen Effekt oder UI-Adapter isoliert ergänzen?

**Kosten zusätzlicher Module.** Beim Laden zwei Indizes bilden, einen vom Materialkanal zu seinen Effekten und einen von der benötigten Zeichenebene zu den sichtbaren Zielen. Die Änderung eines Materialwerts wird einmal je Modellschritt ermittelt. Für die Darstellung kann sie mit dem zuletzt veröffentlichten Wert verglichen werden, damit auch viele kleine Änderungen sichtbar werden. `flow` ist eine abfragbare Uhr für fällige Instanzen. Er weckt keine schlafenden Effekte. Ein Skalierungstest registriert 100 inaktive Effektbeschreibungen. In der anschließenden klaren Szene müssen ihre `update`-Aufrufe und neu angelegten Regionen bei null bleiben.

**Effekte.** Die Registry prüft beim Laden ID, Salt, Zeichenebene, Kanäle und benötigte Funktionen. Schneefall benutzt pro Außenkante eine eigene Instanz mit bis zu zwölf Stationen. Die Kantenzeichnung ruft sie gemeinsam mit dem Kompasspfad auf. Die Flocken behalten dadurch dieselben Clipping- und Sichtbarkeitsregeln wie die übrigen Kanteneffekte.

**Schnee im Modellzeitmaß.** `s.flow` hängt im Live-Modell vom Wind ab und läuft im Loop periodisch. Lua ermittelt die sichtbare Phase daraus und prüft jede bewegte Flocke gegen die gemessene Geometrie. [Modelluhr](../Skycoat/Model.lua) · [Schneefall](https://github.com/simonjacknine/skycoat/blob/488c1918755851f40168da9a1002f7dceb39935c/Skycoat/EffectSnowfall.lua)

**UI-Adapter.** Alle geladenen Anbieter eines betroffenen Schlüssels prüfen, damit zwei Ansprüche auffallen. Nur sicher lesbare WoW-Werte vergleichen, als Tabellenschlüssel verwenden oder in Koordinaten umrechnen. Für die neue Geometrieversion neben Anker, Maßstab, Segmenten und Rechtecken auch Kreissperren (`disks`), Ausschnitt/Masken, freien Abstand eines Segments (`room`) sowie Rand- und Kapselform berücksichtigen. Ein Test ändert jeweils **nur ein Feld** und prüft das Ergebnis von Kollision, Treffer oder Abflussroute. Neue Geometrie und zugehörige Treffer gemeinsam veröffentlichen. Nach einem Anbieterfehler den Schlüssel beim nächsten relevanten Signal oder der langsamen Kontrollprüfung erneut inspizieren. Dauerhafte Hooks je Besitzer einmal anlegen und nach dem Abmelden inaktiv schalten. Der Vertrag lässt sich an FlareUI, DaylightUI und Next! prüfen. EllesmereUI bleibt ein späterer Anwendungsfall. [Wertprüfung](../Skycoat/Live.lua) · [Adapterkonflikte](https://github.com/simonjacknine/skycoat/blob/a656028479320fd90991d432f812e94382e7dfe6/tests/ui_adapters.lua) · [Abhängigkeiten der Routen](https://github.com/simonjacknine/skycoat/blob/488c1918755851f40168da9a1002f7dceb39935c/Skycoat/RunoffPaths.lua) · [Kampf und Edit Mode](https://github.com/simonjacknine/skycoat/blob/a656028479320fd90991d432f812e94382e7dfe6/tests/combat_layout.lua)

Bei einem verschobenen Fenster zuerst seine alten und neuen Hindernisrechtecke in derselben Bildschirmkoordinate erfassen, dann davon betroffene Ziele einreihen. Ein fertig berechneter Zielstand darf nur veröffentlicht werden, wenn seine Hindernisse noch dieselbe Version haben. Bei globalem Skalierungswechsel erst die Hindernisdaten erneuern. Damit zeichnet ein schon neu berechneter Nachbar nicht kurzzeitig über eine noch ausstehende Fremdfläche.

**Abfluss auf ausgeblendeten Rahmen.** `recordRunoffTimes` nimmt entdeckte Routen in eine gemeinsame Liste auf. Bei aktivem Abfluss durchläuft das Modell die bekannten Ziele. Die neue Verwaltung unterscheidet pro Modellzustand zwischen bekannter Route und tatsächlich nötigem Rechenschritt. Zufluss, Restwasser, Eis, Sand oder eine ausstehende Bewegung halten die Route aktiv. Eine ausgeglichene Route darf schlafen und wird durch neue Eingaben geweckt. Der Layoutwechsel ersetzt nur die Wegbeschreibung. Ein Test mit belasteter Route schaltet den Adapter aus und wieder ein und vergleicht Mengen und Fortschritt mit der Referenz. [Routenaktivierung und Materialzustand](https://github.com/simonjacknine/skycoat/blob/488c1918755851f40168da9a1002f7dceb39935c/Skycoat/Runoff.lua) · [Material auf Adaptern](https://github.com/simonjacknine/skycoat/blob/a656028479320fd90991d432f812e94382e7dfe6/tests/adapter_material.lua)

### Wann gilt die Performance als tragbar?

Die folgenden **vorgeschlagenen Budgets für das gesamte Add-on** werden ab dem ersten Piloten auf derselben dokumentierten Maschine bei 60 FPS Zielrate, gleicher Auflösung, UI-Skalierung und Effektstufe erfasst. Sie sind vorläufig, bis Referenzläufe im Client vorliegen. Die gemeldeten 5–30 % der WoW-Anzeige liefern dafür keine absolute Zeitbasis.

| Messgröße | Vorläufiges Freigabekriterium |
|---|---|
| Gesamte Skycoat-Laufzeit in einer klaren, ausgeglichenen Szene | Höchstens **3 ms/s**, entsprechend 0,05 ms je Frame bei tatsächlich 60 FPS. Nach dem Aufwärmen 0 Flocken-Updates, 0 Inspektionen abwesender Anbieter und 0 neue Texturen. |
| Gesamte Skycoat-Laufzeit in starkem, stetigem Wetter | Höchstens **12 ms/s**, entsprechend 0,20 ms je Frame bei tatsächlich 60 FPS. Schnee, Regen und Sand getrennt mit allen im Testlayout sichtbaren Zielen messen. Für den Vergleich am Tracker sichtbare Flockenzahl und Starts/s protokollieren. |
| Framezeit des gesamten Clients | Das p95 der Frameintervalle darf im Median der Wiederholungen höchstens **1 ms über der `/skycoat off`-Referenz** liegen. Maximum und Zahl der langen Frames daneben ausweisen. Streuen schon die Referenzläufe stärker als diese Toleranz, bleibt die Beurteilung offen. |
| Einzelne Spitzen und wachsende Pools | Wenn verfügbar, Differenzen der nativen `CountTimeOver1Ms`- und `CountTimeOver5Ms`-Zähler für Skycoat zwischen Anfang und Ende melden. Wiederkehrende Skycoat-Ticks über 5 ms im stationären Test vor Freigabe erklären und beseitigen. Nach identischer Wiederholung der aufgewärmten Szene darf die Zahl angelegter Regionen und Animationsgruppen nicht weiter wachsen. [Profiler-Metriken][profiler-metrics] |

**Messung und Entscheidung.** Zuerst eine schlanke Messung ohne Detail-Wrapper implementieren. Sie summiert die Laufzeit der jeweils äußersten Ereignis-, Timer- und Frame-Aufrufe genau einmal und teilt die Millisekunden durch die Messdauer in Sekunden. Ein unabhängiger Frame-Sampler sammelt vollständige Intervalle in einem vorab reservierten Histogramm, etwa mit 0,25-ms-Klassen und einem Überlaufzähler, auch wenn Skycoat schläft. Detaillierte Familien- und Setter-Zähler in einem zweiten Lauf erheben. Den heutigen Befehl und sein `report`-Verhalten beibehalten. Fehlende oder zurückgesetzte native Zähler als „nicht verfügbar“ melden. Beginnt ein Ladebildschirm, die Teilmessung als unterbrochen kennzeichnen. [Heutiger Benchmark](../Skycoat_Benchmark/Profiler.lua) · [Tests zum Messfenster](../tests/benchmark.lua)

Auf derselben Szene jeweils `off`, den Referenzbuild und den aktuellen Build vergleichen. Nach 30 s Aufwärmen mindestens drei abwechselnde Läufe zu je 60 s auswerten. Danach separat Kaltstart, zehn Zielwechsel, Edit Mode, Kampfbeginn und -ende sowie die rotierende Minimap prüfen. Bei 30 und 144 FPS sowie nach einem langen Frame die deterministische Emissionsfolge und die Eingabe vergleichen. Seed und Uhr lassen sich im manuellen Test fixieren. Im Live-Modus den aktuellen Materialzustand und das beobachtete Wetter protokollieren.

Überschreitet bereits die klare Szene ihr Budget, zuerst Weckvorgänge und Layoutaufbauten untersuchen. Liegt nur starkes Wetter darüber, die gemessene teuerste Effektfamilie oder Materialroute bearbeiten. Die Standardfreigabe setzt die absoluten Budgets und die korrekte Darstellung in allen Referenzszenen voraus.

## Ingame messen

**Sichtbarer Schnee.** Den Blizzard-Questtracker einblenden und in `/skybench` **Visible snow** wählen. Das Menü verwendet Seed 1729 und wärmt die Szene zehn Sekunden auf. Für die Funktionsprüfung im manuellen Test `/skycoat test 19:30 snow heavy` verwenden. Kampf, Edit Mode und einen bewegten Nachbarrahmen separat prüfen.


| Befehl | Wirkung |
|---|---|
| `/skycoat benchmark` | Misst 30 Sekunden lang Gesamtlaufzeit und Frameintervalle in der aktuellen Szene. |
| `/skycoat benchmark 60` | Misst 60 Sekunden. Ganze Zahlen von 5 bis 120 sind zulässig. |
| `/skycoat benchmark detail 60` | Erhebt zusätzlich Detailzeiten und Zähler. Ohne Sekundenangabe dauert der Lauf 30 Sekunden. |
| `/skycoat benchmark stop` | Beendet die Messung frühzeitig und zeigt die bis dahin erfassten Werte. |
| `/skycoat benchmark report` | Zeigt das letzte Ergebnis dieser Sitzung erneut. |

Die Messbefehle für die aktuelle Szene behalten Wetter und Modus bei. **Visible snow** in `/skybench` verwendet eine temporäre Simulation. Der Benchmark misst nur während eines Laufs und entfernt danach die temporären Messfunktionen. Beim Verlassen der Spielwelt endet die Messung mit einem Hinweis auf die Unterbrechung. Der Bericht steht im Chat und wird beim Reload verworfen.

Die Gesamtlaufzeit zählt die äußersten Frame-, Ereignis- und Timer-Aufrufe des Treibers sowie die Adapter-Layoutsignale jeweils einmal. Der Bericht weist Aufrufanzahl, Millisekunden pro Sekunde, Mittelwert und Maximum pro Aufruf aus. Ein eigener Sampler erfasst vollständige Frameintervalle auch bei `/skycoat off`. Er meldet das 95. Perzentil in 0,25-ms-Klassen, das längste Intervall und die Zahl der Intervalle über 33,33 ms. Intervalle über 250 ms zählen zum Überlauf. WoW-Ticks über 1 ms und 5 ms erscheinen als Differenz der nativen Zähler zwischen Anfang und Ende. Fehlende oder zurückgesetzte Zähler erscheinen als nicht verfügbar. Die Momentaufnahme am Ende zeigt zusätzlich den aktuellen Wert sowie Mittel und Spitze der gesamten Sitzung.

Der Detaillauf zählt Modellschritte, Profilauflösungen, Modellproben, Aktualisierungen der Wiedergabe und Texturzuweisungen. Die Detailzeiten sind **inklusiv**. Für die Laufzeit des gesamten Add-ons die Zeile `Skycoat total (outermost callbacks)` aus der schlanken Messung heranziehen. [Messcode](../Skycoat_Benchmark/Profiler.lua)

**Vergleichsablauf**

1. Gebiet, Kamera, UI-Skalierung, Add-ons, FPS-Limit und sichtbare Module konstant halten. Effektstufe, Bewegung und Simulationsgeschwindigkeit dokumentieren.
2. Für manuelle Tests den Seed setzen, etwa `/skycoat seed 1729`. Je Szene etwa 30 Sekunden aufwärmen, dann 60 Sekunden messen. Beispiele sind `/skycoat test 19:30 clear`, `/skycoat test 19:30 rain moderate`, `/skycoat test 19:30 snow heavy` und `/skycoat test day sandstorm heavy`. Für einen frischen manuellen Materialzustand zwischen Szenen erst `/skycoat live` wählen und dann den nächsten Test starten. Live-Messungen zusätzlich im tatsächlich gemeldeten Wetter durchführen. Bei Rückkehr aus einer Vorschau übernimmt der Live-Modus den während der Sitzung fortgeschriebenen Zustand.
3. Eine Referenz mit `/skycoat off` und demselben FPS-Limit messen. Danach `/skycoat on` verwenden. Je Szenario mindestens drei Durchläufe vergleichen. Detailzeiten und Zähler in einem eigenen Lauf mit `/skycoat benchmark detail 60` erheben. Wetter- oder Layoutwechsel, Kampf und längere Unterbrechungen als eigene Testfälle behandeln.
4. CPU-Zeilen und Framezeit gemeinsam bewerten. Der Lua-Timer misst verstrichene Zeit im Aufruf, einschließlich synchroner Client-Aufrufe und möglicher Messkosten. Asynchrone Grafikarbeit, UI-Overdraw und Kosten nativer Animationen lassen sich darüber allein nicht beziffern. Deshalb FPS und Framezeiten zusätzlich mit und ohne Instrumentierung vergleichen.

[profiler]: https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_AddOnList/AddonList.lua#L704
[profiler-metrics]: https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/AddOnProfilerConstantsDocumentation.lua#L26
[timer]: https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UITimerDocumentation.lua#L55
[pool]: https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_SharedXMLBase/Pools.lua#L740
[pool-reserve]: https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_SharedXMLBase/Pools.lua#L22
[addonload]: https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/AddOnsDocumentation.lua#L322
[lockdown]: https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua#L45
[eui-pack]: https://github.com/EllesmereGaming/EllesmereUI/blob/626f146ddad0f2453d8b655bbef2011e95588cdc/.pkgmeta#L7
[eui-tracker]: https://github.com/EllesmereGaming/EllesmereUI/blob/626f146ddad0f2453d8b655bbef2011e95588cdc/EllesmereUIQuestTracker/EllesmereUIQuestTracker.lua#L335
[eui-items]: https://github.com/EllesmereGaming/EllesmereUI/blob/626f146ddad0f2453d8b655bbef2011e95588cdc/EllesmereUIQuestTracker/EllesmereUIQuestTracker_Custom.lua#L2396
[eui-unlock]: https://github.com/EllesmereGaming/EllesmereUI/blob/626f146ddad0f2453d8b655bbef2011e95588cdc/EUI_UnlockMode_Session.lua#L1392

</details>
