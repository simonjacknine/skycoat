# Skycoat 0.18.0 · Vergleich mit dem Cloud-Build

> Historical snapshot · [2026-12-08](../Archive.md) · See the archive for current guidance.

Verglichen wurden der Cloud-Commit `ffb4baa` und der lokale Testbuild 0.18.0 samt Wetterreise und Effektpaletten. Beide ZIPs liefen in einem nachgebildeten WoW-HUD mit Lua 5.1, Seed 1729, Effektstufe Immersive, beiden Reglern auf 100 % und 120 simulierten Bildern pro Sekunde. Nach zehn Sekunden Aufwärmzeit wechselte die Reihenfolge der Builds über fünf Läufe zu je 15 Sekunden. Die Werte sind Mediane der fünf Läufe. Der Speicherwert stammt aus einem separaten Lauf mit pausierter Garbage Collection.

| Szene | Mittel in ms/Bild, Cloud → lokal | P95 in ms, Cloud → lokal | Spitze in ms, Cloud → lokal | Lua-Allokationen in KiB/s, Cloud → lokal |
| --- | ---: | ---: | ---: | ---: |
| Klar | 0,0065 → 0,0067 | 0,0519 → 0,0556 | 0,5874 → 0,5953 | 1,68 → 1,67 |
| Starker Schnee | 0,1264 → 0,1603 | 1,4057 → 0,5368 | 2,2846 → 2,6504 | 10,85 → 11,74 |
| Starker Schnee mit Wischen | 0,4209 → 0,3090 | 1,6845 → 1,6106 | 6,7850 → 2,8332 | 10,57 → 11,39 |

Der schnellere Zeichentakt verteilt die Schneearbeit auf mehr Bilder. Im Schneetest sank das 95. Perzentil um 62 %, während der Mittelwert um 27 % anstieg. Mit aktivem Wischen sank der Mittelwert um 27 %. Für die CPU-Prozentanzeige und das tatsächliche Zeichnen auf der GPU ist eine Messung im WoW-Client erforderlich. [Messskript](../../dev/profile_frames.py)
