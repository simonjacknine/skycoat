# PlayerFrame S02 · Stil A · V01–V05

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

Alle fünf Varianten verwenden die gewählte Bildreferenz **A · Gemalter Winterschnee**. Jede Auflage reicht ohne Unterbrechung vom oberen Porträtbogen über die Namensleiste. Die beiden gemalten Bereiche überlappen auf derselben Kontaktkante. Die Masken für Wachstum und Tauen entstehen aus der zusammengefügten Auflage.

| Master | Silhouette |
| --- | --- |
| [V01](master.json) | Ausgewählter Referenzentwurf A mit weich gerundeten Kuppen |
| [V02](V02/master.json) | Links hohe Wechte mit langem Auslauf nach rechts |
| [V03](V03/master.json) | Nach rechts ansteigende Decke mit eingerollter Schulter |
| [V04](V04/master.json) | Zwei breite Kuppen mit einem flachen Sattel |
| [V05](V05/master.json) | Flacher Mantel mit einem breiten mittleren Windkamm |

Am PlayerFrame ist jeweils höchstens eine Schneedecke sichtbar. Der Seed wählt bei Beginn eines Durchlaufs eines der fünf Motive. Bei weiterem Schneefall wächst die Decke, hält und taut ab. Der nächste Durchlauf beginnt erst bei leerem Rahmen. Ein Durchlauf dauert drei Intervalle von je 12–20 Simulationssekunden. Ohne weiteren Schneeeintrag ruht die Wechseluhr. Bei Wärme taut die vorhandene Decke entsprechend der wetterbedingten Schneemasse ab. Der Spielstand speichert Uhr, Seed und Bruchzeitpunkt. Für die Bewegung verwendet WoW die vorbereiteten Atlanten.

Die Varianten V01–V05 enthalten jeweils ein eigenes Materialbild, editierbare Masken, zwölf Aufbau- und zwölf Taustufen, vier stufenbezogene Bruchzustände sowie Wiederaufbau-Referenzbilder. Alle fünf Varianten haben eine mögliche Bruchstelle an der links abfallenden Außenkante des Porträts. Die Namensleiste trägt die Auflage über ihre gesamte Länge.

Mit `python dev/proof_playerframe_snow.py` (Pillow) lassen sich alle fünf Exporte prüfen. Mit den zusätzlichen Argumenten Original-Screenshot und Ausgabeverzeichnis entstehen der Kontaktbogen und eine einmalige Bewegungsvorschau auf der Referenz. Für einen reproduzierbaren Spieltest zuerst `/skycoat seed 1729`, dann `/skycoat test night snow heavy` verwenden. Die Ingame-Abnahme der neuen Varianten und die aktuelle CPU-Messung sind offen.

## Bildquellen V01 bis V05

Jeder Variantenordner enthält das hochauflösende, transparente KI-Original als `imagegen-source.png` und die eingepasste Fassung unter dem in `master.json` angegebenen Materialnamen. Der Abschnitt `sourceFit` in der jeweiligen `master.json` enthält den vollständigen ImageGen-Prompt, den Quellausschnitt und die Platzierung in Masterpixeln. V01 verwendet das gewählte KI-Original. V02 bis V05 sind vier mit diesem Bild als Stilreferenz generierte Motive.

Zur erneuten Einpassung im Repository `python dev/fit_playerframe_snow.py` mit Pillow ausführen. Dieser Offline-Schritt schreibt die fünf Materialbilder und ihre Wachstums- und Taumasken neu. Anschließend erzeugt `powershell -NoProfile -File dev/export_playerframe_snow.ps1` daraus die Spieltexturen, Bruchbilder und Bewegungsatlanten. Der Seed wählt im Spiel weiterhin unter den vorbereiteten Decken.

## Normaler Verlauf

Das [Materialbild](PlayerFrame-S02-V01-Full.png), die [Wachstumsmaske](growth-mask.png) und die [Taumaske](thaw-mask.png) teilen Leinwand und Ursprung. Dunklere Maskenbereiche kommen in der jeweiligen Reihenfolge zuerst. Der Export erzeugt je zwölf Wachstums- und Taustufen. Bei Masse null blendet Skycoat die Auflage aus. Das Vollbild ist für Wachstum und Tauen identisch.

