# BetterBlizzFrames · Spieler und Ziel

[Vorlagenübersicht](../README.md) · [Dateien, Prüfsummen und Messboxen](reference.json) · [BBF-Adapter](../../../Skycoat_BetterBlizzFrames/BetterBlizzFrames.lua) · Refs #44

**28. Dezember 2026** · BetterBlizzFrames v2.2.5 · Forever UI Studio 1.2.0 · WoW Forever 1.60.1, Build 71619, enUS · 3840 × 2160 px · UI-Skala 0,640 · Vorschau 100 %

## Aufnahmen und Messprofile

Für **Starter und Bodify mit Elite Texture** liegen [vier weitere Live-Messungen und neun Originalbilder](Elite/README.md) vor. BBF zeichnet den Drachen dort auf einer separaten Textur über dem Porträt.

Der Variantenname öffnet die grüne Gesamtansicht mit **Feron** links und **Shadowclaw** rechts. Die Farbverweise öffnen isolierte Aufnahmen. Alle 33 JPEGs liegen unverändert unter ihrem WoW-Dateinamen vor. Die Uhrzeit im Dateinamen ist Ortszeit (UTC+1). `capturedAt` im Export ist UTC und bezeichnet die Vermessung, die vor dem Screenshot liegen kann.

| Gemeinsame Aufnahme | Spieler | Spieler-JSON | Ziel | Ziel-JSON |
| --- | --- | --- | --- | --- |
| [Classic](Classic/WoWScrnShot_122826_102323.jpg) | [Weiß](Classic/WoWScrnShot_122826_102311.jpg) · [Schwarz](Classic/WoWScrnShot_122826_102310.jpg) · [Grün](Classic/WoWScrnShot_122826_102306.jpg) | [bbfPlayer.classic](Classic/studio-export-player.json) | [Weiß](Classic/WoWScrnShot_122826_102328.jpg) · [Schwarz](Classic/WoWScrnShot_122826_102327.jpg) | [bbfTarget.classic](Classic/studio-export-target.json) |
| [Classic Elite](Classic-Elite/WoWScrnShot_122826_102421.jpg) | [Weiß](Classic-Elite/WoWScrnShot_122826_102426.jpg) | [bbfPlayer.elite](Classic-Elite/studio-export-player.json) | [Weiß](Classic-Elite/WoWScrnShot_122826_102433.jpg) · [Schwarz](Classic-Elite/WoWScrnShot_122826_102432.jpg) | [bbfTarget.elite](Classic-Elite/studio-export-target.json) |
| [Classic Rare](Classic-Rare/WoWScrnShot_122826_102510.jpg) | [Weiß](Classic-Rare/WoWScrnShot_122826_102515.jpg) | [bbfPlayer.rare](Classic-Rare/studio-export-player.json) | [Weiß](Classic-Rare/WoWScrnShot_122826_102522.jpg) · [Schwarz](Classic-Rare/WoWScrnShot_122826_102521.jpg) | [bbfTarget.rare](Classic-Rare/studio-export-target.json) |
| [Forever Big Health Bar](Forever-Big/WoWScrnShot_122826_102611.jpg) | [Weiß](Forever-Big/WoWScrnShot_122826_102616.jpg) | [bbfPlayer.big](Forever-Big/studio-export-player.json) | [Weiß](Forever-Big/WoWScrnShot_122826_102624.jpg) · [Schwarz](Forever-Big/WoWScrnShot_122826_102623.jpg) | [bbfTarget.big](Forever-Big/studio-export-target.json) |
| [Forever XL Health Bar](Forever-XL/WoWScrnShot_122826_102739.jpg) | [Weiß](Forever-XL/WoWScrnShot_122826_102746.jpg) · [Schwarz](Forever-XL/WoWScrnShot_122826_102745.jpg) | [bbfPlayer.xl](Forever-XL/studio-export-player.json) | [Weiß](Forever-XL/WoWScrnShot_122826_102751.jpg) | [bbfTarget.xl](Forever-XL/studio-export-target.json) |
| [Forever No Portrait](Forever-NoPortrait/WoWScrnShot_122826_102826.jpg) | [Weiß](Forever-NoPortrait/WoWScrnShot_122826_102831.jpg) · [Schwarz](Forever-NoPortrait/WoWScrnShot_122826_102830.jpg) | [bbfPlayer.noPortrait](Forever-NoPortrait/studio-export-player.json) | [Weiß](Forever-NoPortrait/WoWScrnShot_122826_102836.jpg) | [bbfTarget.noPortrait](Forever-NoPortrait/studio-export-target.json) |
| [Forever No Portrait · Pixel Border](Forever-NoPortrait-PixelBorder/WoWScrnShot_122826_102919.jpg) | [Weiß](Forever-NoPortrait-PixelBorder/WoWScrnShot_122826_102924.jpg) | [bbfPlayer.pixel](Forever-NoPortrait-PixelBorder/studio-export-player.json) | [Weiß](Forever-NoPortrait-PixelBorder/WoWScrnShot_122826_102930.jpg) · [Schwarz](Forever-NoPortrait-PixelBorder/WoWScrnShot_122826_102929.jpg) | [bbfTarget.pixel](Forever-NoPortrait-PixelBorder/studio-export-target.json) |
| [Retail](Retail/WoWScrnShot_122826_103003.jpg) | [Weiß](Retail/WoWScrnShot_122826_103008.jpg) | [bbfPlayer.retail](Retail/studio-export-player.json) | [Weiß](Retail/WoWScrnShot_122826_103014.jpg) | [bbfTarget.retail](Retail/studio-export-target.json) |

