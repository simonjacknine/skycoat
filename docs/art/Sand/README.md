# Sand und Sandsturm V01

Refs #5 · Testfassung für WoW Forever 16001 · Ingame-Abnahme offen

Die vier Konzepttafeln bestimmen Farbe, Form und Bewegung. Auf der Windseite steigt der helle Sand flach an, auf der Leeseite fällt er steil ab. Die niedrigste Lage setzt sich zuerst in den Vertiefungen auf der Oberseite ab. Im Chat sammelt sich Sand nur auf der oberen Kante hinter den Reitern. An der rechten Kante rieselt er herab. Das Nachrichtenfeld bleibt frei.

## Wo Sand liegen bleibt

Trockener und nasser Sand teilen sich dieselben tragenden Flächen. Die Unterseite bleibt frei. Für runde Rahmen und die Kronen der Greifen und Wyvern begrenzt `reposeDegrees` die lokale Neigung auf 34° zur Waagerechten. Der Wert ist eine gestalterische Näherung für losen Sand. Die Auflage verjüngt sich vor dem Übergang zur steilen Flanke.

Beim Export berechnet [sand_gravity.mjs](../../../dev/sand_gravity.mjs) die Kornbahnen. Auf einer Rundung (`rolls`) gleiten die Körner mit Reibung abwärts. Sobald die Normalkraft null wird, verlassen sie den Rahmen tangential. An den übrigen Kanten folgen sie absteigenden Wegpunkten (`slides`) bis zum letzten Kontakt. Danach nimmt ihre Fallgeschwindigkeit zu. Die Parameter für den visuellen Maßstab sind 375 UI-Einheiten/s² und ein Gleitreibungskoeffizient von 0,36. Im Spiel übernimmt der native FlipBook die Wiedergabe.

## Sandabwurf an Kanten und Rundungen

Die gemeinsamen D01-Blätter für Ost- und Westwind enthalten ausschließlich Sandflug. Spielerrahmen, Zielrahmen, Minimap, Kopfzeile der Minimap, Questtracker sowie die beiden Greifen und Wyvern verwenden je eine zusätzliche D01-Spur für den Abwurf. Alle Abwurfstellen eines solchen Profils teilen sich diese Spur. Nur bei sichtbarer, freiliegender Auflage ab P2 kann Sand herabrieseln. Auf eine kurze Freigabe folgt immer eine Pause für die ganze Spur. Bei voller Stärke und 100 % Effektgeschwindigkeit dauert sie etwa eine bis gut drei Sekunden. Schwächerer Sandflug verlängert sie. Wind und Auflage bleiben unabhängig davon sichtbar.

Die sechs Blätter `D01SpillA` bis `D01SpillF` beginnen und enden transparent. D, E und F zeigen leichtere Freigaben an den Kontakten von A, B und C. Die nächste Freigabe wechselt den Kontakt. Am Spielerrahmen zeigen sie den Übergang zwischen Porträt und Leisten, die rechte Außenkante oder den Porträtbogen. Bei Profilen mit zwei Bahnen verteilt das dritte Motiv eine kleine Menge auf beide Kontakte. [ProfileMotion](../../../Skycoat/Engine/ProfileMotion.lua) variiert Ort, Dauer und Deckkraft. Erst eine sichtbare Freigabe zählt für die Motivfolge. Bei geladenen Blättern sperrt die Auswahl die letzten drei gezeigten Motive. Fehlt das nächste Blatt, bleibt die Spur still. Der [Palettentest](../../../tests/assets/sand_assets.mjs) prüft Kornrate und transparente Enden, der [Wiedergabetest](../../../tests/engine/profile_sand_spills.lua) prüft die Pausen bei laufendem Wind.

## Fünf Ansichten derselben Auflage

Die Werte im [Master](master.json) sind Momentaufnahmen für den Vergleich. Im Spiel entwickeln sich Wind (blow) und Materialmenge (dust) unabhängig voneinander. Eine Böe kann deshalb sowohl vor der ersten Ablagerung als auch am Ende einer trockenen Phase auftreten.

| Schicht | 01 Feinstaub | 02 Sandflug | 03 Schwere Auflage | 04 Böe | 05 Wüstensturm |
|---|---|---|---|---|---|
| Masse / Wind | 0,11 / 0,23 | 0,48 / 0,53 | 0,70 / 0,70 | 0,16 / 1 | 1 / 1 |
| D02 trocken | P1 | P4 | P6 | P2 | P8 |
| D03 bei Feuchte | P1 | P4 | P6 | P2 | P8 |
| D01 Sandflug | Light | Medium | dicht | Gale | dicht |
| Versatz aller Ebenen in Pixeln | 0, 0 | 0, 0 | 0, 0 | 0, 0 | 0, 0 |

