# Skycoat · Dein Wetter in zwei Schritten

**Einrichtung im Addon** · Mit `/skycoat setup` oder über **Einrichtung wiederholen** in den Optionen aufrufbar. Die Bilder zeigen die interaktive Browservorschau. Im Spiel verwendet Skycoat die WoW-Schriften und die Spielwelt bleibt im Hintergrund sichtbar.

Der Spieler sieht sofort, was Skycoat auf seinem Interface macht. In beiden Schritten schaut er auf denselben kleinen Rahmen namens **Nordlicht**. Zuerst wählt er, wo das Wetter sichtbar wird. Dann bestimmt er, wie schnell sich dort etwas verändert. Wer die bisherigen Standardwerte mag, ist mit **Weiter** und **Übernehmen** fertig. Ziel sind 10 bis 20 Sekunden ohne Wartezeit.

## 1 · Wie intensiv möchtest du Skycoat erleben?

*Drei Stufen im selben Schneefall. Deine Wahl gilt für jedes Wetter.*

![Erster Schritt mit den drei Intensitäten und der Vorauswahl Ausgewogen](art/onboarding/intensitaet.jpg)

Drei kleine GIFs laufen gleichzeitig. Blickwinkel, Wetter, Zufallsfolge und Zeitpunkt des Eisbruchs sind vorgegeben. Wer den Blick von links nach rechts wandern lässt, erkennt, welche Bildteile dazukommen. Ein Klick auf eine Karte wählt sie aus und lässt die Animation weiterlaufen.

| Karte | Worauf der Spieler achten kann | Vorhandenes Profil |
| --- | --- | --- |
| Dezent | Schnee und Reif zeichnen die Kanten nach. | 1 · Subtle |
| **Ausgewogen** · Standard | Schnee rutscht ab, lange Eiszapfen lösen sich. | 2 · Balanced |
| Immersiv | Schnee und Frost reichen bis ins Porträt und auf die Leisten. | 3 · Immersive |

Die Stufe steuert die sichtbaren Schichten auf unterstützten UI-Elementen. Wetterlage und Niederschlagsstärke bleiben gleich. Die Markierung **Standard** bleibt an der mittleren Karte. Ein goldener Rand und ein Häkchen zeigen die aktuelle Wahl.

## 2 · Wie schnell sollen sich Effekte aufbauen?

*Auch Tauen und Trocknen folgen diesem Tempo. Die Flocken fallen gleich schnell.*

![Zweiter Schritt mit drei Tempostufen am zuvor ausgewählten Rahmen](art/onboarding/tempo.jpg)

Alle drei Karten verwenden die eben gewählte Intensität. Sie starten mit einem freien Rahmen. Flocken fallen nebeneinander gleich schnell, während sich Schnee und Eis unterschiedlich schnell aufbauen. Der Hinweis **Ausgewogen · Aufbau im Zeitraffer** übernimmt den Namen der gewählten Stufe.

| Karte | Simulationsgeschwindigkeit | Beispiel für denselben Aufbau bei gleichbleibendem Wetter |
| --- | ---: | ---: |
| Langsam | 25 % | 4 Minuten |
| **Normal** · Standard | **100 %** | **1 Minute** |
| Schnell | 150 % | 40 Sekunden |

Die Zeiten illustrieren das Verhältnis. Im Spiel bestimmen Temperatur, Wetter und vorhandene Ablagerungen mit, wann eine Schicht sichtbar wird. Das Tempo gilt auch für Nässe, Windaufbau und Schmelze. Die separate Bewegungsgeschwindigkeit von Flocken, Rutschbewegungen und fallendem Eis bleibt unverändert.

**Zurück** bewahrt beide Entscheidungen. **Übernehmen** wendet sie gemeinsam an und schließt die Einrichtung. Die Zusammenfassung mit Neustart im HTML dient nur zum Ausprobieren. Im Spiel geht es direkt zurück zum Charakter.

## Gestaltung und Bedienung

- Das runde Wetteremblem und der vereiste SKYCOAT-Schriftzug bilden zusammen den Kopfbereich. Das Set **S07 · Eisgrat** liefert die helle Hauptaktion, die dunkelblaue Nebenaktion und den Rahmen für Pause, Wiedergabe und Schließen. Beschriftungen sind auf Deutsch und Englisch verfügbar.
- Die Karten bleiben an derselben Stelle. Frage, Vorschauen und Beschriftungen wechseln gemeinsam. Zwei kurze Balken und „Schritt 1 von 2“ zeigen den Fortschritt.
- Die ganze Karte ist klickbar. Tab, Pfeiltasten und sichtbarer Fokus ermöglichen die Bedienung per Tastatur. Das Pausensymbol zeigt vergleichbare Standbilder aller drei Stufen. Bei reduzierter Bewegung startet die Vorschau bereits damit. Die Auswahl erfordert keine vollständige Animationsrunde.

