# Skycoat · Änderungen

## [Unveröffentlicht]

## [1.0.6] - 2027-01-02

### Wichtig

- **Ab FlareUI 7.4.11** starten die Wettereffekte in WoW Forever automatisch. Wenn du Skycoat manuell installierst, kopiere alle fünf Ordner aus der ZIP-Datei nach `Interface/AddOns`, einschließlich `Skycoat_FlareUI`.

### Neu

- In den Layouts **FlareUI**, **Forever** und **Modern** läuft Regen an den Porträträndern und Seiten der Spieler-, Ziel- und Fokusrahmen ab. Schnee und Eis folgen den Lebens- und Ressourcenleisten. Unter **Skycoat → Frames** kannst du einzelne Effekte anpassen.
- Im Profil **Immersive** bildet sich an allen vier Innenkanten der quadratischen Minimap Frost und über der Karte fällt Schnee. Bei rotierender runder Minimap bleiben die Effekte am festen Rand.
- Auf den FlareUI-Aktionsleisten 1–8 bedecken die Effekte mit **Bar Frame Art** die ganze Leiste. Ist nur **Always Show Buttons** aktiv, erhalten auch leere Tasten Effekte. Sind beide Optionen aus, bilden sich Ablagerungen nur auf belegten Plätzen.
- Überlappende Tasten schützen nur den Teil der Erfahrungsleiste, den sie verdecken. Wettereffekte folgen auch den sichtbaren Menü- und Taschentasten, selbst bei ausgeblendetem Rahmen.
- Die Effekte passen sich beim Einklappen der Questverfolgung an und folgen dem aktiven Chat-Tab. Während du tippst, pausieren die bewegten Effekte in diesem Chatfenster.

### Verbessert

- Skycoat Preview und Skycoat [FlareUI] zeigen in der AddOn-Liste jetzt das Skycoat-Symbol.
- Außerhalb des Kampfes zeigt `/skycoat doctor` den Texturstatus sichtbarer Effekte an. Fehlen Texturzuweisungen, empfiehlt die Diagnose, das vollständige Paket neu zu installieren.

### Behoben

- An der runden Minimap sammeln sich Regentropfen am Rand, lösen sich und fallen ab, ohne lange Fäden zu ziehen.
- Auf Spieler- und Zielrahmen zieht der Wind jetzt vor Porträts, Namen und Leisten vorbei.
- Im Profil **Immersive** folgen die Schneeflocken auf den Blizzard-Aktionsleisten jetzt den sichtbaren Plätzen, wenn sich die Belegung im Kampf ändert.

## [1.0.5] - 2026-12-31

### Neu

- Unter **Skycoat → Frames → Effects by frame** wählst du die Wettereffekte für jeden Rahmen einzeln. So kannst du den Nebel (**Fog**) auf nur einer Aktionsleiste ausblenden. Was du unter **Weather effects** deaktivierst, bleibt überall aus.
- Mit **Frame profile** stellst du die Detailstufe pro Rahmen auf **Subtle**, **Balanced** oder **Immersive**. Im Gamepad-Modus wählst du Rahmen und Profil über Schieberegler.
- Mit **Action bar profile** stellst du alle Aktionsleisten gemeinsam ein, auch die Gamepad-Leisten. Ein eigenes Profil für eine einzelne Leiste hat Vorrang. Die EP-Leiste bleibt unabhängig.
- **Reset this frame** setzt das Profil und die Effekte des ausgewählten Rahmens auf die übergeordneten Einstellungen zurück. Der Hauptschalter bleibt unverändert.

### Verbessert

- `/skycoat doctor target` zeigt jetzt, welches Profil für den Zielrahmen gilt, woher es stammt und ob eine Änderung aussteht.

### Behoben

- Bei Elitegegnern, seltenen Gegnern und Bossen folgen Schnee, Eis, Regen und Sand jetzt dem goldenen oder silbernen Drachen am Zielporträt. Das funktioniert auch beim Zielwechsel im Kampf und mit unterstützten Layouts von BetterBlizzFrames.
- In den BetterBlizzFrames-Layouts **No Portrait** und **Pixel Border** bleiben die Effekte auf den Leisten. Das kleine Symbol für den Rang des Ziels bleibt frei.

