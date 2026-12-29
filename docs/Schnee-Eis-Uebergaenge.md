# Schnee und Eis am PlayerFrame und TargetFrame

Refs #5 · Refs #12 · **Umgesetzt und offline geprüft** · [Vergleichsstand 771180c](https://github.com/simonjacknine/skycoat/tree/771180c74c19542af00068421c1dee679ee9ddbc) · Abnahme in WoW Forever offen

## Stand im Testbuild

Der native PlayerFrame `UI-HUD-UnitFrame-Player-PortraitOn` nutzt die fünf vorhandenen Schneemotive V01–V05. Der normale TargetFrame `UI-HUD-UnitFrame-Target-PortraitOn-C60` nutzt V01–V04. Beide behalten ihre eigenen Anker aus Build 71346. Elite- und Bossrahmen sind eigenständige Layouts.

**Wie die Teile zusammenpassen.** Der [Exporter](../dev/unit_snow.mjs) nimmt die fertig gezeichnete S02-Decke jedes Motivs als Vorlage. Er ermittelt im Koordinatensystem des Rahmens ihre Unterkante und die Dicke der Auflage. Beim Player bildet S03 darunter einen weich schattierten Zwickel. Die Spitzen an der inneren Kante gehören jetzt allein zur Eisfranse. Für den Überhang über der Namensleiste zählt jeweils die dünnste noch tragfähige Taustufe im Mengenbereich der Lippe. So kann das Bild auch beim erneuten Gefrieren stehen bleiben. Die unteren Leisten und der Porträtring tragen eigenen Schnee. Die [Kontaktflächen](art/ImmersiveHUD/master.json) sind in den Texturen enthalten.

**Neue Bildreihen.** Target V02 bekommt für die Windlücke eine eigene Innenlippe mit fünf Aufbaubildern, fünf Taubildern und einem Vollbild. Die anderen drei Motive teilen ihre Reihe. Beim Player verbinden je drei [Wiederaufbaubilder](art/PlayerFrame-Surface/README.md) pro S04-Motiv die abgerutschte Kante mit der intakten Decke. Erst neuer Schnee füllt sie auf. Die erste Reparatur erfordert eine Menge über 11/12. Insgesamt wurden 285 vorhandene TGA-Dateien überarbeitet und 26 ergänzt. Die zusätzlichen Dateien belegen 3.408.340 Bytes vor ZIP-Kompression.

**Wiedergabe.** Beide Profile aktivieren `snowContinuity`. Die [Wiedergabe](../Skycoat/Engine/ProfilePlayback.lua) wählt die optionale Reihe `byCover` passend zum Motiv und merkt sich die angezeigte Form pro Schneelage und Ablagerung. Ein Wechsel zwischen Wärme und Kälte allein tauscht kein Schneebild aus. Erst an der eigenen Mengengrenze darf die betroffene Lage wechseln. Ein leerer Rahmen oder eine neue Wetterszene verwirft die Zuordnung. Ohne passendes S04-Fragment für eine wieder gefrorene Tauform bleibt diese bei einer Böe intakt. Eis, Glasur und Wasser reagieren weiterhin unabhängig. Die vorhandenen Texturplätze, Takte und FlipBooks bleiben erhalten.

### Vergleich mit dem Ausgangsstand

Im selben Modelllauf mit Seed 6257, Effektstufe Immersiv, 9,5 s starkem Schneefall bei −12 °C und anschließend +20 °C im Innenraum liegt der erste Tauimpuls bei 11,5 s. Gezählt sind Bildpunkte mit mindestens 24 Stufen Unterschied in einem RGB-Kanal. Die spätere Spitze ist das Maximum über alle folgenden Wechsel bis 151 s. Bewegung und Bruch bleiben für diesen Vergleich aus.

| Messung | Player vorher | Player jetzt | Target vorher | Target jetzt |
| --- | ---: | ---: | ---: | ---: |
| Erster Tauimpuls, Pixel | 23.682 | 1.635 | 15.474 | 1.172 |
| Größter späterer Wechsel, Pixel | 9.568 | 7.540 | 8.566 | 8.082 |
| Verschwinden des letzten Schnees, Pixel | 4.409 | 3.023 | 3.489 | 2.080 |
| Statische `SetTexture`-Aufrufe beim Tauimpuls | 9 | 7 | 9 | 7 |
| Statische `SetTexture`-Aufrufe von 11,4 bis 151 s | 28 | 26 | 26 | 24 |

Bei voller Decke sinkt die dreifach belegte Fläche des PlayerFrame V01 von 166,94 auf 81,69 UI². Bei Target V02 (Seed 6258) sinkt der Teil der Windlücke mit frei hängender Innenlippe von 10,5 auf 0 UI-Einheiten. Die Messung belegt kleinere Bildsprünge in diesem Szenario. CPU-Zeit, Lesbarkeit im Kampf und der Eindruck bei 0,75 und 1,00 UI-Skala müssen im Client geprüft werden.

### Reproduzieren

Die folgenden Exporte lesen die vorbereiteten Arbeitsbilder. Die Innenlagen benötigen die fertigen S02- und R05-Dateien beider Profile. Bei einer Änderung der Kontaktgeometrie zuerst die betreffenden Arbeitsbilder mit der Option `--fit` des jeweiligen Exporters neu erzeugen. Für den Vergleich ein zweites, unverändertes Arbeitsverzeichnis des Ausgangsstands sowie Python mit Lupa, Node.js und ImageMagick verwenden.

