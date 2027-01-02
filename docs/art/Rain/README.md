# Regen, Nässe, Wind, Sturm und Blitz

[Vorher und nachher am Spielerrahmen (20 Sekunden)](https://raw.githubusercontent.com/simonjacknine/skycoat/f8fded920efa1f2073ef665b2a0fa828353debc6/docs/art/Rain/Regen-Vergleich.mp4) · [Bisherige Studiovorschau](https://raw.githubusercontent.com/simonjacknine/skycoat/f8fded920efa1f2073ef665b2a0fa828353debc6/docs/art/Rain/Skycoat-Wetter.webp) · [Blitz bei 8,55 Sekunden](Skycoat-Wetter.png)

Die Vorlagen vom 16. Dezember zeigen [Spielerrahmen](../concepts/skycoat_playerframe_rain_storm_concept.jpg), [Minimap](../concepts/skycoat_minimap_rain_storm_concept.jpg), [Questtracker](../concepts/skycoat_questtracker_rain_storm_concept.jpg) und [Aktionsleiste](../concepts/skycoat_actionbar_rain_storm_concept.jpg). Die JPGs bleiben als unveränderte Referenzen in der Dokumentation. Der Client lädt ausschließlich die vorbereiteten Effekttexturen.

Die Studiovorschau wechselt alle zwei Sekunden von leichtem Regen über Dauerregen und Starkregen zu Sturmböen und Gewitter. Dafür wurden die Lua-Anker, Texturpfade und Deckkraftwerte der Stufe Immersive mit simuliertem Wetter und nachgebildeter Animationszeit kombiniert. Die Studio-Minimap enthält nur den Rahmen und die Bedienelemente. Der Tracker nutzt den vermessenen Hauptkopf. Der darunterliegende Questtext bleibt frei. Die Sichtprüfung in WoW steht aus.

## Wasserfilm auf den Rahmen

Refs #5 und #64. [Die Materialvorlage](../../../dev/water_material.mjs) erzeugt aus derselben Kontur vier R03-Stufen. Auf waagerechten Kanten kann Wasser stehen bleiben. Auf runden und senkrechten Flächen zeichnet der ruhende Film nur die dunklere Benetzung und kurze Reflexe. Spieler, Ziel, Aktionsleisten, EXP-Leiste und BBF nutzen die jeweiligen vermessenen Kanten. Die beiden Schienen des Questtrackers und das Chatfenster haben getrennte Muster. Die vorhandenen unabhängigen Bahnen der Minimap und der Porträts bleiben erhalten.

Im [Master](master.json) benennt `feed` die R04-Quelle und den Ursprung der Schiene in deren UI-Koordinaten. Bei `shed: "side"` folgt eine Perle der Flanke, nimmt eine zweite auf und löst sich senkrecht. Bei `shed: "lip"` sammelt sich Wasser am unteren Rand des Porträts, der runden Minimap oder eines Bedienelements. An den neun Auslässen der Minimap zeigen jeweils sechs Varianten in 32 Bildern, wie der Tropfen wächst, abreißt und beschleunigt fällt. Die Grunddauer beträgt 1,48 Sekunden. Die seitlichen Bahnen und das Schmelzwasser bleiben unabhängig davon.

Für [Gamepad-Tasten](../ActionBar-Gamepad/README.md) beschreibt `rim` die Größe, den Einzug der Filmmitte, den Eckenradius, den Tropfenradius und die Fallhöhe in UI-Einheiten. Die sechs Werte in `release` sind Weglängen entlang der Kontur vom tiefsten Punkt aus. Positive Werte liegen rechts, negative links. `filmCell` und `cell` geben die Auflösungen für R03 und R04 auf derselben Fläche an. Alle acht Tasten haben einen Ablauf. Die oberen Tasten nutzen die kürzeren Bahnen `PadSquareUpper` und `PadRoundUpper`. Jede Variante durchläuft 32 Bilder vom transparenten Start über Flanke, Sammlung und Fall bis zum transparenten Ende. Die native Bewegungssteuerung variiert pro Taste Variante, Tempo und Pausen.

Für den Export aus dem Projektverzeichnis werden Node und für die komprimierten Bahnen ImageMagick 7 benötigt.

```sh
node dev/export_rain.mjs
node dev/export_rain.mjs --motion runoff
node dev/export_bbf_materials.mjs
node dev/export_bbf_elite.mjs
node dev/export_bbf_portraits.mjs
```

Zur Sichtprüfung im Client bei 0,75 und 1,00 mit `/skycoat test night rain heavy` beginnen. Den fallenden Regen separat ausblenden, die Ansätze der Tropfen bei beiden Fokusgrößen prüfen und mit `/skycoat test day clear` das Abtrocknen beobachten. Danach den Regen wieder aktivieren und mit `/skycoat live` zurückkehren. Die Abnahme in WoW steht aus.

## Unregelmäßiger Regen

Am Spielerrahmen fangen jetzt elf Stellen an der Unterkante Wasser auf. Zuvor wiederholten sich sieben Tropfen gemeinsam alle 2,5 Sekunden. Jede Stelle hat einen eigenen zeitlichen Versatz und ein eigenes Tempo. Auch am Porträtring laufen die Wasserbahnen unabhängig voneinander. Die Tropfen bleiben an den vorbereiteten Kanten, damit Namen, Zahlen und Symbole lesbar bleiben.

Im [Master](master.json) teilt `independent` die Bahnen von 13 Teilflächen in einzeln zugeschnittene Animationen. Mit `streams: 2` teilen sich auch Regen und Gischt an Spielerrahmen, Zielrahmen, Minimap und Questtracker auf zwei zeitlich unabhängige Gruppen auf. Schmale Leisten mit einem gemeinsamen Atlas behalten ihre Auftreffstellen und variieren das Tempo.

Für `loop.water` ermittelt die Wiedergabe das Tempo beim Start und jeweils am Ende eines Umlaufs aus Wetter-Seed, UI-Element und Bahn. Tropfenbahnen mit `loop.pulse` beginnen und enden transparent. Die Wahrscheinlichkeit einer Pause hängt von der Regenstärke ab und reicht im Standardprofil von 19 bis 53 Prozent. Die nativen Animationen bleiben für die Einzelbilder zuständig. Änderungen der Regenstärke und der Geschwindigkeitsregler starten die Folge nicht neu.

Der Vergleich zeigt eine Studiowiedergabe mit konstantem Regen. Für sechs Startwerte wurden zusätzlich jeweils 20 Sekunden bei 20 Bildern pro Sekunde ausgewertet. Die sichtbaren Alpha-Muster von `PlayerR04` stimmten im Abstand von 2,5 Sekunden zuvor in 2.100 von 2.100 Bildpaaren überein, danach in keinem. `tests/engine/profile_rain_rhythm.lua` prüft die zeitliche Entkopplung, Pausen, Skalierung und das Freigeben der Animationen.

## Gestaltung und Referenzen

Arbeitsstand zu #5 · native Layouts und Anker der vorhandenen Studio-Referenzen (Forever 71346). Jede Zeile in master.json gibt eine lokale Kontaktfläche in UI-Einheiten an. Ursprung links oben, X nach rechts, Y nach unten. Die Texturauflösung ist unabhängig von der UI-Skalierung. Die Entwicklung erfolgt einzeln in der Reihenfolge der Profile in der Matrix.

| Palette | Material und Bewegung |
|---|---|
| R01 · `rain` | Jede der 28 Auftreffflächen hat eigene Atlanten für leichten, mittleren und starken Regen mit je acht Bildern. Die Dichte wechselt ohne Neustart der Animation. Schräge Regenbahnen treffen die gemessene Kante. Nur waagerechte Auflagen zeigen einen Spritzring. Auf Bögen und Flanken läuft der Tropfen sofort nach unten. |
| R02 + R04 · `runoff` | An waagerechten Unterkanten wachsen Tropfen aus dem Wasserfilm. Der Hals verengt sich, der Tropfen reißt ab und beschleunigt. Geführte Tropfen laufen ab dem ersten Bild. Kurze Bahnen werden zwischen zwei Durchläufen vollständig durchsichtig. |
| R03 auf Auflagen | Waagerechte Metallstege zeigen einen Film mit Reflexen und einzelnen Perlen. Vier Stufen bilden Benetzung und Trocknung ab. |
| R03 auf Bögen und Flanken | Einzelne Tropfen laufen versetzt entlang der Kontur. Ihre Spur verjüngt sich. Die Deckkraft folgt der Restnässe in 32 Stufen. Die native Schleife läuft dabei ohne Neustart weiter. |
| W01 · `wind` | 12 Bahnen mit je 16 Bildern zeigen gebogene, weich auslaufende Windschlieren. Trockener Wind erzeugt keine Nässe. Im Regen bleibt der Nebel schwächer als im Sturm. Schnee und Sand behalten ihre eigenen Bewegungen. |
| W02 · `storm` | 28 Schauer mit je acht Bildern treiben Regen und Gischt seitlich über die Kanten. Bei voller Sturmstärke sinkt der Anteil des steil fallenden Regens auf 18 Prozent. Die abfließende Wassermenge bleibt gleich. |
| L03 · `lightning` | 17 lokale Entladungen an Metallkanten mit weißblauem Kern, Verästelungen und Reflexen. Eine Entladung umfasst acht Bilder in 0,45 Sekunden und endet transparent. Sie startet nur im Sturm bei aktivierter Option und laufender normaler Bewegung. |

Licht fällt von links oben ein. Durchsichtige Mitte, kühler Reflex, warmer Hintergrund bleibt sichtbar. Keine freistehenden weißen Pixel, keine Vollbildwand. Eisbruch ist hier nicht anwendbar. Die vorhandenen R05-Übergänge bleiben beim Schnee. Wind zieht im Vordergrund über Porträt, Name und Balken von Spieler und Ziel. Die Aussparungen für andere Materialien und für die übrigen UI-Elemente bleiben erhalten. Kein Element fängt Mausereignisse ab.

**PlayerFrame** · PlayerFrame-Winter/master.json, 198 × 71. Die waagerechten Stege und der Ablauf am Porträtring und an den senkrechten Streben nutzen getrennte R03-Ebenen. R01 und W02 treffen oben auf. R02 und R04 führen das Wasser weiter.

**Minimap** · Minimap-Standardring/Winter/master.json, Ringmitte 126,5 und Radius 103,8. Zwei getrennte Bögen lassen Nordspitze und Kartenkern frei. Eigene kurze Bahnen an der Zonenleiste und den drei Bedienelementen. Keine Aussparungen für Buttons im Ring.

**Zielrahmen** · TargetFrame-PortraitOn-C60/Winter/master.json, 194 × 68. Eigener rechter Bogen, Namensleiste bei 8,4 und Auslass bei 55,2. Bei Auren, Zauberbalken oder Ziel des Ziels sperrt die vorhandene Fußmaske den Ablauf.

**Quest-Tracker** · QuestTracker-PrimaryHeader-C60/reference.json, beide Kopfvarianten 300 × 40. Zwei R03-Schienen bleiben. R01 und W02 treffen nur die obere Schiene bei Y 7. Untere Tropfen enden vor der nächsten Textzeile, Seitenläufe meiden die Schaltfläche.

**Aktionsleiste 1** · ActionBar-Winter und ImmersiveButtons/master.json. Die Außenkante endet bei Y 5,5. Bei XP bleibt sie inaktiv. Im immersiven Profil bekommen die zwölf Tasten einen gemeinsamen Film, Niederschlag und Ablauf mit Aussparungen für Hotkeys, Abklingzeit und Beschriftung. Die Menü- und Taschenstreifen nutzen eigene Slotmaße.

**Weitere Leisten** · ActionBar-Winter und ActionBar-Vertikal. Bei senkrechten Leisten bleiben W01 und L03 oberhalb der ersten Taste. Restnässe läuft an beiden Flanken ab Y 0 ab. Die Taste einer senkrechten Spalte erhält auch bei geänderter Spaltenzahl und unvollständigen Rastern keinen stehenden Film.

**Endstücke** · ActionBar-Winter/master.json und ActionBar-Horde-Wyvern/reference.json. Die vier vorhandenen Konturen liefern voneinander unabhängige Pfade für Krone, Flügel und Schweif. Ein kleines Rinnsal folgt dem Gefälle. Augen, Schnäbel, Seitennummern und erste Tasten bleiben ausgespart.

**Erfahrungsleiste** · XP-Bar-Varianten und ActionBar-Mit-XP. Eigene volle, linke und rechte Bahnen, Tropfen fließen auf der Metalllippe zusammen. Die aktive Hälfte endet vor der Nachbarleiste. Die breite Referenz nutzt die vorhandene Korrektur um zwei UI-Einheiten. Bei zwei Zusatzleisten pausiert das XP-Wetter.

**Chat** · ChatFrame1-RightRail/reference.json und ImmersiveChat. Die obere Schiene liegt bei Y 29 hinter den Reitern. Die rechte Bahn liegt zwischen X 7 und 15,5, endet bei Y 126 und meidet die Größenanpassung. Beim Tippen bleibt nur auf der oberen Schiene ein Wasserfilm. Die rechte Bahn wird ganz ausgeblendet. Das gilt auch für abgedockte Fenster.

## Einbindung und Prüfung

Der Export mit `node dev/export_rain.mjs` schreibt 326 Animationsatlanten und 56 statische Phasen nach `Skycoat_Palettes/Media/Rain` sowie die Registrierung nach `Skycoat_Palettes/Blizzard/RainData.lua`. Ein einzelner Profilname wie `Player` beschränkt den Textur-Export. Die 29 Einträge im [Master](master.json) umfassen auch Teilflächen. Die 382 TGA-Dateien belegen zusammen rund 5,92 MiB auf dem Datenträger.

Mit `flow` erhält eine Bahn entweder aufsteigende Y-Werte in Bildschirmkoordinaten oder einen Kreisbogen. `circle` enthält Mittelpunkt und Radius. `degrees` misst den Winkel ab zwölf Uhr, rechts positiv und links negativ. Der Betrag nimmt bis maximal 180 Grad zu. `wall` unterdrückt horizontale Spritzringe und stehende Reflexe beim Ablösen. `node --test tests/assets/rain_assets.mjs` prüft unter anderem, dass jede Pixelposition jedes bewegten Atlas mindestens einmal pro Schleife vollständig durchsichtig wird. Reduzierte Bewegung und Tempo null pausieren die Wiedergabe wie bei den übrigen Wettereffekten.

Die drei Stufen verwenden die vorhandenen Regler. Subtle zeigt die Grundschicht mit Einschlägen und windgetriebenem Regen. Balanced ergänzt ab 12 Prozent Regenwasser den Ablauf. Immersive erlaubt zusätzliche Perlen auf den Stegen und der Innenseite des Kartenrands sowie geschützte Flächen der Aktions-, Menü- und Taschenleisten. Die Klasse `runoff` heißt im Optionsmenü `Rain droplets`. Sie ist ab 77 Prozent Nässe vollständig sichtbar. Die R03-Schicht bleibt beim Abtrocknen länger erhalten. Die vorhandene Klasse `meltwater` bleibt an Schmelze gebunden. Sturm nutzt das bestehende Sturmsignal. Die Zuordnung der Wetterereignisse des Clients ist unverändert.

In jeder Masterebene beschreibt `box` den Anker und die Ausdehnung in UI-Einheiten. `cell` enthält die Pixelmaße einer Atlaszelle. `density` enthält die Zellmaße für leichten und mittleren Regen. `lanes` enthält für W01 jeweils Anfangs- und Endpunkt sowie die Bogenhöhe. Die Blitzkontakte sind in [rain_lightning.mjs](../../../dev/rain_lightning.mjs) hinterlegt. `rails` enthält Polylinien aus X/Y-Paaren. Jede Bahn in `drops` definiert X, Y, Fallhöhe, seitliche Verschiebung, Führung am Rand (1) oder freier Fall (0) und optional den Radius. `protect` enthält Kreise oder Rechtecke. Bei gemeinsamen Bahnen dreht der Export den Start der nativen Schleife auf ein sichtbares Bild, damit ein Einstieg bei pausierter Bewegung funktioniert. Die Glasreflexe und Bahnen entstehen vollständig vor dem Spielstart.

Mit `node dev/rain_study.mjs` entstehen der [Kontaktbogen auf der Studioaufnahme](Player.png) und die [zehnsekündige Wiedergabe](https://raw.githubusercontent.com/simonjacknine/skycoat/f8fded920efa1f2073ef665b2a0fa828353debc6/docs/art/Rain/Player.webp). Der Test verwendet den Lua-Treiber mit simuliertem Wetter und nachgebildetem Fortschritt der nativen Animationen. Benötigt werden ImageMagick, sharp und Python mit lupa. Die vier Bilder zeigen Beginn, Regen, Sturm und Restnässe.

### Messung am 16. Dezember 2026 vor der Aufteilung der Tropfenbahnen

Für die damalige Messung mit Lua 5.1 liefen bei 12 °C nach 600 Schritten Vorlauf weitere 12.000 Modellschritte. Werte in Mikrosekunden je Schritt, Median aus drei Durchläufen. Das HUD umfasst Spieler, Ziel, Karte und Zonenkopf. Die separate Leistenmessung nutzt die Testanordnung mit Leiste 3, linker XP-Hälfte, Hauptleiste, Endstücken, Menü und Taschen.

| Szene | Immersive vorher in µs | Immersive neu in µs | Sichtbare Texturen vorher / neu |
|---|---:|---:|---:|
| HUD bei Regen | 19,13 | 19,37 | 17 / 20 |
| HUD im Sturm | 19,72 | 21,09 | 21 / 24 |
| Leisten bei Regen | 14,87 | 16,79 | 24 / 26 |
| Leisten im Sturm | 15,42 | 16,13 | 32 / 34 |

Die Vergleichsmessung verwendet den Stand unmittelbar vor den neuen Konzepten und die neuen Paletten mit der Standardeinstellung für Blitz. Bei konstantem Regen oder Sturm gab es im Messabschnitt keine Geometriezugriffe, Texturzuweisungen oder UV-Änderungen. Die zusätzlichen sichtbaren Texturen kosten Zeichenarbeit. Die Messung erfasst weder die GPU noch die Bildrate des Spiels.

### Historischer Vergleich mit getrennten Tropfenbahnen

Bei 12.000 Modellschritten mit konstantem Regen bzw. Sturm blieben die Zähler für Geometriezugriffe, Texturzuweisungen und UV-Änderungen jeweils bei null. Die damalige HUD-Testszene zählte 86 eingeblendete Texturregionen bei Regen und 93 bei Sturm. Die Messung schließt die native Wiedergabe und die Kosten der einzelnen Schleifenwechsel aus.

**Refs #5 · Offline geprüft.** 84 Lua-5.1-Programme und 124 Node-Tests bestanden. Der Texturtest prüft alle Phasen, jede Schutzfläche, transparente Ränder, ansteigende Regendichte und die vollständig abgeklungene Blitzphase. Die senkrechten Aktionsleisten basieren auf dem bisherigen technischen Raster. Die Sichtprüfung im Client bei UI-Skalierung 0,75 und 1,00 bleibt offen.

### Im Client vergleichen

Für den [Leistungsvergleich im Spiel](../../effect-architecture.md#ingame-messen) die CPU-Zeit mit einem externen Addon wie Addon Profiler bei gleicher Szene, gleichem Seed und gleicher UI-Skalierung messen.

1. Nach dem Laden mit `/skycoat effect immersive` und `/skycoat motion normal` bei laufender Effektzeit beginnen.
2. `/skycoat test night rain light`, `/skycoat test night rain moderate` und `/skycoat test night rain heavy` nacheinander ansehen. Beim Wechsel die Restnässe berücksichtigen.
3. `/skycoat test night storm heavy` zeigt die Böen. Mit `/skycoat lightning on` kommen kurze lokale Blitze hinzu. Zwischen zwei Entladungen liegen 11,3 Sekunden auf der Effektuhr. `/skycoat lightning off` schaltet sie wieder ab.
4. Über `/skycoat test day clear` das Abtrocknen prüfen und mit `/skycoat live` zum Live-Wetter zurückkehren.