## [1.0.4] - 2026-12-30

### Wichtig

- Wenn du Skycoat manuell installierst, kopiere alle vier Ordner aus der ZIP-Datei nach `Interface/AddOns`.

### Verbessert

- Zwei neue Sub-Addons laden nur bei Bedarf. **Skycoat Preview** übernimmt Demos und Wettertests. **Skycoat [BetterBlizzFrames]** zeigt Wetter auf unterstützten Rahmen und der Classic-Minimap, wenn du BetterBlizzFrames nutzt.
- Mit der neuen Schnittstelle (API) können wir weitere UI-Addons schneller und sicherer anbinden. Bei Fehlern kann Skycoat die betroffene Anbindung einzeln abschalten.

## [1.0.3] - 2026-12-29

### Neu

- Wettereffekte folgen jetzt den eckigen und runden Tasten der nativen Gamepad-Aktionsleisten von WoW Forever und der kürzeren EP-Leiste. Unter **Skycoat → Frames** kannst du die Effekte für beide getrennt ausschalten.
- Auf der Classic-Minimap von BetterBlizzFrames erscheinen Wettereffekte am Ring und am Gebietsnamen darüber. Steht der Name unter der Karte, trägt nur der Ring Wettereffekte.

### Verbessert

- In der Gamepad-Oberfläche gibt es jetzt Regler für **Effect profile** und die vier Auswahlfelder unter **Demos**. Die Oberfläche für Maus und Tastatur behält die Dropdowns. Deine Auswahl bleibt beim Wechsel erhalten.
- Auf unterstützten Spieler- und Zielrahmen von BetterBlizzFrames rutschen Schnee und Sand von freien Kanten. **Immersive** ergänzt Reif und Schnee an den Innenkanten von Porträts und Leisten.
- Regen folgt den Konturen von Tasten und Leisten genauer. Am Zielrahmen von BetterBlizzFrames tropft kein Wasser von der Unterkante, wenn darunter Buffs oder Debuffs erscheinen.

### Behoben

- Wenn du in der Gamepad-Oberfläche **Manual test** mit der Maus auswählst und die Einstellungen schließt, kannst du anschließend wieder Gamepad-Tasten drücken, ohne dass Blizzard eine blockierte Aktion meldet.

## [1.0.2] - 2026-12-28

### Neu

- Skycoat erkennt BetterBlizzFrames automatisch und zeigt Wettereffekte auf unterstützten Spieler- und Zielrahmen. Unter **Skycoat → Frames** kannst du die Effekte für beide Rahmen einzeln ausschalten.
- Skycoat unterstützt die BBF-Layouts Classic, Classic HD, Forever, Retail und Pre-patch. Dazu gehören auch gespiegelte Zielrahmen und Porträts mit aktiviertem Big Debuffs.
- Die Effekte passen sich großen Lebensleisten (Big und XL), ausgeblendeten Manaleisten sowie No Portrait und Pixel Border an.
- Schnee, Eis, Regen und Sand folgen den Konturen der Drachen bei Elite, Rare und Rare Elite. Das gilt auch für die separaten Drachentexturen in Starter und Bodify.
- Beim Wechsel zwischen kompatiblen Zielen im Kampf bleiben die Effekte sichtbar. Muss Skycoat eine neue Rahmenform vermessen, pausieren die Effekte auf diesem Rahmen bis zum Kampfende.
- Mit `/skycoat bbf` kannst du außerhalb des Kampfes das erkannte Layout und die Maße für Spieler- und Zielrahmen getrennt prüfen.

## [1.0.1] - 2026-12-27

### Wichtig

- Die Wettereffekte für Target Tracker, Target Picker und Objective Bar von Next! entfallen. Die zugehörigen Schalter wurden aus Skycoat entfernt.

### Neu

- Auf den WoW-Aktionsleisten 1–8 folgen Schnee, Eis, Regen, Nässe und Sand den sichtbaren Buttons. Das gilt auch für leere Slots, die du eingeblendet lässt.
- Du kannst Regen und Schnee in ganzen Prozentwerten von 0 bis 100 % testen. Starte etwa mit `/skycoat test night snow 35%` und wechsle dann mit `/skycoat intensity 70%` die Stärke. `/skycoat status` zeigt den aktuellen Testwert.
- Das verschneite S kennzeichnet Skycoat auf der Minimap, in den Einstellungen und in der AddOn-Liste.

