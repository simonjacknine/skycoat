# Native Gamepad-Aktionsleisten in WoW Forever

[Issue #64](https://github.com/simonjacknine/skycoat/issues/64) · [Grafikarbeit #5](https://github.com/simonjacknine/skycoat/issues/5) · [Messdaten](reference.json)

Die nativen Leisten verwenden die Wetterklassen der normalen Aktionsleisten. Jede Gruppe enthält vier quadratische und vier runde Tasten. Die Abnahme im Spiel steht aus. Die [ConsolePort-Integration](https://github.com/simonjacknine/skycoat/issues/46) ist ein eigenes Vorhaben.

## Referenz und Kontaktpunkte

Vier Originalaufnahmen vom 27. Dezember 2026 zeigen die Leisten vor grauem, schwarzem, weißem und grünem Hintergrund. Der Export `actions.gamepad` stammt aus Forever UI Studio bei 100 % Vorschaugröße in WoW Forever 1.60.1, Build 71619. Bei 3840 × 2160 und UI-Skala 0,64 entsprechen 1,8 Bildpixel einer UI-Einheit. Die Messdaten enthalten die Prüfsummen und Positionen. Die Originale bleiben lokal.

Der [Adapter](../../../Skycoat/ProfileGamepad.lua) folgt den Gruppen in `GamepadMainActionBarFrame.PageUnit.actionBars`. Rechts ersetzt auf den Aufnahmen die Haltungsleiste die reguläre Gruppe. Die Anker folgen der jeweils sichtbaren Gruppe, auch wenn Blizzard im Kompaktmodus mehrere Gruppen auf dieselbe Position legt.

| Profil | Breite × Höhe in UI-Einheiten | Tastenform und Größe | Mittelpunkte links, oben, rechts und unten relativ zur Gruppenmitte, Y nach oben |
|---|---|---|---|
| `Blizzard-Gamepad-DPad-32` | 208 × 68 | Quadrat 32 | (−92, 0), (−58, 17), (−24, 0), (−58, −17) |
| `Blizzard-Gamepad-DPad-32` | 208 × 68 | Kreis Ø 30 | (25, 0), (55, 18), (85, 0), (55, −18) |
| `Blizzard-Gamepad-DPad-40` | 266 × 86 | Quadrat 40 | (−119, 0), (−75, 23), (−31, 0), (−75, −23) |
| `Blizzard-Gamepad-DPad-40` | 266 × 86 | Kreis Ø 38 | (32, 0), (70, 23), (108, 0), (70, −23) |

Die Tasten liegen in `Left.ActionButton1…4` und `Right.ActionButton1…4`. Der Adapter prüft Rahmen, Position und Größe unabhängig vom jeweiligen Aktionssymbol. Die Auflagen bleiben bei einem kurzen Tastendruck an der Ruheposition. Beim Wechsel der Fokusgruppe tauscht der Renderer die beiden vorbereiteten Ansichten. Unbekannte Geometrien und Gruppen mit geöffnetem Aktionsmenü bleiben frei.

## Wetterauflagen

Die [Palette](../../../Skycoat_Palettes/Gamepad.lua) verwendet vorhandene Texturen. Die [automatischen Tests](../../../tests/profile_gamepad.lua) prüfen beide Größen, die drei Effektstufen und Wetterwechsel.

| Effekt | Platzierung |
|---|---|
| Schnee und Eis | `Bar4Head` und `Bar5Head` liefern neun Aufbau- und Tauphasen. Die geschützte untere Richtung bekommt wegen der Lücke von 2 bzw. 6 UI-Einheiten eine flachere Kappe. Rechts folgen zehn Schneephasen und der Reif der Kreisform. Immersive ergänzt die Innenkanten aller acht Tasten. |
| Regen, Sturm und Schmelze | Tropfen treffen auf die sechs offenen Oberkanten. Alle acht Rahmen tragen einen Wasserfilm. Ablauf und Schmelzwasser nutzen die Ränder der Tasten. |
| Sand und Sandsturm | Acht trockene und acht nasse Phasen folgen jedem Tastenrand. Der Sandsturm nutzt seinen eigenen durchgehenden Wind. |
| Luft und Licht | Schneefall, Schneeverwehungen, Eiswind, Wind, Nebel und Blitz laufen gruppenweit. Loser Schnee rutscht an den äußeren Flanken ab. |

## Prüfung im Spiel

1. Native Gamepad-UI und in Skycoat die Aktionsleisten aktivieren. Mit `/skycoat test 19:30 snow heavy` Schnee aufbauen und mit `/skycoat status` die sichtbaren Gruppen kontrollieren.
2. Fokus mit den Schultertasten einzeln und kombiniert wechseln. Die Auflagen sollen an den acht Rändern bleiben. Symbole, Tastenhinweise und Zähler müssen lesbar bleiben.
3. Die UI skalieren und die Prüfung im Kompaktmodus sowie im Kampf wiederholen. Zwischen Haltungsleiste und regulärer Gruppe wechseln und ein Zaubermenü öffnen und schließen. Auf ausgeblendeten oder versetzten Tasten darf keine Auflage stehen bleiben.
4. Mit `/skycoat test day clear` das Tauen prüfen. Anschließend `/skycoat test night sandstorm heavy` und `/skycoat test night rain heavy` aufrufen. Auf nassen Sand, Tropfen und freie Zwischenräume achten.
5. Bearbeitungsmodus, Wechsel zu Maus und Tastatur und die gemeinsame Option für Aktionsleisten prüfen. Zum Schluss mit `/skycoat live` zum Spielwetter zurückkehren.