- **D02 und D03** verwenden dieselbe Kontur in acht Massenstufen. Zwischen 0 und 8 % Wasserfilm mischt die Klasse `sand` beide Zustände in acht Schritten. Die letzte Massenstufe verblasst in 32 Schritten entlang der Quadratwurzel der Restmenge. Bei Masse null sind beide Ebenen unsichtbar. Neu aufgelagerter Sand liegt über älterem Schnee. Erst neuer Schneezuwachs wechselt diese Reihenfolge. Auf nassem Boden, bei Regen, in Innenräumen und bei unbekannter oder sonstiger Wetterlage entsteht kein neuer Bodenstaub.
- **Windrichtung** Bei negativem `windX` spielt die native FlipBook-Gruppe die Flugtextur rückwärts ab. Das [Sandprofil](../../../Skycoat_Palettes/Blizzard/Sand.lua) aktiviert dafür `loop.reverseWest=true` auf allen 17 horizontalen Profilen. Die Richtung bleibt beim Ausklingen erhalten. Das Vorzeichen stammt aus dem Seed. Nur der Flug entlang der vorbereiteten Bahnen kehrt sich um. Fallbewegung, Rahmen und Schutzflächen bleiben unverändert.
- **D01** läuft in der Klasse `sandstorm` mit 16 Bildern je Motiv. Die reinen Fallbahnen `Rail`, `Flank` und `ShortFlank` haben 32 Bilder und keine D02- oder D03-Ebene. Die Luftdichte bestimmt Helligkeit und Textur bei den Grenzen ⅓ und ⅔. Bei starkem Wind und höchstens halber Auflage zeigt `Gale` dünnere Staubfahnen. Die Bewegung läuft beim Blattwechsel mit derselben Uhr weiter. Bei Windstille bleibt nur die Auflage sichtbar.
- **Seitliches Rieseln** verwendet auf `Rail`, `Flank` und `ShortFlank` die Markierung `loop.support="sand"`. Es beginnt frühestens ab P2 (mehr als ⅛ Masse) bei sichtbarer, freiliegender Auflage auf derselben Oberfläche. Eine alleinstehende Chatsäule ohne Sims bleibt ruhig. Jede Bahn wählt Laufzeit, Pause und ein Motiv bis zur aktuellen Dichtestufe über [ProfileMotion.lua](../../../Skycoat/Engine/ProfileMotion.lua). Die obere Luftströmung darf bereits vor der Ablagerung einsetzen.
- **Bruch** entfällt bei losem Sand. D01 enthält alle Körner. Im Spiel fallen keine Lua-Berechnungen pro Korn an. Das Entfernen der Auflage folgt dem Wettermodell.
- **Bedienung** Bei reduzierter Bewegung oder 0 % Effektgeschwindigkeit verschwindet D01 vollständig. So bleiben keine Körner in der Luft stehen. Das Simulationstempo steuert weiterhin die Materialentwicklung. Die aktive Chateingabe blendet den Flug nur in diesem Fenster aus. Am Ziel schützt eine belegte Fußzeile vor den überhängenden Flugbahnen.

## Stufenwechsel ohne Ladelücke (#23)

Auf Clients mit `IsObjectLoaded` und `C_Timer.After` reserviert der Renderer beim Binden zwei Paare für die trockene und nasse Auflage. Die bisherige Stufe bleibt sichtbar, bis alle benötigten Texturen der nächsten Stufe geladen sind. Dann wechselt das gesamte Paar im selben Aufruf. So bleibt die Deckkraft schon vorhandener Körner erhalten. Ein neuer Zustand ersetzt eine noch ausstehende Anforderung. Bei einem Ladefehler bleibt die letzte vollständige Auflage stehen.

Der Sandflug D01 hat eine eigene Übergangsanimation. Beim Blattwechsel, etwa von `Gale` zum dichten Schauer zwischen P4 und P5, überblendet der Client die beiden Blätter in 280 ms. Beide FlipBooks teilen sich eine Uhr. Eine Windwende kehrt ihre Richtung an der aktuellen Position um. Die Texturen bleiben geladen und eine laufende Überblendung läuft weiter. Beim Weststart hält das erste Motiv durch den Übergang von Zelle 0 auf 15 eine Zelle länger. Details und Prüfschritte stehen im [Größenvergleich](../../Palettenkomprimierung.md). Für ausstehende Dateien prüft ein gemeinsamer Timer alle 25 ms die Ladebereitschaft, höchstens 80 Mal pro Anforderung. Bei ruhender, geladener Auflage gibt es weder weitere Prüfungen noch Texturwechsel.

