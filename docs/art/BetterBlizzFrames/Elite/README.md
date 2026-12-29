# Starter und Bodify mit Elite Texture

[BBF-Übersicht](../README.md) · [Vier Studio-Exporte, sieben Aufnahmen und zwei Pixelprüfsummen](reference.json) · [Ebenen und Phasen](master.json) · [Kontaktlinien](contacts.json)

Die Live-Messungen stammen aus WoW Forever 71619 mit BBF 2.2.5. Alle vier zeigen den silbernen Rare-Drachen auf dem Spieler oder dem eigenen Ziel. Die anderen Formen stammen aus den Alpha-Konturen des gleichen Client-Atlas. Die verfügbaren Messungen bestätigen ihre Form nur für Silber direkt im HUD.

| BBF-Modus | Atlas nach `UI-HUD-UnitFrame-Target-PortraitOn-Boss-` | Spieler | Eigenes Ziel |
| --- | --- | --- | --- |
| 1 · Silber | Rare-Silver | 100 × 100 bei (0, 0) | 100 × 100 bei (132, −1) |
| 2 · Silber mit Flügel | Gold-Winged, entsättigt | 110 × 91 bei (−13, 5) | 110 × 90 bei (133, 4) |
| 3 · Gold mit Flügel | Gold-Winged | 110 × 91 bei (−13, 5) | 110 × 90 bei (133, 4) |
| 4 · Gold | Gold | 100 × 100 bei (0, 0) | 100 × 100 bei (132, −1) |

Die Koordinaten zählen vom linken oberen Rand des 232 × 100 großen Elternrahmens nach rechts und unten. BBF setzt die Positionen über `PlayerElite` und `UpdateSelfEliteBossTexture`. Der [Adapter](../../../../Skycoat_BetterBlizzFrames/BetterBlizzFrames.lua) liest die gemessene Position relativ zur jeweils aktiven Leiste. Die [Auflagen](../../../../Skycoat_BetterBlizzFrames/BBFProfiles.lua) ersetzen den normalen Porträtbogen. Der Spieler spiegelt die gesamte Textur mitsamt transparentem Rand. Das eigene Ziel behält die Originalrichtung. Der Reif auf dem Porträt und die geraden Auflagen verwenden eigene Anker.

Bei Bodify fehlen beide Basisgrafiken in der Studio-Vorschau. Die Kontur der Verzierung ist vollständig vermessen. Für die geraden Kanten gelten die vorhandenen [Big-Messungen für den Spieler](../Forever-Big/studio-export-player.json) und [das Ziel](../Forever-Big/studio-export-target.json). Das Symbol des Bodify-Ziels liegt im HUD auf einer höheren Ebene. Die Aufnahmeprüfung ersetzt keine Abnahme im laufenden Spiel.

Für Player Big bleiben die beiden Live-Aufnahmen privat. Die JSON-Dateien enthalten die Auflösung, die gerundeten Grenzen und SHA-256 der Quelle sowie der dekodierten RGB-Werte innerhalb des Messbereichs. Sie enthalten keine Bilddaten. Eine erneute Pixelprüfung benötigt die Originale und denselben JPEG-Decoder.

## Materialien und Prüfung

Die Zielkontur hat eine transparente Arbeitsfläche von 256 × 256 Pixeln ab (−8, −12) mit zwei Pixeln pro UI-Einheit. Jede Form verwendet dieselben Anker in allen 36 Bildern. Schnee wächst in zehn Stufen, Eis in sechs und der Regenfilm in vier. Sand verwendet für trockene und nasse Oberflächen je acht Stufen. Beim Schmelzen oder Abtragen sinkt die Materialmenge entlang derselben Kontur. Die Leiste liefert die gemeinsamen Partikelanimationen.

Im Projektstamm erzeugt `node dev/export_bbf_elite.mjs` die 108 RLE-Texturen und die Registrierung. Für eine neue Vermessung erwartet `node dev/measure_bbf_elite.mjs <alpha.raw>` den lokal dekodierten Alphakanal der Datei 8244544 als 512 × 512 Bytes, zeilenweise ab links oben. Die Spielgrafik bleibt außerhalb des Addons.

`node --test tests/assets/bbf_elite.mjs` prüft die öffentlichen Aufnahmen, die Registrierung der beiden Player-Big-Prüfsummen, alle Phasen, den Abstand zur Stufenplakette und die Texturgrenzen. [Der Lua-Test](../../../../tests/integrations/bbf/profile_bbf_elite.lua) prüft beide Seiten, die Spiegelung, Leistenpositionen, Pixelrundung und den Wechsel über Sichtbarkeit und Deckkraft. Im Spiel helfen `/skycoat bbf` und die drei Ausgaben `BBF elite silver`, `BBF elite winged` und `BBF elite gold` beim Zuordnen.