Die Auflage ist vor dem Abriss eine einzelne durchgehende Textur. Nummer und Lage einer möglichen Bruchstelle sind Daten der Variante. Die Rissgrafik gehört zum gewählten Übergang.

## Optionaler Übergang P1

P1 kann in den Wachstumsstufen **9, 10, 11 und 12** bei aufgebauter Auflage gewählt werden. Zu jeder Stufe gehören eine angerissene Auflage, ein eigener Abgang, ein passender haftender Rest und dessen Taufolge. Die erste Einstellung des Bewegungsatlas hält das Fragment am Ursprung. Gemeinsam mit dem Rest ergibt es für fünf Bilder pixelgenau die angerissene Auflage. Danach rutscht das Fragment mit Drehung am linken Rahmen entlang. Die Atlasbilder verwenden eine feste, am Auflagenanker vorbereitete Abspielfläche.

Der Radius des äußeren Porträtrings wurde einmalig in der sauberen Referenzaufnahme gemessen. Rund 59,8 px beziehungsweise 33,2 UI-Einheiten dienten der Offline-Prüfung der Bahn. Die Bildfolge hat 32 Bilder, eine Dauer von 0,84 s und eine Ausblendung von 0,21 s. Befestigung und Schutzflächen folgen der Originalaufnahme.

Bei Wind oder Sturm mit mindestens 0,4 Windstärke kann eine reife Decke brechen. Im Live-Modus hat jede anlaufende Decke eine per Seed bestimmte Bruchoption (50 %). Der manuelle Windtest aktiviert die Option für alle geeigneten Decken. Die [frühere Studie der rechten Schneelippe](S04-Portraetbogen-P1/Bruchoptionen.json) bleibt als weitere Konzeptoption dokumentiert. Das installierte erste Exemplar verwendet P1.

## Export und Abnahme

`powershell -NoProfile -File dev/export_playerframe_snow.ps1` erzeugt die Masken, die TGA-Spieltexturen und die aus dem Master abgeleitete Lua-Registrierung. Die Originalaufnahme steht unten als Referenz bereit. Prüfvorschauen mit Spielbild bleiben lokal.

Mit `/skycoat test night snow heavy` und `/skycoat temperature cold` die Auflage wachsen lassen. Für einen Durchlauf ohne Bruch zu `/skycoat weather clear` und `/skycoat temperature mild` wechseln. In einem separaten Durchlauf in einer der späten Wachstumsstufen `/skycoat weather wind` setzen. Vor dem Auslösen muss die Auflage geschlossen sein. Danach Rissbild, Ablösepunkt, Abrutsch und Rest beim Tauen prüfen. `/skycoat live` beendet die Vorschau.

## Zustandsraster und Wiederaufbau

Das Raster in `master.json` ordnet den Ebenen Auflage, Riss, Rest und Fragment ihre sichtbaren Zustände, Versätze und Steuergrößen zu. Die stufengenauen RGBA-Ebenen liegen unter [states](states). Die Bewegungsatlanten sind separate Exporte daraus.

Die Wiederaufbauvorschau startet mit genau der sichtbaren Resttextur von P1 nach Bruch in Stufe 10 und anschließendem Tauen bis Reststufe 6. Aus diesem Bild wächst die Auflage in vier Zwischenschritten zur vollen Materialtextur zurück. Die frei wählbare Fortsetzung aus einem tatsächlich sichtbaren Rest braucht noch eine Wiedergabe im Client. Sie ist als Renderer-Übergang in [#12](https://github.com/simonjacknine/skycoat/issues/12) erfasst.

## Original-Screenshots

Unveränderte WoW-Forever-Aufnahmen aus dem Screenshot-Ordner (3840 × 2160, grüner Studio-Hintergrund). Die Originaldateien sind JPEGs und nicht für die verlustfreie Alpha-Rekonstruktion gedacht.

- [WoWScrnShot_121026_150811.jpg](WoWScrnShot_121026_150811.jpg)