Die goldene, geflügelte Verzierung gehört zu **Classic Elite**, die silberne ohne Flügel zu **Classic Rare**. Studio führt `rareElite` als eigene Variante. Die als „XXL“ bezeichnete Variante heißt in Studio **XL** und hat die Kennung `xl`.

Im [Dateiverzeichnis](reference.json) bezeichnet `profileId` das vorgesehene Studio-Profil der jeweiligen Seite. Nur ein belegtes `studioExport` verweist auf eine vorhandene Messung. Die Studio-IDs sind keine registrierten Skycoat-Layouts. Für jede Seite die eigene Aufnahme verwenden.

## Anker und freie Flächen

Die Tabelle zeigt die **Vorgaben der Studio-Vorschau** aus `ForeverUIStudio/BetterBlizzFrames.lua` für die beiden 232 × 100 UI-Einheiten großen Elternrahmen. Die Werte für Retail und Pixel Border stammen zusätzlich aus `BBF.RetailSlots` und `BBF.PixelBorderDefaults.Main`. Jede Zelle nennt Größe und dann den Versatz von `TOPLEFT` zu `TOPLEFT` in UI-Einheiten. Positives X zeigt nach rechts, negatives Y nach unten. Die Textur kann transparente Ränder enthalten.

| Stil | Spieler | Ziel | Bei der Platzierung beachten |
| --- | --- | --- | --- |
| Classic, Elite, Rare | 232 × 100 (−19 / −8) | 232 × 100 (+20 / −8) | [Eigene Auflagen](Dragon/README.md) für Drachenkopf, Flügel und einzelne Zacken. Augen, Schnauze und Stufenanzeige freilassen. |
| Forever Big | 198 × 71 (+17 / −14,5) | 198 × 71 (+18 / −12,5) | `BigHealthbar-Reduced`. Lebensbalken 24 bzw. 25 hoch. |
| Forever XL | 198 × 71 (+17 / −14,5) | 198 × 71 (+18 / −12,5) | `BigHealthbar`. Lebensbalken 32 bzw. 32,5 hoch. Die obere Kante liegt höher als bei Big. |
| No Portrait | 254 × 46 (+20 / −38) | 254 × 46 (−42 / −38) | Große transparente Seitenbereiche. Namen und Stufen liegen oberhalb der Leisten. |
| Pixel Border · Leben | 130 × 22 (+86 / −41) | 130 × 22 (+16 / −41) | `healthBorder` ist auf dem Balken zentriert. |
| Pixel Border · Mana | 130 × 8 (+86 / −64) | 130 × 8 (+16 / −64) | `manaBorder` ist separat zentriert. Beide Ränder stehen je Seite einen physischen Pixel über. |
| Retail | 198 × 71 (+17 / −14,5) | 192 × 67 (+20 / −16,5) | Eigene Atlasausschnitte und Masken je Seite. Porträts 60 bzw. 58 breit. |

Für die Bildzuordnung gilt bei diesen Aufnahmen `previewOriginPx + previewPx`. `referenceLTRBpx` enthält links, oben, rechts und unten im 4K-Original auf drei Dezimalstellen. Für die spätere Ausrichtung die jeweilige Region aus `regions` verwenden. Die Gesamtbox umfasst auch Beschriftungen und transparente Flächen. Namen, Stufen, Balken, Porträts und Bedienflächen schützen.