Der [Lua-Test](../../../tests/engine/profile_sand_residency.lua) simuliert verzögerte und bereits geladene Texturen auf Spielerrahmen, Minimap und Aktionsleisten. Er prüft auch den Abbau, die Feuchtemischung, überholte Ladeanforderungen und das Ausblenden beim Profilwechsel.

## Anker und Referenzen

Die Studio-Referenzen stammen aus Build 71346, die zusätzlichen XP-Aufnahmen aus 71427. Die Spalte Maß nennt die UI-Einheiten des Ankers. Das Feld `box` zählt ab TOPLEFT nach rechts und unten. `size` und `cell` sind Pixelmaße der statischen Ebene und eines Filmbildes. Mit `airHeight` erhält D01 über derselben Unterkante mehr Platz für den Sandflug.

| Oberfläche im Master | Layout und Anker | Maß und Schutz |
|---|---|---|
| Player | [UI-HUD-UnitFrame-Player-PortraitOn](../PlayerFrame-Winter/master.json) · PlayerFrameContainer.FrameTexture | 198 × 71, Porträt, Stufe, Name, Gesundheit und Ressource frei |
| Target | [UI-HUD-UnitFrame-Target-PortraitOn-C60](../TargetFrame-PortraitOn-C60/Winter/master.json) · TargetFrameContainer.FrameTexture | 194 × 68, eigene rechte Rundung, Auflage auf Scheitel und Oberkante |
| Ring, Header | [UI-HUD-Minimap-Frame und ui-hud-minimap-header-button](../Minimap-Standardring/Winter/master.json) · MinimapCompassTexture und ZoneTextButton.StateTexture | 253 × 253 und 152 × 23, Kartenscheibe, Nordmarkierung und Zonenname frei. Keine neuen Button-Effekte |
| Tracker | [UI-QuestTracker-Primary-Objective-Header und C60](../QuestTracker-PrimaryHeader-C60/Weather/README.md) · ObjectiveTrackerFrame.Header.Background | 300 × 40, Kontakt bei Y 7. Titel, Filter, Schalter und Folgezeilen frei. Keine geratenen Anker an dynamischen Untergruppen |
| Sill, Rail | [Blizzard-Chat-Docked und Undocked](../ChatFrame1-RightRail/reference.json) · [Oberkante](../ImmersiveChat/master.json) und rechte Rahmentextur | 439 × 32 und 16 × 171, an freie Kanten angepasst. Eigener Eingabefokus bei ChatFrame1 bis 10 |
| Main, Grid, GridB, ShortFlank | [UI-HUD-ActionBar-Frame-Horizontal und Blizzard-ActionBar-Horizontal](../ActionBar-Winter/master.json) · BorderArt und Zwölferreihen | 572 × 56 und 562 × 45, durchgehende Leisten mit unterschiedlichen Dünen auf den beiden Zusatzreihen und Rieseln an den Flanken |
| Head, Flank | [Blizzard-ActionBar-Vertical](../ActionBar-Vertikal/master.json) · MultiBarRight und MultiBarLeft | Technischer Entwurf am Raster 45 × 562. Kopf mit beiden Außenstreifen, links/rechts 2 und 4 Einheiten bzw. umgekehrt. Studio-Messung für 4 und 4 + 5 ausstehend |
| Left, Right, WyvernLeft, WyvernRight | [Gryphon](../ActionBar-Mit-XP/reference.json) und [Wyvern](../ActionBar-Horde-Wyvern/reference.json) · UI-HUD-ActionBar-{Gryphon,Wyvern}-{Left,Right}-C60 | 154 × 95, getrennte Kontaktlinien für die beiden Seiten und Fraktionen |
| XP, XPLeft, XPRight | [UI-HUD-ExperienceBar-Frame](../XP-Bar-Varianten/master.json) samt -Left und -Right · BarFrameTexture | Auflage 1020 × 13 bzw. 510 × 13, Sandflug 33,5 hoch. Jede Hälfte stammt aus demselben Vollbild. Bei beiden aktiven Zusatzreihen ruht die XP-Auflage |

## Produktion und Prüfung