### Verbessert

- Regen und Schneefall reagieren feiner auf Änderungen der Intensität. Bei leichtem Schneefall fallen weniger Flocken und sie sinken langsamer.
- Auf der XP-Leiste erreichen die Effekte jetzt auch die Lücken zwischen den Buttons der Aktionsleisten 2 und 3. Das gilt selbst bei deaktivierten Aktionsleisteneffekten.

### Behoben

- Schnee und Sand laufen an den Rändern einzelner Buttons weich aus. Sandhäufchen behalten auch auf schmalen Buttons ihre Form.
- Schneefall, Wind und Sandböen ziehen über Lücken hinweg und enden nicht mehr an jedem Button.

## [1.0.0] - 2026-12-24

### Wichtig

- Entpacke die beiden Ordner `Skycoat` und `Skycoat_Palettes` direkt nach `Interface/AddOns`. Öffne **Einstellungen → AddOns → Skycoat**, klicke auf den Minimap-Button oder nutze `/skycoat options`.

### Neu

- Vergleiche beim ersten Start drei Profile im selben Schneefall und anschließend den Schneeaufbau bei 25 %, 100 % und 150 % Geschwindigkeit. Du kannst die Auswahl übernehmen, die Vorschau überspringen oder sie mit `/skycoat setup` wiederholen.
- **Subtle** hält die Effekte dezent. **Balanced** ist voreingestellt und ergänzt lockeren Schnee und längere Eiszapfen an den Kanten. Bei **Immersive** reichen Schnee, Frost und Wasser bis auf Porträts, Leisten, Aktionsbuttons, Menü und Taschenleiste.
- **Live** übernimmt Regen, Schnee und Sandstürme samt Stärke aus dem Spiel. Nach dem Einloggen oder `/reload` sind die Rahmen frei. Beim Gebietswechsel bleiben Ablagerungen erhalten.
- **Gebiet, Tageszeit und Innenräume** beeinflussen das Tauen. Im Warmen schmelzen Schnee und Eis vollständig. In eisigen Höhlen bleibt der Schnee liegen. Reif entsteht auch bei trockener Kälte.
- **Wind und Nebel** simuliert Skycoat. Ab 50 % Regen oder Schnee weht leichter Wind. Ab 80 % wird er bei Schnee mäßig und bei Regen stark. Je nach Gebiet zieht auch bei klarem Wetter Nebel auf.
- **Sand** weht in Tanaris, Gadgetzan und Silithus selbst an klaren Tagen über die Leisten. Im Sandsturm wachsen Dünen und Körner rieseln an den Seiten hinab. Regen wäscht den Sand weg. Die Sandverwehungen funktionieren auch bei ausgeschaltetem Wind.
- Wähle einzeln, ob Wetter auf **Spielerrahmen, Zielrahmen, XP-Leiste, Minimap, Questtracker und Chatfenstern** erscheint. Die **Aktionsleisten 1–8** schaltest du als Gruppe. Alle Bedienelemente bleiben anklickbar.
- Skycoat unterstützt waagerechte und senkrechte Leisten, Greifen und Wyvern sowie freie Abschnitte der XP-Leiste. Auch der Minimap-Ring, die Gebietsleiste darüber, unterstützte Buttons und die Kopfzeile des Questtrackers erhalten Effekte. Im Chat pausiert die Bewegung beim Tippen, auch in abgedockten Fenstern.
- Für **Next!** gibt es einen gemeinsamen Wetterschalter für Target Tracker, Target Picker und Objective Bar. Die Objective Bar lässt sich zusätzlich separat einstellen.
- **Schnee** – Schneefall, Schneedecke, lockerer Schnee an Kanten und Schneeverwehungen.
- **Eis** – Eis und Reif auf Rahmen und Porträts, Eisglasur, kurze Eiszapfen am Rand, Eissplitter sowie hängende und fallende Eiszapfen.
- **Material fractures** – Windböen können Schneeüberhänge abreißen, beim Tauen können sich Eisplatten lösen. Beide lassen sich einzeln abschalten. Sind alle Abbrüche aus, wachsen und tauen Eiszapfen weiterhin.
- **Wasser** – Regen, Regentropfen, Wasserfilm und Schmelzwasser.
- **Wind und Sturm** – Wind, leichter Eiswind, Nebel, Sturm und Blitze.
- **Sand** – Sandsturm und fliegender Sand lassen sich unabhängig von Sandablagerungen schalten.
- **Simulation speed** (0–200 %) steuert Aufbau, Schmelzen und Trocknen. **Effect speed** (0–300 %) steuert bewegte Effekte wie Flocken und Schneerutsche. Beide starten bei 100 %. Mit 0 % pausierst du jeweils nur diesen Teil.
- **Reduce motion** hält Animationen an und unterdrückt Blitze. Lichtblitze sind standardmäßig aus. Für simulierte Gewitter aktiviere **Allow lightning flashes** und **Weather effects → Lightning** bei normaler Bewegung und einer Effektgeschwindigkeit über 0 %.
- Mit **Enable frame weather** schaltest du das Wetter insgesamt ein oder aus. Den **Minimap-Button** kannst du unabhängig von den Karteneffekten verschieben oder ausblenden. Skycoat speichert deine Auswahl accountweit, auch die Unteroptionen ausgeschalteter Gruppen. Jede Einstellungsseite lässt sich einzeln zurücksetzen.
- **Neun Demos** – Weather journey, Extended weather study, Five-second loop, Weathered edges, Surface deposits, Snow to sunshine, Mountain to forge, Jungle and desert und Tanaris sandstorm. Nutze zufällige oder wiederholbare Abläufe, auch mit eigenem Startwert über `/skycoat seed 1729`.
- Im **Manual test** wählst du Tageszeit, Wetter und Stärke (leicht, mäßig oder stark). Probiere `/skycoat test night snow heavy`, danach `/skycoat weather clear`. Per Chat kannst du Uhrzeit, Gebiet, Temperatur und Luftfeuchtigkeit vorgeben. Die Luftfeuchtigkeit beeinflusst nur die Anzeige. Mit `/skycoat live` kehrst du zum Spielwetter zurück.
- **Wetter abfragen** – `/skycoat status` zeigt das aktuelle Wetter, `/skycoat climate` das Gebietsklima und `/skycoat measure` die gemessene und verwendete Stärke. Je Niederschlagsart kannst du eigene Referenzwerte für leicht, mäßig und stark speichern, zur Automatik wechseln oder die Werte zurücksetzen. Alle Befehle findest du unter `/skycoat help`.
- **Addon Gazette** ist optional. Öffne `/gazette` und abonniere Skycoat unter **Interface** für die **Daily News**.