```sh
node dev/export_playerframe_winter.mjs
node dev/export_playerframe_surface.mjs
node dev/export_target_winter.mjs
node dev/export_immersive_hud.mjs
python tests/run.py
node --test tests/assets/*.mjs
node dev/compare_unit_winter.mjs /pfad/zu/771180c /tmp/skycoat-vergleich
```

[Die Bildtests](../tests/assets/unit_snow.mjs) prüfen die obere Leiste in 18 Player- und 16 Target-Intervallen pro Motiv mit trockener und nasser Auflage. [Die Lua-Tests](../tests/engine/profile_snow_contacts.lua) prüfen unter anderem Richtungswechsel, das erneute Binden und eine Böe bei pausierter Bewegung. Der [Vergleich](../dev/compare_unit_winter.mjs) liefert zwei Bildtafeln und die Messwerte als JSON.

---

**Ursprüngliches Konzept und Ausgangsmessungen.** Die folgenden Abschnitte beziehen sich auf 771180c. Die Gegenprobe in Abschnitt 2 ist ein Vorversuch. Die Ergebnisse der implementierten Paletten stehen oben.

## Entscheidung

**Pro Motiv wird zuerst die ganze Schneeform gestaltet. Erst danach wird sie für den Export in Decke, Taschen und Innenlippe aufgeteilt.** Am Übergang vom Porträt zur Leiste soll das Auge eine Schneekuppe mit einer beleuchteten Oberseite und einer weichen Unterseite verfolgen können. Wo diese Kuppe ausdünnt, kommt derselbe Metallrand mit Reif zum Vorschein. Der Zapfen bleibt an der Kerbe sitzen, aus der später Wasser abtropft.

Die größte Wirkung erwarte ich an zwei Stellen. Beim PlayerFrame muss die zweite helle Kuppe über der Porträtschulter verschwinden. Beim TargetFrame muss die vom Wind freigelegte Stelle einer Variante bis zur inneren Kante offen bleiben. Zeitlich ist der erste Tauimpuls bei **halber Schneedecke** wichtiger als der Wechsel aus dem Vollbild. Bei einer halben Decke kann man den Wechsel der einzelnen Grafiken besonders gut erkennen.

Als ersten Versuch empfehle ich **PlayerFrame V01, oberer Porträtbogen bis zur ersten Ecke der Namensleiste**. Der Entwurf soll mit den bestehenden Texturplätzen auskommen. TargetFrame C60 V02 ist der anschließende Gegencheck für die Windlücke. Die Wetterberechnung und die getrennten Materialklassen bleiben erhalten.

## 1. Was heute den Eindruck einzelner Teile erzeugt

Die [Konzeptzeichnung](art/concepts/skycoat_playerframe_concept.jpg) zeigt lokale, unterschiedlich hohe Ansammlungen. Über langen Strecken bleibt der Rahmen zu sehen. Die weißesten Stellen sitzen auf den höchsten Schneekuppen. Die Unterseite geht in einen kühlen, durchscheinenden Saum über. Viele heutige Teilbilder haben dagegen jeweils ihren eigenen hellen Abschluss. Beim Übereinanderlegen entstehen zwei Lichtkanten oder ein wiederholtes weißes Band auf jeder Leiste.