Die D02- und D03-Konturen steigen ausgehend von der Auflagefläche an. Die Körnung verändert die Farbe innerhalb der Düne. Alle acht Höhenstufen nutzen dieselben stetigen Kurven mit weichem Übergang zwischen Luv und Lee. An steilen Abschnitten der Greifen, am Nordzeiger der Minimap und zwischen den XP-Hälften läuft die Auflage getrennt aus. Die Kantenglättung berücksichtigt die Texelhöhe jeder Fläche. D01 filtert jedes bewegte Korn vor dem Zeichnen mit einer Breite von 0,5 Texeln und blendet den fertigen Strom an geschützten Flächen aus. Die Berechnung findet vollständig beim Export statt.

Bei Sand und Sandsturm übernimmt D01 den gesamten Sandflug. W01 bleibt aus. Bei 0 % Intensität in Tanaris, Gadgetzan und Silithus erzeugt trockener Bodensand leichten Sandflug mit 20 % Stärke und höchstens D02 P1. Bei aktivem Sandsturm folgt D01 der gemeldeten Intensität. Der [Modelltest](../../../tests/climate/live_wind.lua) prüft die Schwellen, das Ausblenden in Innenräumen und die Trennung von Wind und Sand.

Die editierbaren Quellen bestehen aus dem [Master](master.json), den Paaren `Full.png` und `Mask.png` je Kontakt und den Windbahnen. Die Maske hält Anlagerungsverzögerung, Rinnen, Schatten und Deckkraft in RGBA. Die vollständige Auflage und alle Abbaustufen teilen sich den Ursprung. Ein normaler Export liest die PNGs. Nur `node dev/export_sand.mjs --fit` berechnet die Ebenen neu und überschreibt Bearbeitungen.

```sh
node dev/export_sand.mjs
node dev/export_motion.mjs sand
node --test tests/assets/sand_assets.mjs tests/assets/sand_motion_edges.mjs
python tests/run.py
node dev/previews/preview_sand.mjs /tmp/skycoat-sand
node dev/previews/preview_sand.mjs /tmp/skycoat-wechsel --transitions
```

Der Export schreibt [SandData.lua](../../../Skycoat_Palettes/Blizzard/SandData.lua) und [406 TGA-Dateien](../../../Skycoat_Palettes/Media/Sand). Die [Bindung](../../../Skycoat_Palettes/Blizzard/Sand.lua) verwendet an 17 tragenden Flächen je acht trockene und acht nasse Stufen sowie vier Flugtexturen für beide Windrichtungen zusammen. Neun dieser Profile haben je sechs zusätzliche Abwurfmotive. Die drei Seitenprofile besitzen je vier Dichtestufen. Der [Bewegungsexport](../Motion/README.md) ergänzt 264 komprimierte BLP-Blätter. Damit stehen je Dichte vier Flugvarianten bzw. sechs Varianten je Seitenbahn zur Verfügung. Der Offline-Test prüft die Auflageflächen, alle Filmzellen, die Fallrichtung in den Seitenanimationen und den pixelgleichen XP-Zuschnitt. Die Auswahl der Abwürfe läuft beim Start und an den nativen Schleifengrenzen. Die Ingame-Messung für CPU und GPU steht aus.

Für die Vorschau werden ImageMagick, FFmpeg, Noto (unter Windows Segoe UI und Georgia) und Python mit lupa.lua51 benötigt. Der Lua-Treiber setzt die Testzustände mit Seed 6257. Die 24 Sekunden lange Vorschau emuliert die native Uhr und zeigt die fünf Ansichten sowie Windstille bei voller Auflage je vier Sekunden. Der achtsekündige Detailfilm zeigt die rechte Chatkante, einen Greif und die Leistenkante. Vergleich und Film ersetzen das Studiogrün, der zweite Bogen zeigt alle 16 Materialstufen auf dem Original. Die Aufnahmen enthalten keine Karteninhalte, kein Zielporträt und keine Chatnachrichten.

Im Client bei 0,75 und 1,00 mit `/skycoat test day sandstorm heavy` bei 100 % Simulation aus leerem Zustand rund eine Minute laufen lassen. Alle acht Stufen auf Spielerrahmen, Minimap und Aktionsleisten vergleichen. Mit `/skycoat weather rain` den nassen Abbau und mit `/skycoat weather clear` das Trocknen prüfen. Den Aufbau mit bereits geladenen Texturen wiederholen. Für den Vergleich ohne Sandflug `/skycoat motion reduced` verwenden, danach `/skycoat motion normal`. Zusätzlich Zielauren, Chatlinks, Eingabefokus, Sonderleisten, XP-Wechsel und Innenräume kontrollieren. Mit `/skycoat live` zurückkehren. Die automatische Stärke verwendet den normierten Wetterwert des Clients. Für ungültige Messwerte greift die leichte Stufe.