## Porträts bei Big Health Bar und Retail

Der [Master für die Porträtränder](Portrait/master.json) enthält die Mittelpunkte und Außenradien der BBF-Texturen. Diese Maße sind unabhängig von der inneren Porträtmaske. Die Koordinaten beziehen sich auf die obere linke Ecke von `FrameTexture`, Y nach unten. Der [Exporter](../../../dev/export_bbf_portraits.mjs) verwendet einen Radius von 96 Pixeln in einer 256 × 256 großen Ebene. Die Ausrichtung erfolgt über diesen Radius. Die transparente Zugabe bietet Platz für die Schneehaube.

| Außenkante | Spieler · X / Y / Radius | Ziel · X / Y / Radius |
| --- | --- | --- |
| Forever Big Health Bar und No Name Background | 36,5 / 35,5 / 33,3 | 161,5 / 35,5 / 33,3 |
| Retail | 36,9 / 34,7 / 31,7 | 156,8 / 31,4 / 30,1 |
| Prepatch | 37,1 / 34,9 / 32,5 | 157,1 / 31,7 / 30,7 |

Die drei Reifmuster stammen aus dem [Porträtmaster](../PortraitFrost/Player/master.json). Der Export berücksichtigt die Stufenplakette aus Studio sowie die normalen und verkleinerten BBF-Positionen. Frei verschobene Plaketten werden nicht einzeln verfolgt. Die statischen Auflagen bauen sich nach Materialmenge auf und beim Tauen in umgekehrter Reihenfolge ab. Die Leisten verwenden die vorhandenen geraden Wetterflächen und Partikel. Die Porträtbögen haben keine eigenen Abrissphasen.

Die Ausgabe mit `node dev/export_bbf_portraits.mjs` im Projektstamm erneuern. [Texturtest](../../../tests/assets/bbf_portraits.mjs) und [Wiedergabetest](../../../tests/integrations/bbf/profile_bbf_rims.lua) prüfen die Pixel der Auflagen, ihre Spiegelung und den Abstand zur Stufenplakette.

## Bewegungen und Classic-Minimap

Die fünf lokalen Aufnahmen vom 29. Dezember 2026 zeigen starken Regen bei Starter, Classic, Forever, Bodify und einer vergrößerten Classic-Leiste. Starter dient als Referenz für die Standardrahmen. Die Aufnahmen zeigen den Stand vor der Korrektur. Schnee und Sand lassen sich auf den Studio-Bildern getrennt beurteilen.

- [Regen](../../../Skycoat_BetterBlizzFrames/Palettes/BBFRain.lua) trifft die obere Leiste und die Rundung oder den Drachen auf getrennten Bahnen. Classic hat seine obere Kante bei 21, Forever bei 11,5 und die reduzierte Leiste bei 19,5 UI-Einheiten ab Oberkante der Textur. Am unteren Rand ändern sich nur die Positionen der Austritte. Die Tropfen behalten die Größe und die Varianten des Spielerrahmens. Auren am Ziel sperren den unteren Abfluss. Der seitliche Wasserfilm bleibt sichtbar.
- [Schneerutsche](../../../Skycoat_BetterBlizzFrames/Palettes/BBFSlides.lua) nutzen die Bahnen der Aktionsleiste und des Minimap-Rings. Bei Classic wechselt mit der Verzierung nur die betroffene Bahn. Sand rieselt an der freien Außenkante. Die Windrichtung ändert nur den Sandflug über der Leiste.
- Die [Classic-Minimap](../../../Skycoat/Profiles/Blizzard/ProfileMinimap.lua) von BBF 2.2.6 hat eine feste Randtextur mit dem Mittelpunkt (104, 73) und dem Radius 72 im 192 × 192 großen Ausschnitt. Die Drehung des Kompasses beeinflusst die Auflage nicht. Die obere Titelleiste hat eine eigene Skalierung. Bei Titel unterhalb der Karte bleibt nur der Ring aktiv.

Die [Regenvorlage](Rain/master.json) enthält die Kontaktlinien für beide Seiten. `node dev/export_rain.mjs` schreibt die Basisbilder und die Registrierung. Für die Varianten `node dev/export_rain.mjs --motion rain`, `node dev/export_rain.mjs --motion storm` und `node dev/export_rain.mjs --motion runoff` ausführen.