## [0.19.0] - 2026-12-10

### Neu

- Skycoat wählt für jedes unterstützte UI-Element die zum Layout passende Wettergrafik aus.

### Wichtig

- Jedes Layout benötigt passende Grafiken. Installiere für die Wintereffekte Skycoat_Palettes zusammen mit Skycoat.

### Behoben

- Bei leichtem Schneefall bedeckt der Schnee eine freie Fläche nicht mehr so stark wie bei heftigem Schneefall.

## [0.18.4] - 2026-12-08

### Verbessert

- Die Effektstärke beeinflusst die Schneedichte. Flocken bleiben an unterschiedlichen Stellen liegen.

### Neu

- Ausgewachsene Eiskristalle können zerbrechen.

## [0.18.2] - 2026-12-08

### Neu

- Mit /skycoat simulation 50 wächst und schmilzt die Schneedecke halb so schnell. Die Animationen behalten ihr Tempo.

## [0.17.10] - 2026-12-08

### Verbessert

- Die Wetterdarstellung benötigt weniger Rechenaufwand. Mit dem optionalen Addon Skycoat_Benchmark kannst du ihn über /skybench messen.

## [0.17.1] - 2026-12-06

### Verbessert

- Wettereffekte bleiben im Kampf sichtbar.
- Schnee und Eis passen sich besser an Aktionsleisten, Minikarte, Einheitenfenster und Zielverfolgung an.

## [0.16.0] - 2026-12-06

### Neu

- Passe die Wettereffekte in den Einstellungen unter AddOns → Skycoat an.
