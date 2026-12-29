# PlayerFrame · Eisglasur, Eisabriss und Tauwasser

Refs #5 · Refs #12 · Welle 1 · produziert und offline geprüft. Die Abnahme im Client steht aus.

Der native PlayerFrame nutzt das Layout `UI-HUD-UnitFrame-Player-PortraitOn` und die 198 × 71 UI-Einheiten große Textur `PlayerFrame.PlayerFrameContainer.FrameTexture`. Der [Master](master.json) übernimmt die Koordinaten der [Winterpalette](../PlayerFrame-Winter/master.json) und die Messwerte des [S02-Masters](../PlayerFrame-S02/master.json). Die [Originalaufnahme](../PlayerFrame-S02/WoWScrnShot_121026_150811.jpg) stammt aus WoW Forever 1.60.1, Build 71346, 3840 × 2160 bei effektiver UI-Skala 0,640. Ein separater Studio-Rohexport für dieses Spielerprofil liegt hier nicht vor. Die neue Bahn ist am Original geprüft und braucht noch die Sichtprüfung im Spiel.

## Ebenen und Auslöser

| Effekt | Klasse und Variante | Verhalten |
| --- | --- | --- |
| [R03](../Rain/README.md) | `rainfilm` | Die gemeinsame Regenpalette liefert vier Filmstufen für die Leisten und eigene Ablaufbahnen am Porträtring. Regen und Tauwasser speisen getrennte Mengen. Sichtbar ist die größere. |
| I02 | `glaze` V01 | Eis nutzt die Kontaktmaske der Rahmenkanten. Frost auf Schnee oder gefrierendes Wasser lassen die Schicht wachsen. Trockener Reif allein bleibt I01. Fünf Stufen und vier eigene Taubilder. |
| I05 | `glaze` mit Schalter `iceplate` V01 | Die Platte ist rechts außen befestigt. Ab 75 % Last wird sie bruchbereit, die erste Erwärmung löst sie. Ohne I05 folgt die intakte Platte der normalen Taureihe. |
| R05 | `snow` V01–V05 | Alle fünf S02-Motive behalten ihre Landeposition. Die erste warme Probe innerhalb derselben Stufe behält das sichtbare Motiv. Elf abnehmende Stufen pro Motiv bilden einen nassen Rand und einzelne Inseln. Für S04 begrenzt die jeweilige Restmaske der Bruchstufen 9–12 die Taufolge. Am Ende ist nur noch R03 sichtbar. |

`Contact.png` (512 × 256 px) bestimmt die Ausdehnung und Reflexe von `Ice.png`. Der Export nutzt `Water.png` als Farbvorlage für tauendes Eis. Die fünf RGBA-Masken `R05Vxx.png` auf der jeweiligen 256 × 128 px großen S02-Leinwand steuern Inseln, Saum und Glanz. R03 und R05 haben keinen eigenen Bruch. Ihr Wasser kann bei erneuter Kälte in die Eisbank übergehen. Die Materialuhr bleibt unabhängig von der Abspielgeschwindigkeit.

### Schneedecke und Restkante am linken Porträtbogen

Jede R05-Stufe übernimmt die Silhouette der entsprechenden Wachstumsstufe. Zuerst ändert sich der Glanz. Unterhalb von Stufe 5 löst die rote Maskenebene zusätzlich die dünnen Stellen auf. Grün gewichtet den feuchten Saum, Blau steuert die Reflexe. Beim Wechsel in der Mitte der Reihe bleibt die Kuppe damit erhalten. Als Beispiel belegt V01 in Wachstumsstufe 6 rund 55,8 % der aufsummierten Alphawerte des Vollbilds. Das nächste Taubild auf Stufe 5 erreicht 45,4 % gegenüber 13,7 % im früheren Export. Vor dem Ausblenden sind in Taustufe 1 noch 2,1 % übrig.

