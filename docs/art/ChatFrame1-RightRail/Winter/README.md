# Chatfenster · Winter V01

Der [Wintertest](../../WinterHarmony/README.md) ergänzt die rechte Kante um den oberen Rand hinter den Reitern. Skycoat prüft beide Kanten unabhängig. Rechts verbinden sich die Polster durch eine nach unten auslaufende Reifschicht mit abnehmender Deckkraft. Der obere Rand teilt sein Schneematerial mit dem [Questkopf](../../QuestTracker-PrimaryHeader-C60/Weather/README.md). Im aktiven Blizzard-Chat meldet `/skycoat status` das verwendete Layout oder den Grund für die Pause.

Refs #5 · Arbeitsmuster für die [rechte Außenkante](../reference.json). Das [Original](../WoWScrnShot_121026_202244.jpg) und der [Studio-Export](../studio-export.json) zeigen ChatFrame1, 430 × 170 UI-Einheiten, Forever 1.60.1 Build 71346 bei Skala 0,64. Andockzustand, Eingabefokus und die genaue Alpha-Kontur sind im Bild unbelegt. Die vier Layouts verwenden dieselbe vermessene Kante unter den Prüfungen des Chat-Adapters. Für die Freigabe fehlen getrennte Aufnahmen und die Prüfung im Client.

## Motiv und Schutzflächen

Auf `ChatFrame1RightTexture` von 16 × 171 Einheiten wachsen kleine, ungleich verteilte Schneepolster entlang der rechten Hintergrundkante. Bezug ist die obere linke Ecke der Textur. Die Hintergrundkante liegt bei X = 12. Alle Schichten einschließlich der Partikel bleiben zwischen X = 7 und 15,5 und zwischen Y = 9 und 126 nach unten. Der Überhang nach außen bleibt innerhalb des Ankers. Neben der 8 Einheiten breiten Scrollleiste bleibt Luft. Unten sind selbst bei 120 Einheiten Fensterhöhe mehr als 31 Einheiten für Scrollknopf und Griff frei. Texte, Links, Tabs, Überlauf, Filter, Sprachschaltflächen und Eingabe einschließlich Caret bleiben geschützt.

| Motiv | Auslöser und Ablauf | Eingabefokus |
| --- | --- | --- |
| I01 · `ice` | Kälte baut Reif in vier Stufen auf. Drei Taubilder führen vom Vollbild zurück zur freien Kante. | bleibt |
| I03 · `icefringe` | Vier Gruppen kurzer Eisspitzen wachsen auch in trockener Kälte in sieben Stufen. | bleibt |
| R03 · `rainfilm` | Der Wasserfilm der [Regenpalette](../../Rain/README.md) läuft in 16 Bildern an der Kante ab. | aus |
| R01, R04 · `rain`, `meltwater` | Regen nutzt acht Bilder aus der Regenpalette, Schmelzwasser 32 aus der Winterpalette. | aus |
| W01 · `icewind` | Eine einzelne Böe läuft nur bei kalter Luft über die Kante. | aus |
| S02 · `snow` und R05 | Neun Stufen folgen der Schneemenge. Kälte hält den Belag. Tauen führt über acht nasse Restbilder zu null. | bleibt |
| S01 · `snowfall` | Kleine Flocken bei Schneefall | aus |
| W02 · `snowdrift` | Wind bewegt Pulver ab Stufe 2 mit der [Böenpalette](../../StormGusts/README.md) `Chat`. | aus |
| S04 · `snowslide` | Ab Stufe 2 rutscht loser Schnee aus den Polstern, löst sich und zerstreut sich. Drei Dichten folgen dem vorhandenen Material und der Wetteranregung. | aus |

Die Bewegung verbraucht keinen haftenden Schnee. Kein struktureller Bruch, keine Eiszapfen über dem Griff. Bewegungspfade und Zerstreuung werden vorab gebacken. Alle Bilder einer Schicht behalten denselben Ursprung und Versatz. Beim Fokuswechsel bleibt die Wettersimulation erhalten.

## Master und Export

[master.json](master.json) enthält Zeichenreihenfolge, Ebenen, Phasen, Pfade und Emissionszeiten. `banksYUpDownInOut` beschreibt je Polster den Ansatz in Y, die Ausdehnung nach oben und unten sowie die Tiefe nach innen und außen in UI-Einheiten. [Reif](RailI01.png) und [Schnee](RailS02.png) mit [Reifmaske](RailI01Mask.png) und [Schneemaske](RailS02Mask.png) haben je 32 × 512 Pixel. Rot und Grün steuern das Freilegen beim Aufbau und Tauen, Blau die Nässe und Alpha die Deckung. Das Vollbild ist für beide Richtungen identisch.

`node dev/export_chat_winter.mjs` exportiert die bearbeiteten Master nach `Skycoat_Palettes/Media/Chat` und schreibt `ChatWinterData.lua`. Nur `--fit` berechnet die sechs PNG-Ebenen aus den Polstermaßen und dem [Wintermaterial](../../PlayerFrame-Winter/material.png) neu. Die [Registrierung](../../../../Skycoat_Palettes/Blizzard/ChatWinter.lua) teilt 42 Wintertexturen sowie die Regen-, Eiswind- und Böenpaletten zwischen den Fenstern. Die Zustände für Andocken, Eingabefokus und Animation bleiben unabhängig.

Bei transparentem Hintergrund und Rand bleibt die geprüfte Kante sichtbar. Wird der Rand einzeln entfernt oder ist der Tab unsichtbar, ruht das Profil. Wenn Blizzard untergeordnete Grafiken auf das Textfenster beschränkt, verwendet das Profil `-Exterior` ein eigenes Overlay an derselben Kante. Die Steuerung folgt weiterhin dem Chatfenster.

## Prüfung

- `node --test tests/assets/chat_winter.mjs` vergleicht Anker und Quelldatei mit Studio und prüft TGA-Alpha, Massenfolge, Kontakt und transparente Zellränder. `python tests/run.py` prüft mit Lua 5.1 unter anderem Fensterauswahl, Filter, Größenwechsel, Fokus, Kollisionen, Schalter und beide Uhren.
- `node dev/previews/preview_chat_winter.mjs /tmp/skycoat-chat` erzeugt Kontaktbogen, Originalvergleich und einen 20-Sekunden-Clip bei 24 Bildern pro Sekunde. Erforderlich sind Node.js, ImageMagick, FFmpeg und Python mit `lupa.lua51`. Die Vorschau spielt beschleunigte Wettereingaben über das Lua-Profil mit Seed 8471 ab. Das Video ersetzt das Studiogrün durch einen dunklen Hintergrund. Die Eingabephase zeigt den Profilwechsel auf derselben Aufnahme ohne ergänzte Eingabezeile.
- Im Client offen bei 0,75 und 1,00 UI-Skala. Mit `/skycoat module chat on` und `/skycoat test night snow heavy` Tab wechseln, Fenster abdocken, verkleinern, vergrößern, Scrollknopf und Links benutzen, Eingabefokus wechseln und den Kampflog prüfen. Bei `/skycoat temperature cold` und `/skycoat weather clear` muss Schnee liegen bleiben. Mit `/skycoat temperature mild` tauen lassen, Schalter und Reload prüfen, danach `/skycoat live`. Vor Freigabe je Layout die Alpha-Kontur und die native Eingabesituation bestätigen.
