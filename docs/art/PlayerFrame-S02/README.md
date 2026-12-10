# PlayerFrame S02 · Variante 01

Refs #5

| Feld | Stand |
| --- | --- |
| Profil | `player`, `UI-HUD-UnitFrame-Player-PortraitOn` |
| Effekt | S02, `snow` |
| Referenz | WoW Forever 1.60.1, Build 71346, 3840 × 2160, effektive UI-Skala 0,640, Studio-Vorschau 100 % |
| Anker | `PlayerFrame.PlayerFrameContainer.FrameTexture`, 198 × 71 UI-Einheiten |
| Leinwand | 256 × 128 px, in WoW 198 × 99 UI-Einheiten, TOPLEFT bei (0, +12) relativ zum Anker |
| Kontaktflächen | Oberer Porträtbogen und obere waagerechte Rahmenkante. Schneeüberhang nach oben. |
| Schutzflächen | Porträt, Name, Stufenanzeige, Lebens- und Ressourcenleisten, Symbole und native Klickflächen |
| Aufbau und Ruhe | Leer bei Menge 0, danach Ansatz → leicht → mittel → voll. Vollbild bleibt bei gehaltenem Schnee stehen. |
| Tauen | Voll → mittel angetaut → leicht angetaut → Rest → leer. Tauen beginnt mit der Textur der vollen Auflage. |
| Bruchzustände | Nicht anwendbar |
| Export | `Skycoat_Palettes/Media/PlayerFrame`, RGBA-TGA, 32 Bit, gemeinsamer Ursprung |
| Client-Abnahme | Offen. Vorschau, Aufbau, Ruhe, Tauen, Klassen-Aus und Reload bei zwei UI-Skalierungen prüfen. |

Der RGBA-Master enthält die gemalte Oberfläche. Die registrierten Phasen sind daraus auf derselben Leinwand an die beiden Kanten angepasst. Mess-JSON, Originalaufnahme und Vorschau auf der Originalaufnahme bleiben lokal.

Mit aktiviertem **Skycoat Weather Palettes** im normalen PlayerFrame bei `/skycoat test night snow heavy` Aufbau und Ruhe prüfen. Danach auf klares, wärmeres Wetter wechseln und mit `/skycoat live` zum Live-Wetter zurückkehren.