## Verhalten im Spiel

| Situation | Verhalten |
| --- | --- |
| Neues Konto | Nach dem ersten Welteintritt einmalig anstelle des automatischen Optionsfensters öffnen. Mit Ausgewogen und 100 % beginnen. |
| Bestehendes Konto | Einstellungen bewahren. Die Einrichtung lässt sich über „Einrichtung wiederholen“ in den Skycoat-Optionen aufrufen. |
| Individuelles Tempo, etwa 75 % oder 0 % | Beim Wiederholen den aktuellen Wert mit „Beibehalten“ anbieten. Erst die bewusste Auswahl einer der drei Karten ersetzt ihn. |
| Überspringen | Die bereits gültigen Werte beibehalten, beim Erststart also Ausgewogen und 100 %. Einrichtung als abgeschlossen markieren. |
| Schließen oder Escape | Auswahl verwerfen. In dieser Sitzung keine erneute automatische Anzeige. Beim nächsten Login bleibt eine unvollständige Ersteinrichtung verfügbar. |
| Kampf, Ladebildschirm oder Bearbeitungsmodus | Öffnen aufschieben oder laufende Vorschau ausblenden und anhalten. Nach der Unterbrechung denselben Schritt samt Auswahl fortsetzen. |

### Technik und Abnahme

- **Speichern.** `Skycoat/UI/Onboarding.lua` hält die beiden Antworten als Entwurf. Beim Übernehmen rechnet `Skycoat/Core/Skycoat.lua` zunächst die verstrichene Simulationszeit zum alten Tempo ab und aktualisiert `SkycoatDB.effekt` und `SkycoatDB.simulationSpeed`. Bewegungstempo, Wettermodus und Material bleiben erhalten. Nur Übernehmen und Überspringen schließen den Erststart über `effectSetupComplete` ab.
- **Gestaltung.** `node dev/onboarding_art.mjs` benötigt Node mit `sharp` und ImageMagick 7. Aus den freigestellten Vorlagen unter `docs/art/onboarding/` entstehen zwei Texturen in `Skycoat/Media/Onboarding/`. Fenster und S07-Schaltflächen liegen als `Art.blp` in BC3 (DXT5) vor. `Brand.tga` bewahrt die feinen Konturen von Emblem und Schriftzug in voller Farbtiefe. Zusammen belegen sie rund 1,25 MiB statt 4 MiB. Der Browser und WoW verwenden dieselben Motive. Die Wolken, Schrift und Eiszapfen sind für die transparente Fassung aus den Chatvorlagen rekonstruiert.
- **Vorschau.** Die zwölf Sequenzen basieren auf dem Skycoat-Renderer mit den Winterpaletten am illustrierten Beispielrahmen Nordlicht und Seed 6257. Schritt 1 zeigt unter anderem einen Eisbruch. Schritt 2 zeigt 16 Sekunden Aufbau bei −12 °C im dreifachen Zeitraffer mit kurzer Haltezeit. Die Flocken haben in allen drei Geschwindigkeitsvergleichen dieselbe Bewegung.
- **Wiedergabe.** Für einen neuen Export `node dev/export_onboarding.mjs PFAD_ZU_Animationen` auf das entpackte Verzeichnis `Animationen` aus dem Vorschaupaket anwenden. Der Export mit FFmpeg, ffprobe und ImageMagick 7 übernimmt jedes zweite GIF-Bild. Zwölf BLP2-Texturen mit je 54 Bildern in einem Raster von 8 × 8 Zellen liegen dem Addon bei. Drei native FlipBooks spielen die sichtbare Auswahl in 7,2 Sekunden ab. Sobald alle drei Blätter bereit sind, startet der [gemeinsame Ladeweg](effect-architecture.md#texturwechsel-ohne-ladelücken) die Vorschauen im selben Aufruf. Ein Seitenwechsel verwirft die vorherige Anforderung. Auch die drei Standbilder erscheinen gemeinsam. Dafür gibt es keinen eigenen Lua-Frame-Takt. Beim Ausblenden stoppen die Gruppen und das Fenster löst die Texturreferenzen.
- **Prüfung.** `python tests/run.py` führt die Lua-5.1-Tests einschließlich `tests/ui/onboarding.lua` aus. Im Client mit `/skycoat setup` die Lesbarkeit der S07-Schaltflächen bei verschiedenen UI-Skalierungen, synchronen Ablauf, Standbilder, Kampfunterbrechung, Laden und Wiederöffnen prüfen. CPU- und Texturspeicherwerte sind erst im Client messbar.