| Beobachtung am aktuellen Stand | Ursache und Folgerung |
| --- | --- |
| **PlayerFrame** · Auf der Schulter liegt eine helle, feinkörnige zweite Kuppe vor einem weicheren Rücken. | [S03](../dev/export_playerframe_winter.mjs#L102) ergänzt die äußere Decke S02 um eine eigene Krone zwischen x = 24 und 61 und eigene Spitzen. Die [Innenlippe](art/ImmersiveHUD/master.json) verläuft nochmals über den Ring. In V01 liegen rund **167 UI²** aller drei Schneelagen übereinander. Die Vorderkante braucht genau eine Lichtlinie. |
| **PlayerFrame** · An den beiden Enden der oberen Leiste wirken einzelne Spitzen verdoppelt. | S03 und der innere Reif haben bei **x = 72 und 186** denselben Ansatz bei y = 11. Die Länge und die Wachstumsmaske stammen aus getrennten Quellen. Ein gemeinsamer Ansatz soll festlegen, wo der Schnee endet und die transparente Spitze beginnt. |
| **TargetFrame C60** · Die Silhouette oben variiert, das weiße Band an der Innenseite bleibt gleich. | [V02](art/TargetFrame-PortraitOn-C60/Winter/V02/master.json) enthält eine absichtliche Windlücke. Von x = 63,25 bis 73,50 liegt in **42 Messspalten** Innenlippe ohne äußere Decke. Das sind rund 10,5 UI-Einheiten. Hier soll auch die Innenlippe auslaufen. Ein feiner trockener Reif darf bleiben. |
| **Beide Rahmen** · Innenreif und Schnee sehen stellenweise wie eine einzige breite, flache Linie aus. | Bei Vollbelegung liegen unter **89 %** der Player-Innenlippe und **85 %** der Target-Innenlippe auch Pixel des Innenreifs. Diese Überdeckung ist als Kontakt sinnvoll. Zwei vollständige, gleich helle Außenränder lassen sich dort aber schlecht unterscheiden. |
| **Beim Tauen** · An einzelnen Ecken schrumpft das Polster, während die Decke darüber noch trocken bleibt. | [Playback](../Skycoat/Engine/ProfilePlayback.lua#L890) zeichnet die festen Schneelagen vor der Prüfung für die gewählte Außendecke. Unter den drei Schneereihen hält bei Teilbelegung nur S02 das passende Wachstumsbild. Beim Rückwechsel zur Kälte gibt es keine gleichwertige Sicherung der letzten Taukontur. |

Die Überdeckungen sind räumliche Messwerte vor der Verdeckung durch darüberliegende Texturen. Sie sind **kein Anteil fehlerhafter Pixel**. Bei Target V01 überschneiden sich S02 und S03 im selben Test überhaupt nicht. Eine pauschal abgesenkte Deckkraft für die Taschen würde dort vor allem die kleinen, eigenständigen Ablagerungen am Fuß schwächen.

### Unterschiedliche Stufen sind erlaubt

| Schicht | Player | Target C60 | Was gemeinsam sein muss |
| --- | --- | --- | --- |
| S02 / R05 · Decke und ihre Tauform | 5 Motive × 12 Stufen | 4 Motive × 9 Stufen | Außenkontur, Schneekamm, freigelassene Bereiche |
| S03 · Taschen und Reste | 7 Stufen | 5 Stufen | Kontakt zur Decke, Lage der Ecken, Restinseln |
| Innenlippe · Immersiv | 6 Stufen | 6 Stufen | Unterseite derselben Ansammlung |
| I01, I02 · Reif und Glasur | je 5 Stufen | je 5 Stufen | Metallkante, Licht und Übergang unter den Schnee |
| Innenreif / Porträtreif | 6 / 12 Stufen | 6 / 12 Stufen | Ausrichtung, Korn und Freiraum am Gesicht |
| I03 / ablösbare Einzelspitze | 7 / 10 Stufen | 7 / 10 Stufen | Ansatz, Schwerkraft, Tropfpunkt und Bruchrest |

Die aktuelle Auswahl verwendet für jede positive Menge pro Reihe `ceil(Menge × Stufenzahl)`. Bei 46 % Schnee steht der Player auf **6 / 4 / 3**, das Target auf **5 / 3 / 3**. Noch wichtiger als diese Nummern ist die gezeichnete Fläche. Beim Player erreichen die drei Schichten bereits **56 / 88 / 47 %** ihrer eigenen nach Deckkraft gewichteten Fläche bei Vollbelegung, beim Target **53 / 57 / 47 %**. Am PlayerFrame sind die Taschen schon früh sehr dominant. Eine kleine windgeschützte Tasche darf früher voll sein. Die lange Vorderkante über der Schulter soll dabei die Höhe der benachbarten Decke respektieren.

Auch die Detailgröße unterscheidet sich. Beim Player verteilt S02 256 × 128 Texel auf 198 × 99 UI-Einheiten, S03 512 × 256 auf 204 × 84 und die Innenlippe 256 × 128 auf 193 × 65. Ein identischer Pinselradius in Bildpixeln erzeugt so verschiedene Kanten. Alle Breiten und das Schneekorn sollten im gemeinsamen Bezugssystem des Rahmens definiert werden.

## 2. Der erste Tauimpuls im Vergleich

Ein Modelllauf mit Seed **6257** beginnt mit 9,5 s starkem Schneefall bei −12 °C und wechselt dann in einen Innenraum bei +20 °C. Erst bei 11,5 s wird die Oberfläche wärmer als 0 °C. Zwischen 11,4 und 11,5 s sinkt die Schneemenge von **46,0709 % auf 46,0666 %**. Trotzdem wechseln an **jedem** Rahmen neun der zehn zuvor sichtbaren statischen Texturen den Pfad. Es wechseln sieben Eis- und Reiflagen sowie die beiden inneren Schneelagen. Der Wasserfilm kommt hinzu. S02 bleibt am Target bis 12,7 s, am Player bis 13,9 s im Wachstumsbild.

**Gegenprobe.** Für jeden Messpunkt wurden ausschließlich die drei Schneelagen durch ihre Wachstumsbilder bei der jeweils verbleibenden Menge ersetzt. Die Eis- und Wasserlagen bleiben in beiden Reihen identisch. Gezählt sind Bildpunkte, die sich gegenüber dem vorhergehenden Bild **derselben Reihe** deutlich ändern.

| Moment | Aktuell | Gegenprobe | Aussage |
| --- | ---: | ---: | --- |
| Player · 11,5 s | 23.682 | 4.105 | 83 % weniger Änderungen beim ersten Tauimpuls |
| Target · 11,5 s | 15.474 | 6.307 | 59 % weniger Änderungen beim ersten Tauimpuls |
| Player · 28,0 s | 6.968 | 10.220 | Beim Übergang zu kleinen Resten springt die Probe stärker. |
| Target · 17,1 s | 8.566 | 9.147 | Auch hier ist ein späterer Stufenwechsel stärker. |
| Player · letzte Schneereste bei 107,4 s | 4.409 | 8.974 | Die erste Wachstumsstufe ist zu kräftig als letztes Taubild. |

**Schlussfolgerung.** Formkontinuität hilft sofort. Ein einfaches Rückwärtsabspielen verschiebt einen Teil des Problems in die letzte Phase. Die Taureihen bleiben deshalb erhalten. Sie sollen das Nasswerden, den Rückzug der dünnen Kanten und zum Schluss einzelne dunklere Reste zeigen. Die Zahlen messen Bildänderung auf einem festen Hintergrund. Sie sind weder eine CPU-Messung noch ein Qualitätswert.

Beim Vollbild teilen sich viele Reihen schon heute dasselbe letzte Bild für beide Richtungen. Wer nur aus voller Schneedecke in einen warmen Raum wechselt, übersieht den wichtigsten Fehlerfall.

## 3. So soll die Oberfläche aussehen

### Eine Kante bekommt genau eine sichtbare Kontur

| Ort | Gestalterische Vorgabe | Ausführung in den Teilpaletten |
| --- | --- | --- |
| Bogen und Schulter | Die obere Kuppe folgt dem Ring, senkt sich an der Schulter und läuft als breiterer, flacher Rücken auf der Leiste weiter. Am Übergang darf die Richtung der Kante keinen Knick machen. | S02 trägt die beleuchtete Oberseite. S03 füllt den Zwickel darunter. Im Kontaktbereich verliert S03 seine eigene obere Glanzlinie. |
| Leisten und Ecken | An einer Ecke quillt ein dickeres Polster über das Metall. Auf der Gegenseite reichen einzelne Körner. Zwischen beiden bleibt die Leiste über längere Strecken frei. | Die Innenlippe übernimmt nur den nach innen umgeschlagenen Teil. Die zweite und dritte Leiste bekommen kleine versetzte Ablagerungen an plausiblen Fugen. Keine drei gleich hohen Bögen untereinander. |
| Reif unter Schnee | In feinen Lücken sind blaugraue Kristalle sichtbar. Unter dichtem Schnee verschwindet der helle Reifrand. Beim Tauen werden dieselben Kristalle an derselben Stelle wieder frei. | Reif, Glasur und Porträtreif haben eigene Masken. Den Kontakt durch die Deckung der aufliegenden Schneepixel und eine abgestimmte Unterseite herstellen. Bei reinem Frost bleibt der Metallrand ohne Schneelage schlüssig. |
| Unterkante und Zapfen | Ein langer klarer Zapfen und wenige kleinere Spitzen bilden einen Schwerpunkt. Dazwischen bleibt Metall sichtbar. Die Spitze hängt lotrecht, auch am Bogen. | Der Ansatz ist eine Aussparung in der kurzen Eisfranse. Nur die Einzelspitze belegt diese Stelle. Bruchrest, Splitter und späterer Tropfen verwenden denselben Ursprung. |
| Wasser | Die weiße Spitze wird erst rund und dunkler. Eine schmale Reflexkante bleibt um die feuchte Stelle. Wasser folgt der Vertiefung, die sich bereits im Schnee abzeichnete. | R05 gestaltet den nassen Schneerest, R04 den aktiven Abfluss und R03 den verbleibenden Film. Nasse Stellen können nach dem letzten Kristall weiter trocknen. |

**PlayerFrame** · Den [198 × 71 großen Anker](art/PlayerFrame-Winter/master.json) mit Ringmitte (36 / 35) verwenden. In V01 den Verlauf über x = 24–61 bis in die Schulter bei x = 62–77 als eine Form zeichnen. Die helle Linie gehört nach oben, der blaugraue Schatten an die Unterseite. Die Ecken bei x = 186–192 erhalten einen einzigen unregelmäßigen Umschlag. Die [drei möglichen Ansätze](../Skycoat_Palettes/Blizzard/PlayerFrameWinterData.lua#L12) der langen Spitze bleiben bei (44 / 63,5), (85 / 56) und (187 / 56). Augen, Stufenplakette und Schrift bleiben frei.

**TargetFrame** · Die [194 × 68 große C60-Referenz](art/TargetFrame-PortraitOn-C60/reference.json) hat den Ring rechts bei (157,5 / 32,5). Den Übergang der rechten Schulter im Bereich x = 116–140 direkt auf diesem Profil ausarbeiten. In V02 liegt die große Last links. Die Innenlippe beidseits der Windlücke weich auslaufen lassen, anschließend erst wieder im Kontakt mit der nächsten Bank beginnen. Der rechte Ring bleibt schmal. Der separate Zapfen bleibt am [Ansatz (22 / 53,5)](../Skycoat_Palettes/Blizzard/TargetWinterData.lua#L7). Bei belegtem Raum unter dem Target gelten weiterhin [kompakte Franse und ausgeblendete tiefe Lagen](../Skycoat_Palettes/Blizzard/TargetWinter.lua). Ein Wechsel der Auren oder der Zauberleiste darf die obere Decke nicht neu auslosen.

### Gemeinsamer Master für die Anschlüsse

1. **Auf der Studio-Referenz arbeiten.** Den Anker `FrameTexture` als gemeinsames Koordinatensystem verwenden. Im Master wächst x nach rechts, y nach unten. Das Vorzeichen für WoW nur bei der Übersetzung in die Layerposition wechseln. Player und Target haben getrennte Vorlagen, Schutzflächen und Anker.
2. **Je Motiv zuerst die Gesamtform festlegen.** Auf einer gemeinsamen Arbeitsfläche die Auflagekante, Höhen des Schneerückens, Windlücken, geschützte Textbereiche, Bruchlinien, Zapfenansätze und Abflussstellen als editierbare Hilfsebenen markieren. Für das erste Muster mit vier Arbeitspixeln je UI-Einheit beginnen. Die eigenständigen Materialmaster bleiben bearbeitbar.
3. **Die Masse an jedem Ort festlegen.** Für eine Kuppe, eine Tasche und eine dünne Fahne je einen Beginn des Wachstums und einen Zeitpunkt des Freilegens malen. Die Verteilung darf asymmetrisch sein. Nur die Kontaktlinie und die direkt verbundenen Pixel müssen auf beiden Seiten dieselbe Zuordnung haben. Die gemeinsame Lichtquelle liegt links oben, die Unterkante bleibt kühler und weicher. Dasselbe Korn an denselben Rahmenkoordinaten verwenden, damit die Textur beim Wechsel der Stufe nicht wandert.
4. **Beim Export in Lagen zerlegen.** Als ersten Richtwert eine Kontaktzone von 1–2 UI-Einheiten testen. Den gemeinsamen Rand dort einmal zeichnen. Die vordere Lage darf weich auslaufen, die darunterliegende trägt den verbleibenden Anteil. Bei gleicher Farbe und normaler Alpha-Mischung gilt `aGesamt = aVorn + (1 − aVorn) × aHinten`. Bei 0,8 Zieldeckung und 0,5 Vordergrund muss die hintere Lage 0,6 beitragen. Zweimal 0,8 ergäbe 0,96 und damit einen ungewollt dichten Streifen. Diese Aufteilung gilt nur für die gemeinsam gestaltete Schneefläche. Eis ist ein eigenes Material.
5. **Pro Effektstärke zusammensetzen und prüfen.** Die Basis muss ohne die optionale Innenlippe vollständig sein. Nur den über die Basis hinausgehenden Umschlag und zusätzliche Details der immersiven Stufe zuweisen. Falls die Aufteilung eine andere Unterlage braucht, eine vorbereitete Variante im selben Platz wählen. Erst zum Schluss auf die Zielraster verkleinern. Farbwerte ins transparente Padding fortführen, Alpha dort null lassen. Im endgültigen Raster auf hellem und dunklem Grund nachmessen.

## 4. Wachstum, Wärme und erneutes Gefrieren

| Zustand | Wahrnehmbarer Verlauf | Regel für den Bildwechsel |
| --- | --- | --- |
| Kalt und trocken | Schmaler Reif am Metall, keine künstliche Schneekappe | Reif darf ohne Schnee bestehen. Der freie Platz für spätere Ablagerungen bleibt sichtbar. |
| Erste Flocken | Kleine Gruppen in geschützten Zwickeln, dünne Körnung auf dem Ring | Nur die für diese Menge vorgesehenen Orte decken. Die Innenlippe beginnt an bereits belegten Kontaktstellen. |
| Aufbau | Gruppen wachsen zusammen. Am höchsten Punkt wird die Kuppe breiter, dann hängt ihre Vorderseite über. | Die Decke gibt an jedem Kontakt die maximal tragbare Höhe vor. Lokale Taschen abseits des Kontakts haben eigene Schwellen. |
| Gefrorene Ruhe | Die Kante bleibt stabil, Eis kann am vorhandenen Ansatz wachsen. | Gleiches Motiv und gleiche Schneekontur bei unveränderter Masse. Kein periodischer Austausch in kalten Passagen oder bei bloßem Wetterwechsel. |
| Erste Wärme | Glanz und dunklere Poren erscheinen zuerst. | Ohne überschrittene Massenschwelle bleibt die Kontaktkontur gleich. Vorhandener Film oder eine farblich abgestimmte Nassfassung übernimmt den Glanz. |
| Schmelze | Dünne Spitzen ziehen sich zuerst zurück, danach die Schulter. Geschützte Ecken halten länger. | Beim nächsten gemeinsamen Schritt wird die neue Außenkante samt Anschluss gewählt. Freigelegter Reif erscheint an seinem bisherigen Ort. Die nasse Form darf bei sinkender Masse keine neue trockene Kuppe erzeugen. |
| Rest und Wasser | Kleine, durchbrochene Inseln gehen in Film und einzelne Tropfen über. | Die letzte Taustufe separat gestalten. Beim Sprung auf null soll nur wenig sichtbare Schneefläche übrig sein. Wasser trocknet eigenständig. |
| Wiedergefrieren | Die übrig gebliebene Form friert ein. Aus Nässe kann Glasur werden. | Kälte allein füllt keine Lücken. Erst tatsächlicher Zuwachs erweitert die Schneedecke. Nach vollständigem Abbau darf die nächste Ablagerung ein neues Motiv ziehen. |

**Wechsel zurück in die Kälte.** In einer separaten Kontrolle mit 38 % Schnee und 43,5 % Reif wechselten beim Ausschalten des Tausignals alle drei Schneereihen beider Rahmen wieder auf Wachstumsbilder, obwohl kein neuer Schnee hinzugekommen war. Dafür wurde das Signal direkt gesetzt. Der Versuch isoliert die Auswahl der Bilder und macht keine Aussage darüber, wie schnell ein Raum im Spiel auskühlt.

**Bruch als Sonderfall.** S04, I04 und I05 behalten ihren vorbereiteten Ablauf. An der Schnittlinie müssen Rest und Fragment bei Nullversatz das letzte Rissbild ergeben. Eine mit dem Fragment verbundene Innenlippe darf den freigelegten Spalt danach nicht mehr ausfüllen. Entweder liegt sie außerhalb des Schnitts oder der Export liefert einen passenden Rest. Beim Player sind die S04-Ausgangsstufen 9–12, beim Target 7–9. Die derzeitige [Wiederaufbauprobe](../Skycoat/Profiles/Blizzard/ProfileClasses.lua#L193) geht von einer neunstufigen Reihe aus. [Target](../Skycoat_Palettes/Blizzard/WinterLayers.lua#L94) registriert drei Reparaturbilder, die [Player-Decken](../Skycoat_Palettes/Blizzard/PlayerFrameSnow.lua) haben keine entsprechende `rebuild`-Liste. Der Anschluss an erneuten Aufbau ist für jeden Pilotfall gesondert nachzuweisen. Den Zustand der Bruchstelle zuerst auswerten, danach die passende Restmenge und den Nässegrad.

## 5. Technische Umsetzung mit dem bestehenden Lua-Renderer

### Zuerst über Grafik und Export lösen

- Die [Player-Decke](art/PlayerFrame-S02/master.json), [Winterdetails](art/PlayerFrame-Winter/master.json), [Target-Motive](art/TargetFrame-PortraitOn-C60/Winter/master.json) und [Immersiv-Lagen](art/ImmersiveHUD/master.json) erhalten beim Export dieselben Hilfslinien für die jeweilige Kontaktstelle. Das gemeinsame Bezugssystem ist der Rahmen, unabhängig von unterschiedlichen Texturboxen. Die bestehenden Exporte für [S03 und Eis](../dev/export_playerframe_winter.mjs), [R05](../dev/export_playerframe_surface.mjs), [Target](../dev/export_target_winter.mjs) und [Innenlagen](../dev/export_immersive_hud.mjs) müssen diese Grenzen gemeinsam auswerten.
- Für jede berührende Schneelage alle Intervallgrenzen der vorhandenen Reihen sortieren. Pro Intervall nur die Kombination der drei sichtbaren Bilder prüfen. Beim Player ergeben 12, 7 und 6 Stufen **18 positive Intervalle**. Beim Target ergeben 9, 5 und 6 Stufen **16 positive Intervalle**. Das reicht für eine lückenlose Prüfung je Richtung und Motiv ohne alle Kombinationen künstlich durchzuspielen. Den leeren Zustand, Richtungswechsel mitten im Intervall und Bruchzustände separat prüfen.
- Pro Motiv festlegen, welche Kontakte identisch sind. Die [Innenlagen](../Skycoat_Palettes/Blizzard/Immersive.lua#L4) sind heute bewusst unabhängig von Motiv und Bruch. Diese Unabhängigkeit nur dort aufheben, wo die gezeichnete Fläche tatsächlich über eine gemeinsame Kante läuft. Feste Taschen an der Unterkante können mehrere Motive teilen. Die V02-Windlücke braucht eine passende Innenlippe. Gleiche Bilder auf denselben Pfad verweisen lassen. So entfällt ein kompletter Satz aus Schneemotiv × Porträtreif × Zapfenansatz × Intensität.
- Beim Export die fertigen RGBA-Bilder in tatsächlicher Zeichenreihenfolge zusammensetzen. Kontur und Helligkeit an jeder Kontaktstelle mit der durchgehenden Vorlage vergleichen. Farbkorrektur, Korn, Kontaktzone und Freiräume gehören in die Dateien. Eine zusätzliche deckende Schicht über dem fertigen HUD würde den Zugang zu den einzelnen Materialien verlieren.

### Kleine, gezielte Änderungen an der Wiedergabe

1. **Motiv vererben.** [`activeSnowCover`](../Skycoat/Engine/ProfilePlayback.lua#L868) entscheidet wie bisher einmal je Ablagerung. Die gewählte Decke bestimmt, welche vorbereiteten Anschlussbilder die vorhandenen S03- und Lip-Plätze nutzen. Als Erweiterung genügt eine optionale Zuordnung vom Deckenindex zur passenden Bildreihe. Für gleiche Anschlüsse bleibt die gemeinsame Reihe. Die Auswahl der Porträtmuster und Zapfen darf unabhängig bleiben, solange deren Ansätze kompatibel sind. Zielwechsel, Einblenden der dritten Effektstufe und neue Auren ändern das Motiv nicht.
2. **Die verbundene Schneefläche gemeinsam auswählen.** Vor dem Zeichnen der festen Lagen für das Profil Motiv, Bruchrest und aktuelles Mengenintervall bestimmen. Den Erhalt des letzten Bilds auf die verbundenen Schneelagen ausweiten. Beim ersten Richtungswechsel innerhalb desselben Intervalls die belegte Kontaktfläche erhalten. Beim nächsten Grenzübertritt nur die Reihen fortschalten, deren vorbereiteter Anschluss sich geändert hat. Eine feste Tasche an einer entfernten Kante darf ihr eigenes Intervall behalten.
3. **Beispiel für 46 % → warm → 43 % → kalt.** Zuerst bleibt beim Player die Kombination 6 / 4 / 3 räumlich erhalten. Bei 43 % liegt noch keine niedrigere Player-Stufe vor. Beim Target wechselt die Decke bereits bei 4/9 auf die vierte Stufe. Seine innere Kante muss zu dieser Form passen. Wird es jetzt kalt, bleibt die erreichte Form stehen. Ein Wechsel zu trockenerer Färbung darf weder das frühere Volumen noch einen abgelösten Teil wiederherstellen.
4. **Beide Richtungen absichern.** Die letzte gültige Kontur je Profil, Deckenkennung und Bruchzustand merken. Ein Richtungswechsel allein darf den Umriss nicht ändern. Nach einer größeren Zeitlücke direkt zum gültigen Zustand springen. Beim erneuten Binden die Form aus dem noch gültigen Ablagerungszustand wiederherstellen. Wo das nicht möglich ist, müssen die vorbereiteten Wachstums- und Taubilder derselben Stufe am Kontakt übereinstimmen. Bei Menge null die Zuordnung verwerfen. Ein Wetterwechsel allein löscht sie nicht.
5. **Vorhandenen Takt nutzen.** [`ProfileDriver`](../Skycoat/Engine/ProfileDriver.lua#L300) verwendet bereits den Schnitt der gültigen Mengenintervalle. Die gekoppelte Auswahl meldet dieselben Grenzen `(untere, obere]` zurück. Motivwechsel, Bruch, Reparatur und frische Bindung müssen den gespeicherten Zustand gezielt erneuern. Ein gebündelter Entscheid bedeutet keinen gemeinsamen Zwangswechsel aller Texturen. Unveränderte Pfade erhalten keinen erneuten Texturaufruf.
6. **Materialien unabhängig lassen.** [`ProfileWeather`](../Skycoat/Engine/ProfileWeather.lua#L37) liefert Schneemenge, Frost, Eis, Nässe und Tauwasser. [`ProfileClasses`](../Skycoat/Profiles/Blizzard/ProfileClasses.lua#L209) wertet diese bereits getrennt aus. Die Gestaltung verbindet deren Kontaktpunkte. Trockener Reif braucht keine Schneedecke, Gefrieren von Wasser erzeugt keine neue Schneeauflage. Die [bestehende Abschwächung](../Skycoat/Engine/ProfilePlayback.lua#L670) betrifft nur ausgewählte Eis- und Glasurlagen. Erst mit den neuen Masken prüfen, ob sie lokal zu dunkel wirkt. Keine zusätzliche pauschale Abdunkelung des ganzen Rahmens.

**Kostenrahmen für den Versuch.** Keine weiteren dauerhaft sichtbaren Texturplätze, kein neues `OnUpdate`, keine zusätzlichen Wettertakte, keine Laufzeitabfrage der Rahmengeometrie und keine Pixelanalyse in Lua. Nur beim Binden, beim Wechsel des Motivs oder einer relevanten Stufe nachschlagen. Native FlipBooks für tatsächliche Bewegungen wie Abrutschen, Abbrechen und Tropfen behalten. Ein laufender Film für die ruhende Schneedecke würde auch bei konstanter Masse Arbeit erzeugen. Anzahl unterschiedlicher TGA-Dateien, zusätzliche Bytes im Grafikpaket und Zahl der tatsächlichen Texturwechsel separat gegen den Ausgangsstand messen.

## 6. Reihenfolge und Abnahme

| Schritt | Ergebnis | Woran die Abnahme erkennbar ist |
| --- | --- | --- |
| 1 · Player V01, S02 | Gemeinsamer Master und eine überarbeitete obere Decke im Zusammenspiel mit den bestehenden Nachbarlagen | Am Ring und der Schulter ist eine durchgehende Kuppe erkennbar. Schutzflächen bleiben frei. |
| 2 · Player V01, S03 und Innenlippe jeweils separat | Abgestimmte Anschlüsse für Aufbau, Ruhe und Tauen | Eine Lichtkante je Kuppe. Keine vorauseilende zweite Krone. Bei der Basisstufe fehlt kein tragender Teil. |
| 3 · Player V01, Reif und Eis | Eindeutige Ansätze für Spitzen, Glanz und Abfluss | Schnee aus, Eis aus und reiner Frost funktionieren einzeln. Nach Bruch bleiben weder ein schwebender Ansatz noch ein verdeckter Spalt. |
| 4 · Target C60 V02 | Dasselbe Verfahren auf dem eigenen rechten Porträt | Die linke Masse bleibt schwer, die Windlücke bleibt offen. Beim Wechsel zum kompakten Fuß verändern sich Schulter und Decke nicht. |
| 5 · Weitere Motive | Nach Freigabe der jeweiligen Referenz auf die übrigen Varianten übertragen | Jede Kombination aus Motiv und Anschluss besteht den Vergleich mit dem Gesamtmaster. |

Für jede Produktionsiteration ein Layout und eine Effektfamilie gemäß [Abarbeitungsliste](Skycoat-Wetterpaletten-Matrix.md) bearbeiten und die Referenzvariante im Client abnehmen. Der gemeinsame Kontaktbogen darf alle angrenzenden Lagen zeigen. Die Reihenfolge oben ist ein Vorschlag für die nächsten Iterationen.

**Prüfbare Ziele für den ersten Entwurf**

- **Kontakt.** Innerhalb der markierten Auflageflächen darf zwischen zwei angrenzenden Stufen keine neue ungewollte Lücke entstehen. Als Startwert höchstens 0,5 UI-Einheiten Versatz der gemeinsamen Kontur im Referenzraster testen. Absichtliche Windlücken separat markieren und frei halten.
- **Richtungswechsel.** Bei fester Menge und unverändertem Bruchzustand dürfen die verbundenen Schneeflächen beim Wechsel warm ↔ kalt keine sichtbare neue Insel erzeugen. Die zusammengefügte Schneemaske bei 50 % Alpha vergleichen. Glanz und Wasser getrennt auswerten. Als erstes Messziel die Anzahl deutlich geänderter Bildpunkte beim frühen Tauimpuls auf beiden Rahmen mindestens halbieren und spätere Spitzen einschließlich des letzten Rests gegenprüfen.
- **Verlauf.** Kalte Ruhe, trockener Frost ohne Schnee, 25 / 46 / 75 / 100 % Schnee, kurzer Wärmeimpuls mit Rückkehr in Kälte, vollständige Schmelze, erneuter Schnee und kalter Innenraum. Bei sinkender Masse darf die verbundene Schneefläche außerhalb markierter Ablösungen nicht wachsen. Bei leerer Schneelage darf Wasser zurückbleiben.
- **Bruch.** Das letzte Rissbild mit Rest plus Fragment bei Nullversatz auf hell und dunkel vergleichen. Den Bewegungsweg, das Tauen des Rests und späteren Wiederaufbau gesondert prüfen. Im Target zusätzlich mit Zauberleiste, Ziel des Ziels und Auren unter dem Rahmen prüfen.
- **Laufzeit.** `python tests/run.py`, `node tests/assets/immersive_hud.mjs` und `node tests/assets/target_winter.mjs` nach der Implementierung ausführen. Ruhende Stufen, geänderte Klassenfrequenzen, die beiden Geschwindigkeiten bei 0 %, Umschalten der Intensität, Ausblenden, erneutes Binden und Reload prüfen. In WoW mit UI-Skalen 0,75 und 1,00 dieselbe Szene und dieselbe native Leistungsmessung wiederholen. Keine neuen Geometrie- oder Texturaufrufe bei unverändertem Zustand.

## 7. Datengrundlage und Grenzen

Die Untersuchung verwendet die [Lua-5.1-Testumgebung](../tests/fixtures/player_winter_fixture.lua), die Reihenfolge der sichtbaren statischen Texturen und die [Offline-Vorschau](../dev/previews/profile_preview.mjs) auf den Studio-Referenzen aus Build 71346. Gemessen wurden der normale PlayerFrame und das normale TargetFrame C60 ohne Belegung der Unterkante, Effektstufe Immersiv, Brüche aus. Bewegte FlipBooks und Partikel waren für die Bildmessung ausgeblendet. Das Target-Porträt ist in der Studio-Vorlage leer. Die Lesbarkeit mit einem bewegten Porträt bleibt im Spiel zu prüfen.

- **Wärmewechsel.** `A.newWeatherState(6257)` mit `A.advanceWeather(s, 0, kind, 3, 1, 0.1, false, air)` fortschreiben. 95 Schritte `snow` bei −12 °C, danach `indoors` bei +20 °C bis zur Modellzeit 151 s. Nach jedem Schritt `A.profileRenderer:update(s, t + 10, t, true, 1)` auswerten. Für die Gegenprobe aus einem zweiten Durchlauf mit gleicher Menge und gleichem Motiv nur die drei Schnee-Wachstumsbilder beziehen. In der Vergleichsansicht sind ab 11,4 s die 27 Messpunkte inklusive Ausgangs- und Endzustand enthalten.
- **Zweite Sequenz.** 150 s Schnee, dann 120 s warmer Innenraum, 112 ausgewählte Zustände. Für den Motivvergleich bei voller Belegung lauten die Seeds beim Player V01–V05 `6257, 6258, 6260, 6261, 6262` und beim Target V01–V04 `6257, 6258, 6261, 6259`.
- **Flächen.** Für den Füllgrad je Schicht die Summe der normierten Alphawerte mit dem Flächenanteil eines Texels in UI-Einheiten und der Deckkraft multiplizieren. Durch den Wert des eigenen Vollbilds teilen. Für Überschneidungen Alpha bilinear im gemeinsamen Raster mit Schrittweite 0,25 UI-Einheiten abtasten. Als belegt gilt Alpha größer als 0,20. Die Windlücke vergleicht belegte Spalten der Innenlippe von y = 5,4 bis 15,4 mit der Belegung der äußeren Decke.
- **Bildwechsel.** Volle Vorschau bei rund 3,6 Pixeln je UI-Einheit, Player 896 × 544 und Target 1024 × 560. Ein Pixel zählt einmal, wenn wenigstens ein RGB-Kanal um mindestens 24 von 255 Stufen abweicht. Die absoluten Werte gelten für diesen Hintergrund, diese Skalierung und diesen Seed. Die zusätzliche Hervorhebung in der Vergleichsansicht fließt nicht in die Messung ein.

Die Ziele für die Ingame-Abnahme und die native CPU-Messung bleiben offen.
