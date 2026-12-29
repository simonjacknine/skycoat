# Native Gamepad-Aktionsleisten in WoW Forever

[Issue #64](https://github.com/simonjacknine/skycoat/issues/64) · [Grafikarbeit #5](https://github.com/simonjacknine/skycoat/issues/5) · [Messdaten](reference.json)

Die nativen Leisten verwenden die Wetterklassen der normalen Aktionsleisten. Jede Gruppe enthält vier quadratische und vier runde Tasten. Die Abnahme im Spiel steht aus. Die [ConsolePort-Integration](https://github.com/simonjacknine/skycoat/issues/46) ist ein eigenes Vorhaben.

## Referenz und Kontaktpunkte

Vier Originalaufnahmen vom 27. Dezember 2026 zeigen die Leisten vor grauem, schwarzem, weißem und grünem Hintergrund. Der Export `actions.gamepad` stammt aus Forever UI Studio bei 100 % Vorschaugröße in WoW Forever 1.60.1, Build 71619. Bei 3840 × 2160 und UI-Skala 0,64 entsprechen 1,8 Bildpixel einer UI-Einheit. Die Messdaten enthalten die Prüfsummen und Positionen. Die Originale bleiben lokal.

Der [Adapter](../../../Skycoat/Profiles/Blizzard/ProfileGamepad.lua) folgt den Gruppen in `GamepadMainActionBarFrame.PageUnit.actionBars`. Rechts ersetzt auf den Aufnahmen die Haltungsleiste die reguläre Gruppe. Die Anker folgen der jeweils sichtbaren Gruppe, auch wenn Blizzard im Kompaktmodus mehrere Gruppen auf dieselbe Position legt.

| Profil | Breite × Höhe in UI-Einheiten | Tastenform und Größe | Mittelpunkte links, oben, rechts und unten relativ zur Gruppenmitte, Y nach oben |
|---|---|---|---|
| `Blizzard-Gamepad-DPad-32` | 208 × 68 | Quadrat 32 | (−92, 0), (−58, 17), (−24, 0), (−58, −17) |
| `Blizzard-Gamepad-DPad-32` | 208 × 68 | Kreis Ø 30 | (25, 0), (55, 18), (85, 0), (55, −18) |
| `Blizzard-Gamepad-DPad-40` | 266 × 86 | Quadrat 40 | (−119, 0), (−75, 23), (−31, 0), (−75, −23) |
| `Blizzard-Gamepad-DPad-40` | 266 × 86 | Kreis Ø 38 | (32, 0), (70, 23), (108, 0), (70, −23) |

Die Tasten liegen in `Left.ActionButton1…4` und `Right.ActionButton1…4`. Der Adapter prüft Rahmen, Position und Größe unabhängig vom jeweiligen Aktionssymbol. Die Auflagen bleiben bei einem kurzen Tastendruck an der Ruheposition. Beim Wechsel der Fokusgruppe tauscht der Renderer die beiden vorbereiteten Ansichten. Unbekannte Geometrien und Gruppen mit geöffnetem Aktionsmenü bleiben frei.

## Eingabe und Erfahrungsleiste

Blizzard aktualisiert beim Fokuswechsel auch das Interaktionsziel mit `SetPreferredGamepadInteractTarget()`. Skycoat registriert keine Rückrufe an den Gamepad-Gruppen, Tasten oder Aktionsmenüs. Solange die Gamepad-Aktionsleisten aktiv sind, prüft Skycoat den Fokus im eigenen Aktualisierungstakt höchstens 20-mal pro Sekunde. Bei stabiler Belegung und geschlossenen Menüs prüft es die einzelnen Tastengrößen höchstens viermal pro Sekunde.

Die Profilauswahl im Gamepad-Modus ist ein dreistufiger Regler. Der Profilwechsel merkt die neuen Auflagen für den nächsten sicheren Aktualisierungsdurchlauf vor. Maus- und Tastaturmodus verwenden das bestehende Auswahlmenü und denselben gespeicherten Wert.

Unter **Demos** verwenden **Mode**, **Time of day**, **Weather** und **Weather intensity** in der Gamepad-UI ebenfalls beschriftete Regler. Sie bleiben bei Mausbedienung aktiv. Im Maus- und Tastaturmodus erscheinen die vier Auswahlmenüs. Beim Wechsel der Oberfläche bleiben die Testwerte erhalten, auch eine mit `/skycoat time` gesetzte genaue Uhrzeit.

Die [Gamepad-EP-Leiste](../../../tests/profiles/profile_xp_gamepad.lua) hat zehn Segmente. Das Profil `UI-HUD-ExperienceBar-Frame-Gamepad` folgt dem 596 × 17 Einheiten großen Rahmen mit einer 593 × 14 Einheiten großen Füllung. Die Belegung der Desktop-Leisten 2 und 3 hat darauf keinen Einfluss. Schnee, Eis und Schmelze nutzen eine Kontur mit zwei auslaufenden Enden.

## Wetterauflagen

Die [Palette](../../../Skycoat_Palettes/Blizzard/Gamepad.lua) verwendet eigene Wasserfilme und Ablaufbahnen für beide Tastenformen. Die [automatischen Tests](../../../tests/profiles/profile_gamepad.lua) prüfen beide Größen, die drei Effektstufen und Wetterwechsel.

| Effekt | Platzierung |
|---|---|
| Schnee und Eis | `Bar4Head` und `Bar5Head` liefern neun Aufbau- und Tauphasen. Die geschützte untere Richtung bekommt wegen der Lücke von 2 bzw. 6 UI-Einheiten eine flachere Kappe. Rechts folgen zehn Schneephasen und der Reif der Kreisform. Immersive ergänzt die Innenkanten aller acht Tasten. |
| Regen, Sturm und Schmelze | Tropfen treffen auf die sechs offenen Oberkanten. Alle acht Rahmen tragen einen Wasserfilm. Ablauf und Schmelzwasser nutzen die Ränder der Tasten. |
| Sand und Sandsturm | Acht trockene und acht nasse Phasen folgen jedem Tastenrand. Der Sandsturm nutzt seinen eigenen durchgehenden Wind. |
| Luft und Licht | Schneefall, Schneeverwehungen, Eiswind, Wind, Nebel und Blitz laufen gruppenweit. Loser Schnee rutscht an den äußeren Flanken ab. |

## Materialvorgabe für Regen und Schmelzwasser

Refs #5 und #64. Für beide vermessenen Layouts ist der Tastenmittelpunkt der Ursprung. Die [Regenvorlage](../Rain/master.json) beschreibt Quadrat und Kreis in der Fokusgröße 40 bzw. 38. Der Export zeichnet auf dem Metallrand mit einem transparenten Schutzbereich für das Symbol. R03 zeigt vier aufeinander aufbauende Phasen mit dunkler Benetzung und unterbrochenen Reflexen. Beim Trocknen sinkt die Materialmenge bis zur letzten Restfeuchte. Schmelzwasser kann denselben Film speisen.

R04 transportiert kleine Perlen über die Flanke. Sie vereinigen sich am unteren Rand, bilden kurz einen dünnen Hals und fallen als ein größerer Tropfen ab. Pro Form stehen sechs vorbereitete Abläufe zur Verfügung. Die obere Taste hat einen eigenen kurzen Fallweg für den Zwischenraum. Die Schutzmaske beginnt in den Koordinaten der Vorlage bei 22,5 Einheiten unter der Mitte der eckigen Taste bzw. 26,6 bei der runden Taste. Damit bleibt die untere Taste in beiden Fokusgrößen frei. Bruch ist für Wasser nicht anwendbar. Die Prüfung in WoW steht aus.

## Prüfung im Spiel

Am 29. Dezember 2026 wurde der erste Teil von Schritt 6 im Spiel bestätigt. Der Prüfer hat nach `/reload` **Manual test** mit der Maus am Regler gewählt, die Einstellungen geschlossen und mehrere Gamepad-Tasten gedrückt. Der Blizzard-Dialog blieb aus. Die Prüfung der Wettergrafiken bei beiden UI-Skalierungen steht noch aus.

1. Nach `/reload` die native Gamepad-UI aktivieren. Über das Skycoat-Symbol an der Minimap das Profil von Balanced auf Subtle ändern, Optionen schließen und eine Aktionstaste drücken. Bei aktiver EP-Leiste und eingeschalteten Wetterauflagen mit `/skycoat test 19:30 snow heavy` Schnee aufbauen. Unter `/skycoat status` muss `Experience Bar active (UI-HUD-ExperienceBar-Frame-Gamepad)` erscheinen. Es darf keine neue Meldung unter `Restricted actions this session` geben.
2. Fokus mit den Schultertasten einzeln und kombiniert wechseln. Die Auflagen sollen an den acht Rändern bleiben. Symbole, Tastenhinweise und Zähler müssen lesbar bleiben.
3. Die UI skalieren und die Prüfung im Kompaktmodus sowie im Kampf wiederholen. Zwischen Haltungsleiste und regulärer Gruppe wechseln und ein Zaubermenü öffnen und schließen. Auf ausgeblendeten oder versetzten Tasten darf keine Auflage stehen bleiben.
4. Mit `/skycoat test day clear` das Tauen prüfen. Anschließend `/skycoat test night sandstorm heavy` und `/skycoat test night rain heavy` aufrufen. Auf nassen Sand, Tropfen und freie Zwischenräume achten.
5. Bearbeitungsmodus, Wechsel zu Maus und Tastatur und die gemeinsame Option für Aktionsleisten prüfen. Zum Schluss mit `/skycoat live` zum Spielwetter zurückkehren.
6. In der Gamepad-UI unter **Demos** mit der Maus den Regler **Mode** von **Live** auf **Manual test** stellen. Die Einstellungen schließen und mehrere Gamepad-Tasten drücken. Auf das Ausbleiben des Blizzard-Dialogs und neuer Sperren unter `/skycoat status` achten. Bei geöffneter Seite zwischen den Eingabemodi wechseln und die vier Werte vergleichen.