Für S04 kontrolliert der Export pixelweise die Schnittform. Bei jeder der vier Bruchstufen eines Motivs muss die jeweilige Restmaske exakt der Schnittmenge aus Wachstumsbild und Restmaske der Vollauflage entsprechen. Erst dann dürfen die vier Stufen die drei Anschlussbilder dieses Motivs teilen. Nach dem Abriss begrenzt die tatsächliche Restkante alle Taubilder. Bei erneutem Schneefall wächst zunächst die Fläche hinter der freien Kante über die vorhandenen Restbilder der Stufen 9–12. Die drei zusätzlichen Bilder füllen den Spalt vom Ansatz nach außen auf. Die Verteilung berücksichtigt die fehlende Deckung je Bildspalte und die Körnung der zugehörigen R05-Maske.

Der erste Reparaturschritt benötigt eine Schneemenge über 11/12. Wie beim Target zählt der Renderer Viertel des verbleibenden Wegs zur Vollauflage ab dem größeren Wert aus 8/9 und dem Tiefstand nach dem Abriss. Ein Spalt, der bei fast voller Masse entstanden ist, kann sich dadurch über mehrere kleinere Schritte schließen. Die ganze Folge verwendet den vorhandenen S02-Texturplatz. Bruchbahn und FlipBook bleiben unverändert.

### Freie Außenkante I05

Die 64 × 256 px große Leinwand liegt 189 UI-Einheiten rechts und 10 unter dem Ursprung. `Intact.png`, `Cut.png`, `Crack.png`, `Rest.png` und `Fragment.png` teilen sie. Die Bruchmaske trennt das äußere Stück bei lokalem Drehpunkt (17, 45) px ab. Die ersten vier Zellen des nativen FlipBooks ergänzen den Rest bei Nullversatz pixelgenau zum Rissbild. Dann dreht sich die Scholle nach außen und rutscht mit 21 kleinen Splittern ab. Die [Bahn](path-ui.json) führt über 24 Bilder in einer Sekunde um 15,5 UI-Einheiten nach rechts und 61,5 nach unten. Die letzten 0,21 Sekunden blenden aus. Position, Drehung und Splitter sind im Atlas vorbereitet.

Der Rest bleibt bis zum Ende des Clips verankert. Währenddessen hält der Renderer das nächste Materialbild bereit. Bei Wärme folgen kleinere Restbilder. Wenn neue Masse hinzukommt, nimmt die Restkante zuerst wieder ihre volle Länge ein. Drei Anschlussbilder schließen danach den Spalt. Der Fortschritt basiert auf der Masse oberhalb des seit dem Bruch erreichten Tiefstands, frühestens oberhalb von 60 %. Erneute Kälte ohne Materialzuwachs lässt die Kante stehen. Eine vollständig zugewachsene Platte bleibt bis zum Verbrauch der Ablagerung gegen einen zweiten Abriss gesperrt. Speichern und Laden bewahren Tiefstand und Bruchzustand.

## Reproduktion

Vom Repository-Stamm mit Node 20+, ImageMagick 7, FFmpeg, DejaVu Sans und Python mit Lupa und Pillow ausführen. Die Umgebungsvariable `PYTHON` kann auf den Interpreter der virtuellen Umgebung zeigen.

```sh
node dev/export_playerframe_surface.mjs
python tests/run.py
node --test tests/assets/particles.mjs tests/assets/player_surface.mjs
python dev/proof_playerframe_snow.py
node dev/previews/preview_playerframe_winter.mjs /tmp/skycoat-surface 6257 --surface --movie
python dev/replay_playerframe.py /pfad/zum/Skycoat-Partikel-Testbuild.zip
```

