# PlayerFrame S02 · Masterpaletten V01–V06

Refs #5

[Masterdefinition](master.json) · [Konzeptvorlage](Mastermotiv-Konzeptvorlage.png)

| Feld | Wert |
| --- | --- |
| Ziel und Layout | `player`, `UI-HUD-UnitFrame-Player-PortraitOn` |
| Effekt | S02 `snow` mit optionalem S04-Übergang am linken Porträtrand |
| Studio-Referenz | WoW Forever 1.60.1, Build 71346, 3840 × 2160, effektive UI-Skala 0,640, Vorschau 100 % |
| Native Ankerregion | `PlayerFrame.PlayerFrameContainer.FrameTexture`, 198 × 71 UI-Einheiten |
| Masterleinwand | 256 × 128 px, in WoW 198 × 99 UI-Einheiten, TOPLEFT bei (0, +12) relativ zum Anker |
| Schutzflächen | Porträt, Name, Stufe, Lebens- und Ressourcenleisten, Symbole und Klickflächen |

## Varianten und Übergabe

| Platz am Rahmen | Varianten |
| --- | --- |
| Porträt | V01 klassische Auflage mit flachem Leistensaum, [V02 verwehte Porträthaube](V02/master.json) |
| Ansatz der Namensleiste | [V03 Doppelwehe](V03/master.json), [V04 flache Schneezunge](V04/master.json) |
| Ende der Namensleiste | [V05 hohe Wechte](V05/master.json), [V06 geteiltes Schneepolster](V06/master.json) |

Bei weiterem Schneefall beginnt alle 12–20 Simulationssekunden eine Decke. Der Skycoat-Wetter-Seed und die Schneeepisode bestimmen das Intervall, den Startplatz und die Auswahl pro Geburt. Die Plätze wechseln reihum. Jede Decke wächst rund 0,78–1,26 Intervalle und hält bis zum Ende ihres zweiten Intervalls. Sobald die neue Decke beginnt, taut die zwei Geburten ältere in 0,70–1,00 Intervallen aus. So wechseln sich Aufbau, Halten und Tauen bei maximal drei sichtbaren Decken ab. Die lokale Materialmenge folgt weiterhin der wetterbedingten Schneemasse. Ohne weiteren Schneeeintrag ruht die Wechseluhr. Bei Wärme tauen die vorhandenen Decken aus. Der Spielstand speichert Uhr, Seed und Bruchzeitpunkt. Für die Bewegung verwendet WoW die vorbereiteten Atlanten.

Die Varianten V02–V06 enthalten jeweils ein eigenes Materialbild, editierbare Masken, zwölf Aufbau- und zwölf Taustufen, vier stufenbezogene Bruchzustände sowie Wiederaufbau-Referenzbilder. Die Leistenvarianten lösen eine Lippe nach oben in den Wind. Für die beiden Porträtvarianten ist der linke Abrutsch vorgesehen.

Mit `python dev/proof_playerframe_snow.py` (Pillow) lassen sich alle sechs Exporte prüfen. Mit den zusätzlichen Argumenten Original-Screenshot und Ausgabeverzeichnis entstehen der Kontaktbogen und eine einmalige Bewegungsvorschau auf der Referenz. Für einen reproduzierbaren Spieltest zuerst `/skycoat seed 1729`, dann `/skycoat test night snow heavy` verwenden. Die Ingame-Abnahme der neuen Varianten und die aktuelle CPU-Messung sind offen.

## Bildquellen V02 bis V06

Jeder Variantenordner enthält das hochauflösende, transparente KI-Original als `imagegen-source.png` und die auf dem PlayerFrame platzierte Fassung als `material.png`. Der Abschnitt `sourceFit` in der jeweiligen `master.json` enthält den vollständigen ImageGen-Prompt, den Quellausschnitt und die Platzierung in Masterpixeln. V02 schließt an den vermessenen Porträtbogen an. Die vier Leistenmotive liegen auf der oberen Rahmenkante.

Zur erneuten Einpassung im Repository `python dev/fit_playerframe_snow.py` mit Pillow ausführen. Dieser Offline-Schritt schreibt die fünf Materialbilder und ihre Wachstums- und Taumasken neu. Anschließend erzeugt `powershell -NoProfile -File dev/export_playerframe_snow.ps1` daraus die Spieltexturen, Bruchbilder und Bewegungsatlanten. Der Seed wählt im Spiel weiterhin unter den vorbereiteten Decken.