Im Client bei 75 % und 100 % UI-Skala Spieler und Ziel vergleichen. Mit `/skycoat test night rain heavy` auf die erste Berührung und den Abfluss mit und ohne Zielauren achten. Mit `/skycoat test night snow heavy` und `/skycoat test day sandstorm heavy` die Auflage wachsen lassen und mehrere Ablösungen abwarten. Bei Classic zwischen normalen, seltenen und Elite-Zielen wechseln und anschließend mit `/skycoat live` zum Spielwetter zurückkehren.

## Immersive auf den BBF-Rahmen

Der Vergleich verwendet Starter als Referenz. Auf beiden Seiten sind die 20 Effektklassen aus dem nativen Profil vorgesehen. Sichtbarkeit und Bewegung hängen weiterhin von Wetter, Effektstufe, Bewegungsoptionen und belegter Aura-Zeile ab. Bei Classic bestimmt die Kontur den äußeren Rand, während Reif, innere Schneeauflage, Flocken und Schmelzwasser gemeinsam über Porträt und Leisten liegen.

Bei getrennten Leisten haben drei Teile eigene Anker.

- Die [Schnee- und Sandauflage](Forever-Big/Ledge/master.json) lässt in der Mitte Platz für den Namen. Bodify mit zusätzlichem Zielporträt erhält eine Aussparung an der inneren Schulter. Big und XL verwenden eigene Kontaktpunkte, auch bei gespiegelter Zielgrafik. Mit `node dev/export_bbf_ledge.mjs` die Phasen aus den editierbaren Ebenen erzeugen. `--fit` berechnet die Ebenen neu und überschreibt manuelle Änderungen am Master.
- Die [Innenseite](Interior/master.json) verwendet die Wachstums- und Taustufen aus dem nativen HUD. Bei verschobener Namenszeile sitzen die beiden inneren Kanten auf Gesundheit und Ressource. Der Reif am Porträt behält seine Kreisform. Nach Änderungen an den HUD-Texturen `node dev/export_bbf_interior.mjs` ausführen.
- Die [freie Ecke](Release/master.json) übernimmt die Ablösung des C60-Motivs V02. `node dev/export_bbf_release.mjs` exportiert die Kontaktfläche für beide Seiten und spiegelt jede Zelle des Spieler-Flugbogens. Die Bewegung läuft auf beiden Seiten zeitlich vorwärts. Platte und Zapfen verwenden die nativen I05- und I04-Animationen.

Die [Prüfung der Effektklassen](../../../tests/integrations/bbf/profile_bbf_parity.lua) umfasst Bewegungen, Bruchflächen und den Wechsel der Effektstufe. [Classic](../../../tests/integrations/bbf/profile_bbf_classic_full.lua) hat eine eigene Prüfung für die wechselnden Konturen. Der [Pixeltest](../../../tests/assets/bbf_interior.mjs) kontrolliert den freien Bereich um das kleine Zielporträt und die Zellgrenzen der Animationen.

## Prüfstand

Die Einzelbilder auf Weiß und die grünen Gesamtansichten liegen für alle acht Varianten vor. Acht der 16 Einzelansichten haben zusätzlich eine Aufnahme auf Schwarz. Die JPEGs dienen dem Sichtvergleich. Für Classic stammen die [Kontaktlinien](Dragon/contacts.json) aus dem Alphakanal der jeweiligen Original-PNG von BBF 2.2.5. Für Rare Elite liegt nur die Texturmessung vor.

Die 16 Messungen stammen aus Studio-Presets (`sample.mode = preview`). Studio führt Build 71619 als unbestätigt. Der [Adapter](../../effect-architecture.md#betterblizzframes) nutzt die gemessenen Grundformen für alle 15 Stile je Seite. Bei Big und XL bleibt der Porträtreif an derselben Stelle. Die obere Leiste liegt bei Big acht UI-Einheiten tiefer. Bei der gespiegelten Zielgrafik zeigt Studio eine 60 × 60 große Maske. BBF 2.2.5 versetzt im HUD das Porträt und behält die an zwei Punkten befestigte Blizzard-Kreismaske mit 59 × 59 bei.

Die automatischen Tests prüfen Erkennung, Positionierung und Wiedergabe mit nachgebildeten UI-Regionen. Der Sichtvergleich im aktiven WoW-HUD steht noch aus.