Der Export verarbeitet die vorhandenen S02- und S04-Texturen als Eingabe. Er schreibt die Bindungsdaten und 165 TGA-Dateien nach `Skycoat_Palettes/Media/PlayerFrame/Surface`. 245 Tauzuordnungen teilen 125 verschiedene R05-Dateien. Die 15 neuen S04-Anschlussbilder benötigen zusammen rund 1,88 MiB im unkomprimierten Paket. Die Lua-Registrierung bindet diese R05-Dateien direkt ein. `--fit` beim Export baut die editierbaren PNG-Ebenen aus den hinterlegten Formen neu auf und überschreibt manuelle Änderungen. Der normale Export liest die gespeicherten Ebenen.

Die beiden Clips verwenden kontrollierte, beschleunigte Wetterwerte und die Texturentscheidungen des Lua-Treibers. Der Offline-Player emuliert die native Animationszeit. Das Bild `Overlay.png` behält den grünen Studiohintergrund. Die Clips und Kontaktbögen verwenden außen einen dunklen Hintergrund. Die Vorschau gibt keine Client-FPS wieder.

## Historischer Vergleich der Offline-Kosten vor der neuen S04-Reparatur

Referenz ist der Partikel-Testbuild mit SHA-256 `8ab6b61b0e7465b7814f53d51c117864f773969408e5d75025b0de963d2fdf0e`. Lua 5.1, Seed 6257, Effektstufe 3, −12 °C, 600 Schritte Vorlauf und sieben abwechselnde Läufe zu je 12.000 Schritten mit 0,25 s Modellzeit. Gemessen wird die CPU-Zeit für Wettermodell plus Treiber pro Schritt. Tabellenwerte sind die Mediane der Laufmittel bzw. der einzelnen P95-Werte. Die Uhr hat Mikrosekundenauflösung. Manche Ausreißer erhöhen den Mittelwert über das gerundete P95.

| Szene | Mittel vorher → neu in µs | P95 vorher → neu in µs | Texturwechsel vorher → neu | Sichtbare Regionen am Ende | RGBA der sichtbaren Texturen in MiB |
| --- | --- | --- | --- | --- | --- |
| Starker Schnee | 12,94 → 15,05 | 15 → 17 | 2330 → 2330 | 10 → 12 | 16,883 → 17,445 |
| Ruhendes Eis mit Schnee | 11,15 → 12,64 | 11 → 13 | 0 → 0 | 4 → 6 | 0,875 → 1,438 |
| PlayerFrame abgemeldet | 1,54 → 1,56 | 2 → 2 | 0 → 0 | 0 → 0 | 0 → 0 |

In allen sechs Fällen gab es im Messfenster null abgefragte oder gesetzte Geometrien und null UV-Schreibzugriffe. Der Speicherwert zählt die unkomprimierten sichtbaren Bilddaten einmal pro Pfad. Der zusätzliche I05-Atlas belegt beim Abriss 2 MiB. GPU-Kosten, Client-Cache, tatsächlicher Speicherverbrauch und FPS bleiben im Spiel zu prüfen. Die [CPU-Zeit im Spiel](../../effect-architecture.md#ingame-messen) mit einem externen Addon wie Addon Profiler messen.

## Abnahme im Spiel

1. `Skycoat` und `Skycoat_Palettes` aktivieren. Mit `/skycoat seed 6257`, `/skycoat test night snow heavy` und `/skycoat temperature cold` bis zur geschlossenen Platte warten.
2. Mit `/skycoat weather clear` und `/skycoat temperature mild` den Abriss auslösen. Riss, Abgang rechts, haftenden Rest, Tauwasser und vollständiges Trocknen prüfen.
3. Im zweiten Durchlauf bei sichtbarem Rest mit `/skycoat weather snow` und `/skycoat temperature cold` neuen Schnee zuführen. Die Kante soll aus der sichtbaren Form zuwachsen. Danach wieder erwärmen und auf einen doppelten Abriss prüfen.
4. Unter den Wettereffekten nur **Breakable ice plates** abschalten. Die Glasur soll vollständig erhalten bleiben und bei Wärme normal abtauen. Außerdem Reload, Klicks, Buffs und Lesbarkeit bei 0,75 und 1,00 prüfen. `/skycoat live` beendet den Test.
