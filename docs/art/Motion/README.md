# Bewegungen in Wetterpaletten

[Motion.lua](../../../Skycoat_Palettes/Blizzard/Motion.lua) enthält die Vorgaben für die ausgelieferten Effekte. Eine Ebene oder ein ActionBar-Streifen kann mit einem eigenen `motion`-Block die Vorgabe vollständig ersetzen. Die [Quellenliste](master.json) verweist auf die jeweiligen Studio-Referenzen und Bahnen. Die Geometrie, die Wetterstärke und die Materialmenge bleiben bei der dafür zuständigen Palette bzw. Simulation.

## Stable motion keys

Set a [stable motion key](../../architecture/integration-api-v1.md#stable-motion-identities) on every repeating layer and fitted strip. Use the same key across densities, directions and package moves. Give independent contacts different keys. Reserve `v1.` for existing Phase 1 identities. The `winterLayer` helper accepts `spec.asset` for a renamed texture stem while retaining the authored ID. The [palette coverage test](../../../tests/engine/profile_palette_residency.lua) checks the shipped motion keys.

## Eine Spur konfigurieren

Das folgende Beispiel entspricht den sechs Abwürfen einer Sandkante. Die Ebene besitzt bereits ihre Maße und sechs Pfade in `phases`. A und D nutzen denselben Kontakt, ebenso B und E sowie C und F. Die letzten drei geben weniger Körner frei.

```lua
row.motionKey = "player.sand.spill"
row.loop.gust = true
row.loop.support = "sand"
row.motion = {
    mode="intermittent", support="sand",
    speedMin=.76, speedMax=1.24, opacityMin=.58, opacityMax=1,
    leadMin=.45, leadMax=1.8,
    pauseMin=1, pauseMax=3.25, pauseChance=1, weakDelay=1.6,
    avoidRepeats=3, contacts=3,
}
```

Der Abwurf beginnt erst bei sichtbarer, freiliegender Auflage über ⅛. Vor dem ersten Abwurf liegt eine kurze Wartezeit. Bei voller Stärke folgen jedem Abwurf 1 bis 3,25 Sekunden Ruhe für die gesamte Spur. Bei halber Stärke kommen 0,8 Sekunden dazu. Die Zeiten gelten bei 100 % Effektgeschwindigkeit. Der Wind läuft auf einer eigenen Spur weiter. An senkrechten Flanken dürfen Körner nur abwärts rutschen oder frei fallen.

| Feld | Bedeutung |
| --- | --- |
| `loop.seconds` | Dauer des Grundmotivs. Die native Effektgeschwindigkeit multipliziert den gezogenen Geschwindigkeitsfaktor. Die Simulationsgeschwindigkeit steuert die Materialentwicklung. |
| `speedMin/Max`, `opacityMin/Max` | Faktoren für einen aktiven Durchlauf, jeweils standardmäßig 1. Bereich 0,05 bis 5 für Geschwindigkeit und 0,01 bis 1 für Deckkraft. |
| `leadMin/Max` | Gemeinsames Wertepaar in Sekunden für einen möglichen stillen Start. Bei verlangter Auflage gilt der Vorlauf immer. |
| `pauseChance`, `weakPauseChance` | Wahrscheinlichkeit zwischen 0 und 1 bei voller und verschwindender Stärke. Dazwischen wird linear interpoliert. Nach einer Pause folgt bei verfügbarer Auflage wieder ein aktiver Durchlauf. |
| `pauseMin/Max`, `weakDelay` | Pausenspanne in Sekunden plus `weakDelay * (1 - Stärke)`. |
| `support` | Bindung an exponierten `sand` oder `snow`. Die simulierte Materialmenge bleibt unverändert. |
| `avoidRepeats`, `contacts` | Anzahl letzter sichtbarer Motive, die bei ausreichender Auswahl ausgeschlossen werden. Mindestens zwei Alternativen bleiben bei regulärer Ziehung vor der Kontaktprüfung erhalten. Für gleich große Gruppen transparenter Böen sperrt `contacts` zusätzlich den letzten Abwurfpunkt über alle Gruppen hinweg. |
| `blendSeconds` | Dauer eines nativen Bildwechsels in Sekunden, 0 bis 5. Für transparente `gust`-Folgen entfällt die Überblendung. Sandauflagen wechseln trocken und nass als vollständiges Paar. |
| `jitter` | Maximale Abweichung einer Zeitgrenze relativ zur Grunddauer bei `calibrated` und externen `frameSeconds`-Folgen im Modus `strip`. |

## Bewegungen und Varianten

Die Anzahl zählt jeweils V01 mit. Die zusätzlichen BLP-Blätter benutzen dieselben Anker und Raster. Die Varianten sind eine endliche Auswahl. Derselbe Seed reproduziert bei gleichem Wetter und gleicher Ladebereitschaft dieselbe Folge.

| Effekt | Gestaltung und Übergang |
| --- | --- |
| Schneefall | `calibrated` mit ±2 % Zeitversatz ohne langfristige Drift. Die Fallstrecke bleibt an die UI-Höhe gekoppelt. |
| Schneerutsch, Eissplitter | 6 bzw. 5 Varianten. Masse und Pulverschnee behalten ihre zeitliche Reihenfolge. Splitter setzen an den vorhandenen Eiskontakten an. Das Materialsignal der Partikelklasse bleibt maßgeblich. |
| Schneeverwehungen | 3 transparente Böen, getrennt vom kalibrierten Schneefall. |
| Sand | 4 gemeinsame Flugvarianten je Stärke für beide Richtungen, 6 je Seitenbahn, 6 transparente Abwurfmotive je unterstütztem Sims. Die Richtung des Windes ändert die Fallrichtung unter Schwerkraft nicht. |
| Regen, Schlagregen | Je 3 Varianten pro Kontakt und vorhandener Dichtestufe. Der durchgehende Niederschlag bleibt aktiv. |
| Wasserablauf | 6 Varianten je Bahn. Nur `pulse`-Bahnen haben transparente Enden und dürfen pausieren. Die übrigen halten den Ablauf aufrecht. Wasserfilm und Schmelzwasser variieren die Laufzeit ihrer bestehenden Bahnen. |
| Wind, Nebel | Je 3 Varianten. W01 darf zwischen Böen ruhen. H02 ändert Dichte und Phase mit weicher Überblendung. |
| Schnee, Reif, Glasur, Eisrand, Zapfen, Wasserfilm und Sandauflage | `material` folgt dem Zustand und der Wachstums- bzw. Tauphase. Die Übergabe von Bruchstück und Rest bleibt synchron. |
| Blitz, Eiswind, Bruch | `triggered` für Blitz und Eiswind. Bruch nutzt weiterhin `fracture`. Nur das Ereignis startet den jeweiligen Clip. |

## Eigene Bildfolgen und Ladeverhalten

Für eine durchgehende Bewegung mit austauschbaren Blättern genügen ein normales FlipBook mit `loop` und folgende Felder. Die Pfade zeigen auf fertig exportierte Dateien.

```lua
row.motionKey = "player.rain.foreground"
row.motion = {mode="continuous", speedMin=.92, speedMax=1.08, blendSeconds=.14}
row.motionVariants = {
    [row.phases[1]] = {row.phases[1], lightV2, lightV3},
    [row.phases[2]] = {row.phases[2], heavyV2, heavyV3},
}
```

Für jede Dichte und Sonderlage in `phases` und `thaw` braucht die Ebene gleich viele Varianten mit mindestens drei unterschiedlichen Pfaden. Die eigene Basisgrafik steht an erster Stelle. Bei Wetterwechsel bleibt die Motivnummer erhalten und wechselt auf die passende Liste. Die mitgelieferten Profile leiten die Zusatzpfade bei der Registrierung aus der Klasse und dem Basispfad ab. Mit `motionVariants=false` kann eine einzelne Ebene bei ihrem Grundblatt bleiben. Externe Profile ohne `motion` nutzen die kompatiblen Vorgaben des Kerns.

Für horizontalen D01-Sandflug mit `loop.byAmount=true` aktiviert `loop.reverseWest=true` die native Rückwärtswiedergabe. Die Windrichtung gilt für beide FlipBooks der Überblendung. Bei einem Richtungswechsel bleiben Motiv und Dichte erhalten. Fallbahnen mit `loop.support="sand"` und Abwurfmotive mit `loop.gust` laufen immer vorwärts.

[ProfileMotion](../../../Skycoat/Engine/ProfileMotion.lua) zieht bei Start und am nativen Schleifenende. Laufzeit und Bildauswahl haben getrennte Zufallsfolgen. [ProfilePlayback](../../../Skycoat/Engine/ProfilePlayback.lua) zeigt das neue Blatt erst nach erfolgreicher Ladeprüfung. Zwei Regionen teilen dieselbe Uhr. Bei verspäteten durchgehenden Blättern bleibt das letzte Bildmaterial aktiv. Eine verpasste transparente Böe fällt aus. Ohne Ladeprüfung und Timer bleibt bei fortlaufenden Varianten das Grundblatt mit Zeitvariation erhalten. Es gibt keine zusätzliche Abfrage pro Bild oder Partikel.

## Weiche Außenkanten

Eine einzelne transparente Pixelreihe schützt die Nachbarzelle beim Filtern. Eine helle Windfahne kann direkt dahinter trotzdem gerade abgeschnitten aussehen. Deshalb läuft die Deckkraft schon vor dem Zellrand aus. Der Export berechnet den Verlauf für jede FlipBook-Zelle getrennt. Farben, Laufzeit und Anker bleiben erhalten.

Beim Export [featherMotion](../../../dev/motion_edges.mjs) vor dem Schreiben der TGA oder der BC3-Kompression anwenden. Eine Zelle braucht auf beiden Achsen mindestens acht Pixel. Zusammenhängende Flächen wie eine ActionBar zuerst zusammensetzen, damit an den inneren Nähten keine Lücken entstehen.

| Motiv | Verlauf |
| --- | --- |
| Wind und diffuse Böen | `air` mit breitem Auslauf auf allen Seiten |
| Regen, Flocken, Splitter und fallender Sand | `particle` mit kürzerem Verlauf auf allen Seiten |
| Schmelzwasser und frei fallende Tropfen | `fall` erhält den oberen Ansatz und blendet seitlich und unten aus |
| Eng gepackte Wasserbahnen | `bead` nach dem Zuschneiden mit kurzem Auslauf und erhaltenem Ansatz |

Sandwolken und Nebel haben eigene Verläufe für ihre Konturen. Statische Auflagen, exakte Bruchflächen und gemeinsame Nahtstellen bleiben ausgespart. In der Vorschau muss auch der gesamte freie Bewegungsraum in den Bildausschnitt passen. `preview_motion.mjs` prüft dafür jede Pose mit vier UI-Einheiten Reserve. Bei Seed 6257 sind die Windböen bei 5,29 und 15,33 Sekunden gute Prüfbilder.

## Export und Prüfung

```sh
node dev/export_motion.mjs
node dev/previews/preview_motion.mjs /tmp/skycoat-motion 6257
node --test tests/assets/motion_edges.mjs tests/assets/motion_assets.mjs tests/assets/sand_assets.mjs tests/assets/rain_assets.mjs
python tests/run.py
```

Der Export verarbeitet die Familien nacheinander. Ein einzelner Name wie `node dev/export_motion.mjs runoff` begrenzt den Lauf auf eine Familie aus der Quellenliste. Nach Änderungen an V01 zuerst den jeweiligen Grundexport durchführen. Die sechs transparenten Abwürfe erzeugt `node dev/export_sand.mjs`.

[Die Offline-Spur](../../../dev/previews/trace_motion.lua) liefert mit Lua 5.1 die Posen für Spielerrahmen, Schnee und Eis, Sand, Regen sowie Nebel und Wind. [Der Bildvergleich](../../../tests/assets/motion_assets.mjs) prüft Maße, BC3-Daten, unterschiedliche Alphakanäle, Zellränder der Wasserabläufe und transparente Pausen. [Der Palettentest](../../../tests/engine/profile_palette_residency.lua) prüft alle registrierten Ebenen mit sofortigen und verspäteten Texturen.

Offen bleibt die Ingame-Abnahme bei UI-Skala 0,75 und 1,00. Jeweils bei 0 %, 100 % und 150 % Effektgeschwindigkeit, bei Wetterwechsel, Klassen-Aus und nach Reload prüfen. Die [CPU-Zeit im Spiel](../../effect-architecture.md#ingame-messen) mit einem externen Addon wie Addon Profiler in identischen Szenen jeweils 30 Sekunden lang messen. Texturwechsel separat im [Lua-Test](../../../tests/engine/profile_texture_lifecycle.lua) prüfen.
