# PlayerFrame S02 und S04 · Variante 01

Refs #5

| Feld | Stand |
| --- | --- |
| Profil | `player`, `UI-HUD-UnitFrame-Player-PortraitOn` |
| Effekt | S02, `snow` · S04, `snowlip` |
| Referenz | WoW Forever 1.60.1, Build 71346, 3840 × 2160, effektive UI-Skala 0,640, Studio-Vorschau 100 % |
| Anker | `PlayerFrame.PlayerFrameContainer.FrameTexture`, 198 × 71 UI-Einheiten |
| Leinwand | 256 × 128 px, in WoW 198 × 99 UI-Einheiten, TOPLEFT bei (0, +12) relativ zum Anker |
| Kontaktflächen | Oberer Porträtbogen und obere waagerechte Rahmenkante. Schneeüberhang nach oben. S04 sitzt am rechten Ende der Oberkante. |
| Schutzflächen | Porträt, Name, Stufenanzeige, Lebens- und Ressourcenleisten, Symbole und native Klickflächen |
| S02 Aufbau und Ruhe | Leer bei Menge 0, danach 12 Wachstumsstufen einschließlich Vollbild. Das Vollbild bleibt bei gehaltenem Schnee stehen. |
| S02 Tauen | 12 Stufen einschließlich desselben Vollbilds. Kleine, zunehmend dunklere Schneereste gehen in leer über. |
| S04 Bruch-ID | S04 V01. Fünf Wachstumsbilder, intakte Schneelippe, angerissene Schneelippe, passendes Fragment und haftender Rest. Die intakte Pose ist ab dem bruchbereiten Mengenbereich verfügbar. |
| Auslöser | Bestehender Wind- oder Sturmauslöser der Klasse `snowlip` nach aufgebauter Auflage. |
| Bahn | Von der oberen rechten Kante 32 UI-Einheiten nach rechts und 8 nach unten, 0,72 s mit 0,21 s Ausblendung. Rest und Fragment starten im Ursprung der intakten Auflage. |
| Anschluss | Der Rest bleibt am Ansatz. Zwei Restbilder folgen der sinkenden Belagsmenge und verschwinden bei null. |
| Export | `Skycoat_Palettes/Media/PlayerFrame`, RGBA-TGA, 32 Bit, gemeinsamer Ursprung |
| Client-Abnahme | V01 vor der Verfeinerung sichtbar, laut Testbericht maximal 0,1 % CPU im Test, Resize auf 150 % und 200 % sichtbar. Verfeinerte Version mit S04 im Client offen. |

Der RGBA-Master enthält die gemalte Oberfläche der ersten Variante. Die registrierten Phasen und die Bruchbilder sind daraus auf derselben Leinwand abgeleitet. Mess-JSON, Originalaufnahme und Vorschau auf der Originalaufnahme bleiben lokal.

Mit aktiviertem **Skycoat Weather Palettes** am normalen PlayerFrame per `/skycoat test night snow heavy` und `/skycoat temperature cold` bis zur vollen Auflage warten. `/skycoat weather wind` löst die Schneelippe. Danach per `/skycoat weather clear` und `/skycoat temperature mild` den Abbau prüfen. Bei zwei Größen den Ansatz, das Ablösen, die freie Bahn, den haftenden Rest und einen weiteren Wetterwechsel prüfen. `/skycoat live` beendet die Vorschau.