## Normaler Verlauf

Das [Materialbild](PlayerFrame-S02-V01-Full.png), die [Wachstumsmaske](growth-mask.png) und die [Taumaske](thaw-mask.png) teilen Leinwand und Ursprung. Dunklere Maskenbereiche kommen in der jeweiligen Reihenfolge zuerst. Der Export erzeugt je zwölf Wachstums- und Taustufen. Bei Masse null blendet Skycoat die Auflage aus. Das Vollbild ist für Wachstum und Tauen identisch.

Die Auflage ist vor dem Abriss eine einzelne durchgehende Textur. Nummer und Lage einer möglichen Bruchstelle sind Daten der Variante. Die Rissgrafik gehört zum gewählten Übergang.

## Optionaler Übergang P1

P1 kann in den Wachstumsstufen **9, 10, 11 und 12** bei aufgebauter Auflage gewählt werden. Zu jeder Stufe gehören eine angerissene Auflage, ein eigener Abgang, ein passender haftender Rest und dessen Taufolge. Die erste Einstellung des Bewegungsatlas hält das Fragment am Ursprung. Gemeinsam mit dem Rest ergibt es für fünf Bilder pixelgenau die angerissene Auflage. Danach rutscht das Fragment mit Drehung am linken Rahmen entlang. Die Atlasbilder verwenden eine feste, am Auflagenanker vorbereitete Abspielfläche.

Der Radius des äußeren Porträtrings wurde einmalig in der sauberen Referenzaufnahme gemessen. Rund 59,8 px beziehungsweise 33,2 UI-Einheiten dienten der Offline-Prüfung der Bahn. Die Bildfolge hat 32 Bilder, eine Dauer von 0,84 s und eine Ausblendung von 0,21 s. Befestigung und Schutzflächen folgen der Originalaufnahme.

Bei Wind oder Sturm mit mindestens 0,4 Windstärke kann eine reife Decke brechen. Im Live-Modus hat jede anlaufende Decke eine per Seed bestimmte Bruchoption (50 %). Der manuelle Windtest aktiviert die Option für alle geeigneten Decken. Die [frühere Studie der rechten Schneelippe](S04-Portraetbogen-P1/Bruchoptionen.json) bleibt als weitere Konzeptoption dokumentiert. Das installierte erste Exemplar verwendet P1.

## Export und Abnahme

`powershell -NoProfile -File dev/export_playerframe_snow.ps1` erzeugt die Masken, die TGA-Spieltexturen und die aus dem Master abgeleitete Lua-Registrierung. Die Originalaufnahme und Prüfvorschauen mit Spielbild bleiben lokal.

Mit `/skycoat test night snow heavy` und `/skycoat temperature cold` die Auflage wachsen lassen. Für einen Durchlauf ohne Bruch zu `/skycoat weather clear` und `/skycoat temperature mild` wechseln. In einem separaten Durchlauf in einer der späten Wachstumsstufen `/skycoat weather wind` setzen. Vor dem Auslösen muss die Auflage geschlossen sein. Danach Rissbild, Ablösepunkt, Abrutsch und Rest beim Tauen prüfen. `/skycoat live` beendet die Vorschau.

## Zustandsraster und Wiederaufbau

Das Raster in `master.json` ordnet den Ebenen Auflage, Riss, Rest und Fragment ihre sichtbaren Zustände, Versätze und Steuergrößen zu. Die stufengenauen RGBA-Ebenen liegen unter [states](states). Die Bewegungsatlanten sind separate Exporte daraus.

Die Wiederaufbauvorschau startet mit genau der sichtbaren Resttextur von P1 nach Bruch in Stufe 10 und anschließendem Tauen bis Reststufe 6. Aus diesem Bild wächst die Auflage in vier Zwischenschritten zur vollen Materialtextur zurück. Die frei wählbare Fortsetzung aus einem tatsächlich sichtbaren Rest braucht noch eine Wiedergabe im Client. Sie ist als Renderer-Übergang in [#12](https://github.com/simonjacknine/skycoat/issues/12) erfasst.
