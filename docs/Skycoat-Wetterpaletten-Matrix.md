# Skycoat · Wetterpaletten-Matrix und Abarbeitungsliste

[Regen, Sturm, Nässe und Tropfen vom 16. Dezember 2026](art/Rain/README.md) mit Kontaktflächen, Export und Offline-Prüfung. Die Abnahme im Client steht aus.

[Immersive und die neuen Innenflächen](art/Immersive.md) · [Winterpaletten vom 15. Dezember 2026](art/WinterHarmony/Winterpaletten.md) mit Konzeptvergleich, Profilen, Bewegungsphasen und Leistungsmessung.

**Auftrag:** Für jede freigegebene UI-Form eine reproduzierbare Auswahl passender, transparenter Effektbilder erstellen. Die Original-UI bleibt unverändert. Dieses Dokument ist der Produktionsplan, keine Aussage über bereits vorhandene oder im Client freigegebene Assets.

**Aktiver Umfang nach [Renderer #7](https://github.com/simonjacknine/skycoat/issues/7):** Regen, Schnee, kältebedingtes Eis, Sturm, Sand und Sandsturm, Nebel sowie Gewitter/Blitze. Wärme bleibt ein Auslöser fürs Tauen und Trocknen, hat aber keine eigene Effektpalette. Keine durch tropische Luftfeuchtigkeit erzeugten Perlen. Standalone-Licht (L01/L02) bleibt außerhalb dieser Produktionswelle. Blitz L03 bleibt aktiv. Die Wetterauflagen bleiben dauerhaft passiv. Nur Wetter, Materialzustand und physikalische Ablösung verändern den Belag. Die fertigen Paletten stehen noch aus.

**Reihenfolge:** Original in Forever UI Studio erfassen → Schutz- und Ankerkarte freigeben → Familie gestalten → Phasen aus derselben Variante ableiten → transparent exportieren → Übergang in der UI abnehmen. Ohne verifiziertes Forever-Profil wird für dieses Element kein passgenaues Asset produziert.

Für den Renderer aus [Issue #7](https://github.com/simonjacknine/skycoat/issues/7) gilt eine engere Auswahl aus dieser Produktionsliste. Regen und Schmelzwasser haben eigene Auslöser. Hitzeeffekte und allein durch Luftfeuchtigkeit entstehende Wasserperlen entfallen. Jedes Element benötigt ein freigegebenes Profil und die zugehörigen Texturen aus [Issue #5](https://github.com/simonjacknine/skycoat/issues/5).

---

## 1. UI-Matrix: Welche Elemente welche Paletten brauchen

**P** = passgenaue Auflage für dieses Formprofil; **S** = gemeinsames vorbereitetes Set mit elementbezogenem Anker; **K** = nur außen an freigegebener Kante / hinter dem Inhalt; **–** = absichtlich nicht anwenden. **P/S** = passgenaue Kontaktfläche plus gemeinsames Bewegungsset. Rechte und linke Konturen nur teilen, wenn die Referenzen das bestätigen.

| Welle | Element bzw. Geometrieprofil | Schnee / Eis | Regen / Schmelze | Nebel / Dunst | Wind / Sand | Blitz | Anker und Schutzflächen |
|---|---|---|---|---|---|---|---|
| 1 | PlayerFrame, native Forever-Form | P/S | P/S | K | P/S | P | Portrait, Name, Level, Lebens-/Ressourcenbalken sowie dynamische Buffs schützen. Oberkante, freie Außenlippe und Unterkante separat. |
| 1 | Minimap, Standardring | P/S | P/S | K | P/S | P | Ring in Bögen segmentieren. Kartenscheibe und Kompass schützen. Zoom-, Tracking- und angedockte Minimap-Buttons beeinflussen weder die Profilwahl noch die Wetterspur (#7). |
| 2 | TargetFrame, Normal / Elite als getrennte Profile | P/S | P/S | K | P/S | P | Portrait, Titel, Level, Elite-Ornament, Status- und Cast-Anzeigen schützen. Eigenes Profil statt PlayerFrame zu spiegeln. |
| 2 | Nativer Quest Tracker | P/S | P/S | K | P/S | P | Kopfzeile und Randsegmente; Questzeilen, Icons, Buttons, Scrollfläche und Ein-/Ausklappen schützen. |
| 2 | Hauptaktionsleiste: MainActionBar | P/S | P/S | – | P/S | P | Durchgehende Auflage an der Oberkante der Leiste. Immersive ergänzt Auflagen auf den Tastenrändern, dem Mikromenü und den Taschen. Symbolmitten, Hotkeys, Zähler und Beschriftungen freihalten. |
| 2 | Mehrfachleisten 2–8: MultiBarBottomLeft, MultiBarBottomRight, MultiBarRight, MultiBarLeft, MultiBar5/6/7 | P/S je Formtyp | P/S je Formtyp | – | P/S je Formtyp | P je Formtyp | Alle sieben separat zuordnen und testen. Waagerecht ein durchgehender Streifen, senkrecht Kopf und beide Außenseiten. Mehrreihige Layouts benötigen ein eigenes Profil. |
| 2 | Linkes und rechtes Action-Bar-Endstück | P/S | P/S | – | P/S | P | Zwei getrennte Geometrien. Nur rendern, wenn das native Endstück sichtbar ist. |
| 2 | XP-Leiste | P/S | P/S | – | P/S | P | Ohne Zusatzreihe trägt die gesamte XP-Kante Wetter. Leiste 2 lässt rechts die XP-Kante frei, Leiste 3 links. Bei beiden sichtbaren Reihen ruht das XP-Wetter. Bei sichtbarer XP-Leiste bleibt die Außenkante der Leiste 1 frei. Immersive belegt die Tasten weiterhin. Leisten 2 und 3 behalten ihr eigenes Wetter. In Immersive reichen feine Eisspitzen von der freien Kante in die XP-Leiste. |
| 2 | Chatfenster, neu | P/S, außen | P/S, außen | K, optional | S, außen | P, Rahmen | Nachrichten, Links, Tabs, Eingabezeile, Caret, Scrollleiste und Resize-Griff schützen. Varianten: primär/abgedockt, mit/ohne Eingabefokus, unterschiedliche Breiten/Höhen. In Immersive liegen Flocken, Eis und Schmelzwasser hinter dem Text. Die Filterzeile des Kampflogs bleibt frei. |
| 3 | Next! Target Tracker, optional | P/S | P/S | – | Wind | P | Unteres Metallsegment der sichtbaren NineSlice. Keine Auflage im transparenten Modus. |
| 3 | Next! Target Picker, optional | P/S | P/S | – | P/S | P | Feste Kopfkante 268 × 31. Titel, Kampfhinweis, Tasten, Suchfeld und Zielzeilen schützen. |
| 3 | Next! Master Button, optional | P/S, außen | P/S, außen | – | S, außen | P, Rand | Symbol, Picker-Pfeil und Klickfläche nicht überdecken. |
| 3 | Next! Objective Bar, optional | P/S | P/S | – | P/S | P | Tatsächliche Button-Anordnung, Enden und Zwischenräume; horizontal und vertikal prüfen. Schutzbereiche in der Vorlage definieren; keine dynamischen Sperrflächen vermessen. |
| 3 | DaylightUI und FlareUI, vorhandene Adapter | Nach Profil | Nach Profil | Nach Profil | Nach Profil | Nach Profil | Je Adapter tatsächlich ersetzte/angebundene Module einzeln erfassen. Native Assets nur bei nachweislich identischer Kontur wiederverwenden. Fehlende Profile bleiben ohne Auflage. |

Für die Oberkante hinter den Reitern und die rechte Außenkante der zehn nativen Chatfenster ist [Winter V01](art/ChatFrame1-RightRail/Winter/README.md) als Testfassung eingebunden. Die Ingame-Freigabe steht aus. Unbekannte UI-Skins werden nicht approximiert. Weitere native Frames wie Taschen, Gruppen-/Raidframes, Menü, Karte und Tooltips sind **nicht** Teil dieses Produktionslaufs; sie können später eigene Karten erhalten.

---

## 2. Zustände: Welche Schichten in welchem Wetter aktiv sind

| Wetter-/Lichtzustand | Sichtbarer Aufbau | Im Ruhezustand | Abgang / Nachwirkung |
|---|---|---|---|
| Klar / trocken | Keine neuen Wettereffekte | Vorhandene Auflagen halten, tauen oder trocknen je nach Zustand | Restmaterial kontrolliert auslaufen lassen |
| Regen | R01 + R02 → R03, W01 bei Wind | Wasserfilm, Ablauf bei Sättigung | Neue Tropfen stoppen; Perlen und Rinnsale laufen aus, Flächen trocknen |
| Schnee | S01 → S02 + S03, an freien Kanten S04 | erreichte Auflage hält ohne Animation | Bei Wärme tauen; bei Kälte halten; Wind trägt nur lose Schicht ab |
| Frost / gefrierender Zustand | I01 + I02, wenn Wasser/Kante vorhanden I03 | Reif, Glasur oder Eiszapfen bleiben stabil | Tauen; Zapfenbruch (I04) oder an freigegebener Kante Eisplattenabriss (I05), danach Nässe |
| Nebel / Dunst | H02 | niedrige Deckkraft, langsame Bewegung | sanft ausdünnen, keine Ablagerung allein |
| Wind | W01; bei losem Material W02 | Böen mit Pausen | lose Partikel auslaufen lassen, haftende Ablagerungen bleiben |
| Sandsturm / Staub | D01 + W01 + H02 → D02 | Windschatten und ungleichmäßige Ablagerung | Sand setzt sich, wird abgetragen oder bildet bei Regen Schlamm |
| Sturm | W01/W02, ggf. Niederschlag je nach Wetter | Böen mit Pausen, lose Partikel in Bewegung | Böen abklingen lassen; Materialreste halten |
| Gewitter | Vorhandene Regenschichten + W01 + L03 | Niederschlag und Böen; einzelne Blitze | Blitzimpulse stoppen; Nässe kontrolliert weiterführen |
| Unknown / nicht erkannt / Innenraum | Keine neue unbekannte Ablagerung; innen kein neuer Außen-Niederschlag | bekannte Materialreste gemäß Klima weiterführen | sicher halten oder kontrolliert ausblenden; Rückkehr ohne neuen Zufalls-Seed pro Frame |

**Intensität:** Leicht / Mittel / Stark definieren Zieldeckung, Partikeldichte und Häufigkeit; Effektintensität, Effektgeschwindigkeit, Simulationsgeschwindigkeit und Kategorie-Hz getrennt behandeln. Jede Effektklasse ist separat abschaltbar. Keine drei komplett getrennten Bildsätze, außer wenn sich die Silhouette tatsächlich ändert. Blitz abschaltbar, reduzierte Bewegung ohne Verlust der Lesbarkeit. Welche Zustände live vom Client, über Klima oder nur in der Demo abgeleitet werden, getrennt dokumentieren; die Matrix postuliert keine konkreten Live-Ereignisse.

---

## 3. Effektklassen und Paletten-Aufträge

Alle Zahlen sind **Startbudgets**, keine Garantie für Bildqualität oder Performance. Varianten gelten **pro freigegebener Formfamilie** bei P, **pro gemeinsamem Set** bei S. Eine Variante umfasst alle zusammenhängenden Phasen. Kleine statische Sets und kurze Loops sind besser als ein großer Atlas mit kaum unterscheidbaren Bildern.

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
| R02 | Auflage · Tropfenperlen aus Regen oder Schmelzwasser | P/S | 3 → 6 | 5: Ansatz, klein, groß, Ablauf, Rest | Entstehen nur durch Regen oder Schmelzwasser; nie durch Luftfeuchtigkeit |
| R03 | Auflage · Wasserfilm, nasser Rand, Pfütze | P | 3 → 6 | 5: erste Nässe, Film, Pool, trocknender Rand, trocken | Nässe bleibt nach dem Wetterwechsel sichtbar; keine Textverdeckung |
| R04 | Ablauf · Rinnsal, Schmelzwasser, Überlauf | P/S | 3 → 6 | 6–8 je Bahn; 4 Ring-/Ripplebilder | Austritt und Laufbahn bleiben auf der definierten Kontur |
| R05 | Übergang · Antauen und Schneereste | P, gekoppelt | wie S02 | 6: volle Auflage → nasser Rand → Inseln → Restfilm | Startform identisch zum passenden S02-Landepunkt; Endbild passt zu R03 |
| H02 | Atmosphäre · Nebelschwaden, Dunst, Staubhauch | S | 4 → 8 | 6–8 Loopbilder + Ein-/Ausblendung | Kein sichtbarer Loop-Sprung; Deckkraft an Schutzflächen null |
| W01 | Atmosphäre · Windstreifen, Wirbel, Böen | S | 4 → 8 | 6–8 mit Links-/Rechts-Variante | Böen haben Anstieg und Abklingen; Spiegelung nur bei neutralen Assets |
| W02 | Partikel · Verwehung und Materialtransport | S | 3 → 6 pro Material | 4–6: abheben, treiben, absetzen | Schnee, Sand und Spritzwasser visuell unterscheidbar |
| D01 | Partikel · Sandkorn, Aufprall, Abpraller, Sandfahne | S | 4 → 8 | 4–6 Flugbilder, 4 Aufprallbilder | windabhängige Richtung, Windschatten respektieren |
| D02 | Auflage · Sandbank, Kamm, Saum, nasser Sand | P | 4 → 8 | 6: Ansatz, leicht, mittel, voll, nass, Rest | Nass/Trocken behalten zusammengehörige Kontur |
| D03 | Übergang · Sandspülung, Schlamm, Rinnen | P/S | 3 → 6 | 5–7: Benetzen, Abdunkeln, Abfluss, Rückstand | Regen entschärft Staub; trocknender Schlamm bleibt zunächst sichtbar |
| L03 | Lichtimpuls · Blitzreflex und Sturmlicht | S mit P-Maske | 3 → 5 | 3–5: Anstieg, Spitze, Abklang | Keine schnellen Dauerschleifen; Option „aus“ und reduzierte Bewegung |

**Produktionsregel I05:** Die volle I02-Auflage, Rissmaske, ablösbare Platte und Restkante erhalten denselben Ursprung und dieselbe transparente Leinwand. Am Ablösepunkt ergänzen sich Platte und Restkante pixelgenau zur vorher sichtbaren Eisauflage. Bahn und Skalierung sind pro Layout vorgegeben. Die Bahn muss beim Erstellen frei von geschützten Bereichen sein; passt sie nicht, wird I05 dort ausgelassen. Kein Nachmessen, keine Live-Kollisionen. I05 ist separat schaltbar. Am nativen PlayerFrame und am festen Minimap-Ring liegt jeweils eine eigene Variante an der rechten Außenkante vor. Die Sichtprüfung im Client steht aus.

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
| Frost → Regen / warm | Eis wird nass; an freigegebener Kante kann eine Platte anreißen, sich lösen und abrutschen. Die Bruchkante taut danach weiter. | I01 taut, I02 → optional I05 mit Restkante → R03/R04; I03 taut oder bricht über I04; R01 setzt ein |
| Frost → trocken / warm | Reif zieht sich zurück; eine geeignete Eisauflage kann abrutschen. Bruchkante und dünne Restnässe gehen sanft in trocken über. | I01 taut direkt; bei I02 optional I05 mit Restkante, dann R02/R03 → trocken |
| Klar ↔ Nebel | einziehen und sanft ausdünnen, keine Kantenablagerung | H02 |
| Schneefall ↔ Schneesturm | Wind nimmt zu/ab, lose Schneeschicht driftet; Auflage bleibt | W01/W02, S03/S04; S02 nicht neu würfeln |
| Ruhig ↔ Wind | Windkurve verändert Richtung und Dichte; vorhandene Auflage nur bei lockerem Material verändern | W01, optional W02/S04 |
| Klar → Sandsturm | erste Körner, Böen und danach Ablagerung an windgeschützten Kanten | D01/W01/H02 → D02 |
| Sandsturm → klar | Körner und Staub legen sich; Saum bleibt liegen oder erodiert langsam | D01/H02 aus, D02 bleibt |
| Sandsturm → Regen | Regen dämpft Staub; Sand dunkelt nach, Schlamm fließt ab | D02 → D03 + R01/R04 |
| Regen → Sand | anfangs feuchter Sand, später trockener Staub, keine harte Überblendung zu trockenem Material | R03 + D02 nass → D02 trocken/D01 |
| Sand ↔ Schnee/Frost | Altauflage als eigener Rest erhalten; keine spontane Umfärbung; neue Schicht baut darüber auf | D02 plus S02/I01, getrennte Schichten |
| Regen → Gewitter → Regen | Sturm und Blitz dazuschalten und wieder herausnehmen, laufende Nässe beibehalten | W01 und L03 ein/aus; R01–R04 fortsetzen |
| Außen → Innen → Außen | Außenpartikel stoppen, Schicht bleibt oder trocknet/taut; beim Austritt aktuelles Wetter übernehmen | Ausgangsschichten erhalten; keine neue Außenablagerung innen |
| Jedes Wetter → Unknown → bekannt | keine fremde Palette erzwingen; sicheren Grundzustand und Materialkontinuität wahren | neue Emission stoppen; zuletzt gültiges Material kontrolliert behandeln |
| Gleicher Zustand, Intensität steigt/sinkt | Zieldichte pendelt sich ein, sichtbare Phase läuft weiter | keine neue Variante, keine sofortige Leerung |
| Zweiter Wetterwechsel mitten im Übergang | von tatsächlich angezeigter Phase zum neuen Ziel verzweigen | keine Rückkehr zum Startbild, Variante und Anker behalten |

**Für jede nicht einzeln aufgeführte Kombination:** Quelle in ihren beschriebenen Halte-/Abgangszustand überführen und die Zielschichten aus Abschnitt 2 einblenden. Bei Frost-/Schmelz-/Schlammbedingungen die passenden Materialübergänge ausdrücklich anwenden. Keine globalen „alles weg“-Fades. Prüfe jede Richtung separat. Auch Zustandskombinationen (z. B. Regen + Wind) werden als Schichten gelegt, nicht als neues Vollbild pro Kombination erzeugt.

---

## 5. Abarbeitungsliste mit Lieferungen je Welle

### Welle 0 · Aufnahme und Geometrie
- [x] [Bestand und fehlende UI-Vorlagen](art/README.md) mit den Layouts und Ankern der Adapter abgeglichen. Stand 13. Dezember 2026.
- [ ] Forever-Build, UI-Skalierung und DPI/Pixelkalibrierung dokumentieren.
- [ ] Für sämtliche Elemente in Abschnitt 1 Originalaufnahme, Mess-JSON, zulässige Innen-/Außenform und Schutzmaske anlegen; Adapter und Chat eindeutig kennzeichnen.
- [ ] Profile und Ordnerkonvention festlegen; billige Fallbacks definieren: kein Asset bei nicht verifizierter Form, kein Wetter auf geschützten Regionen.
- [ ] Zwei Referenzskalen plus native Referenzgröße vergleichen. Anker und Kontur müssen bei gleicher Layoutform passen.
- [ ] In der Wiedergabe keine Laufzeitgeometrie oder UI-Abfragen; bei fehlendem Profil Effekt auslassen. Minimap-Buttons bei der Asset-Erstellung und zur Laufzeit ignorieren, Klickbarkeit prüfen.

### Welle 1 · Erste Produktionswelle für den kompletten Zyklus
- [x] PlayerFrame V01–V05 und normaler TargetFrame C60 V01–V04 · [Gemeinsame Schneekanten, Eis und Tauübergänge](Schnee-Eis-Uebergaenge.md) offline geprüft. Der Testbuild enthält die motivgebundene Innenlippe für Target V02 und den stufenweisen Wiederaufbau der Player-Schneelippe. Die Ingame-Abnahme bleibt offen.
- [x] PlayerFrame · [Winterpalette](art/PlayerFrame-Winter/README.md) und [Eisglasur und Tauwasser](art/PlayerFrame-Surface/README.md) für S01/S02/S03, I02/I03/I04 und R03/R04/R05 produziert und offline geprüft. Fünf S02-Motive mit passenden Taufolgen liegen vor.
- [x] PlayerFrame · I05 V01 an der rechten Außenkante mit Einmalclip, Kontaktbogen, Abtauen und Wiederaufbau aus der Restkante offline geprüft.
- [ ] PlayerFrame · Ingame-Abnahme aller Welle-1-Schichten und native CPU-/FPS-Messung mit demselben Seed auf beiden UI-Skalierungen durchführen.
- [x] Minimap · [Standardring V01](art/Minimap-Standardring/Winter/README.md) mit S01/S02/S03, I01/I02/I03/I04 und R03/R04/R05 produziert und offline geprüft.
- [x] Minimap · [Konzept](art/concepts/skycoat_minimap_concept.jpg) in V01 umgesetzt. Die obere Gebietsleiste trägt S02, I01, I03, R03, R04 und R05. Der Ring erhält stärkere untere Schneetaschen und W02. Die fünf Wettersituationen nutzen dieselbe Ablagerung. Die Icons bleiben unverändert.
- [x] Minimap · [S02 und S04 an den Ringschultern](art/Minimap-Standardring/Winter/README.md#vier-schneedecken-und-abriss-s04) für den Testbuild vorbereitet. Je Motiv drei Bruchstufen, eine freie Bahn, anhaftender Rest, Wiederaufbau und Abtauen. Beide Skalen offline geprüft.
- [x] Welle 1 · Mindestens vier Schneesilhouetten pro Profil offline umgesetzt. Der PlayerFrame hat fünf. Ring und obere Gebietsleiste haben vier abgestimmte Paare. Das Motiv bleibt bis zum vollständigen Abtauen erhalten.
- [ ] Minimap · Referenz V01 in WoW Forever bei 0,75 und 1,00 abnehmen, danach V02–V04 prüfen. Kartengelände, Nordmarke, Gebietsname, Abgang an beiden Seiten, Klicks und Mouseover im Kampf, Reload, Rückkehr zur Kälte und Umschaltung auf drehende Karte prüfen. Die Icons bleiben ausgenommen.
- [x] Minimap · I05 V01 am rechten Außenbogen mit freier Bahn, Kontaktbogen, Abtauen und Wiederaufbau aus derselben Restkante offline geprüft.
- [ ] I05 im Client auf zwei UI-Skalierungen prüfen: kein Sprung beim Ablösen, Restkante bleibt liegen und taut; kein zweiter Abriss derselben Platte beim Wetterwechsel, Schutzflächen bleiben frei. Mit I05 aus muss I02 ohne Abriss normal abtauen.
- [x] Minimap · [Offline-Tests](../tests/profile_minimap_variants.lua) für Schneefall, Wind, kalten Ruhezustand, Tauen, Wiederaufbau und Regen. [Zapfenbruch, Eisabriss und Trocknen](../tests/profile_minimap_winter.lua) mit aktivem PlayerFrame geprüft.
- [ ] Beide Profile in WoW Forever vom klaren Wetter über Schnee und kalten Ruhezustand bis zum Abtauen in der Sonne und Trocknen prüfen. Zusätzlich Schnee → Regen sowie Wachstum und Bruch desselben Zapfens testen.
- [ ] Mit identischer Szene Alt/Neu messen: CPU-Zeit im Mittel und P95, Layout-/Koordinatenabfragen, Texture-/UV-Schreibvorgänge, Textur- und Speicherbudget, FPS separat. Sichtbarer Schnee, sichtbare eingefrorene Effekte und versteckte Effekte getrennt messen. Kein Zielwert aus Tests ohne WoW-Client ableiten.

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
- [x] ActionBar · [Beide Horde-Wyvern](art/ActionBar-Horde-Wyvern/README.md) mit eigenen Konturen produziert und offline geprüft. I01, S02/R05 V01–V04, S01, S04 mit je zwei Rutschbahnen, W01 und W02 A–C. Gemeinsames Schneemotiv mit Haupt- und EXP-Leiste.
- [ ] ActionBar · Beide Wyvern im vollständigen HUD bei 0,75 und 1,00 prüfen. Zuerst V01, dann V02–V04. Flügelöffnungen, Augen, Seitenwechsel, erste Taste und Abstände zu EXP, Zusatzleisten, Menü und Taschen prüfen.
- [ ] ActionBar · Für weitere senkrechte Leisten, kürzere, mehrreihige und unvollständige Raster fehlen native Bild- und Messreferenzen. Die dynamische Anpassung der Streifen ist im Lua-Test abgedeckt.
- [x] Chatfenster · [Winter V01](art/ChatFrame1-RightRail/Winter/README.md) für die native rechte Kante mit I01, S02/R05, S01, W02 und losem S04. Die obere Auflage bleibt hinter den Reitern, die Unterkante bleibt frei. An- und abgedockt sowie mit Eingabefokus im Lua-Test geprüft.
- [ ] Chatfenster · Andockzustand und Eingabefokus in getrennten Studio-Aufnahmen vermessen. Alpha-Kontur, Filterleiste, Links, Tabs, Scrollen und Größenänderungen bei 0,75 und 1,00 im Client abnehmen.
- [x] Quest Tracker · [C60-Kopf „All Objectives“](art/QuestTracker-PrimaryHeader-C60/README.md) allein und mit einer Zielzeile aufgenommen.
- [ ] Quest Tracker · Weitere Ansichten laut [Vorlagenübersicht](art/README.md) prüfen und Wetterfamilien gemäß Abschnitt 1 ergänzen. Weitere Wetterfamilien für PlayerFrame, Minimap, Zielrahmen, Aktionsleisten, Endstücke und EXP-Leiste ergänzen.
- [x] [H02 Nebel und Dunst V01](art/Fog/README.md) für PlayerFrame, normales Ziel C60, Minimap, Kopfzeile und Tracker-Hauptkopf offline geprüft. Acht native Phasen je Kontur. Abnahme im Client offen.
- [x] [Sand und Sandsturm V01](art/Sand/README.md) für Spieler, normales Ziel C60, Minimap und Kopfzeile, Tracker-Hauptkopf, Chatkanten, Aktionsleisten, EXP und beide Endstückpaare produziert. D02/D03 mit je acht Massenstufen ausschließlich auf tragenden Oberkanten. D01 zeigt Böen, Abrutschen und freien Fall. Die Seiten bleiben bei Windstille frei. Fünf Ansichten der Konzepttafeln und Windstille offline geprüft.
- [ ] Sand V01 bei 0,75 und 1,00 im Client abnehmen. Lesbarkeit, Fokus im Chat, Zielauren, beide Fraktionen, EXP-Teilung, Regen, Innenräume und CPU prüfen. Senkrechte Leisten bleiben bis zur Studio-Messung ein Entwurf.
- [ ] Reihenfolge pro Profil: Schnee/Eis → Regen/Schmelze → Wind/Sand → Nebel/Dunst → Blitz.
- [ ] Pro Profil in der UI-Matrix **jede P-Zelle** mit eigenem, freigegebenem Formpaket belegen; **jede S-/K-Zelle** mit Set-ID plus gültigen Platzierungsankern verknüpfen; **jede –-Zelle** absichtlich leer lassen.
- [ ] Chat separat testen: laufende Nachrichten und Links, Tabs, Eingabe, Scrollen, Resize, abgedockter Chat, transparenter Hintergrund; keine Beeinträchtigung der Lesbarkeit oder Eingabe.
- [ ] Alle definierten gerichteten Übergänge prüfen; Demo-Seed und Intensität im Testprotokoll festhalten. Zusätzlich einen schnellen Wetterwechsel mitten im Übergang und Innenraumwechsel prüfen.

### Welle 3 · Erweiterungen und Freigabe
- [x] [Next! Tracker und Picker](effect-architecture.md#next-und-questtargets) mit dem Quellstand 1.9.17 und den vorhandenen Kantenpaletten offline prüfen.
- [ ] Für [#25](https://github.com/simonjacknine/skycoat/issues/25) Studio-Aufnahmen ergänzen. Position, Eingabe, Kampf, UI-Skalen sowie Reload im Client abnehmen.
- [ ] Next! Master Button und Objective Bar vermessen und belegen; danach nur tatsächlich unterstützte DaylightUI-/FlareUI-Geometrien.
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
