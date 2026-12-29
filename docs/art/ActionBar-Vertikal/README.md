# ActionBar 4 und 4 + 5 · Winter V01

Refs #5 · Technischer Entwurf für das Standardraster. Die unbeschnittenen Originale, Messaufnahmen und Studio-JSON für beide Ansichten sowie die Prüfung in WoW Forever stehen aus. Die vier waagerechten Studio-Aufnahmen belegen diese Ansichten nicht.

## Geometrie und Motiv

Das Profil `Blizzard-ActionBar-Vertical` bindet an die linke obere Ecke der jeweiligen Leiste. Die Maße stammen aus dem Forever-Clientcode unter `Interface/AddOns`.

| Quelle | Vorgabe |
|---|---|
| `Blizzard_ActionBar/Shared/MultiActionBars.xml` und `Blizzard_EditMode/Mainline/EditModeManagerOverrides.lua` | Rechts steht 4 (`MultiBarRight`), links davon 5 (`MultiBarLeft`). |
| `Blizzard_ActionBar/Shared/ActionBarTemplate.xml` und `Blizzard_EditMode/Mainline/EditModePresetLayouts.lua` | 12 Felder à 45 UI-Einheiten, 11 Abstände à 2. Die Spalte misst 45 × 562. |
| `Blizzard_EditMode/Shared/EditModeManager.lua`, `UpdateRightActionBarPositions` | Standardabstand zum rechten Bildschirmrand und zwischen den Leisten jeweils 5 UI-Einheiten vor Skalierung. |

Die gesamte Knopffläche und der Fuß bleiben frei. Oben sitzt eine zusammenhängende Schneekappe einschließlich der beiden Ecken. Seitlich haftet der Schnee in unregelmäßigen Taschen. Bei Leiste 4 reichen die Grafiken links 2 und rechts 4 Einheiten nach außen, bei Leiste 5 umgekehrt. So bleibt im Standardlayout mindestens eine Einheit Abstand zwischen den Auflagen. Die Grafik von 4 bleibt beim Zuschalten von 5 bestehen. Manuell geänderte Abstände sind separat zu prüfen.

## Zustände

V01 pro Leiste. I01 verteilt Reif entlang der beiden Außenkanten und der oberen Ecken. Die mittlere Oberkante bleibt teilweise frei. Die [gemeinsame Materialberechnung](../../../dev/ice_contact.mjs) läuft beim Export. S02 wächst bei Schneefall über neun Mengenstufen, bleibt bei Kälte liegen und geht bei Tauwetter über R05 zum leeren Zustand zurück. S01 zeigt Flocken. Bei Wind spielt W02 die [Böenpalette](../StormGusts/README.md) mit `Head` für die Oberkante und `Flank` für beide Seiten. Auch [lose Schneeklumpen](../ActionBar-Schneerutschen/README.md) gleiten ab Balanced von den oberen Ecken und den seitlichen Taschen ab. Alle drei Bewegungen nutzen native FlipBooks. Bruch ist für diesen Entwurf ohne vermessene Abgangsbahn nicht anwendbar.

Alle Maße der [Ebenen und Masken](master.json) sind in lokalen UI-Einheiten relativ zu TOPLEFT angegeben, Y zeigt im Master nach unten. Die Texturauflösung ist davon unabhängig. Die drei Streifen jeder Schicht bleiben über alle Zustände an ihrem festen Anker.

## Export und Prüfung

Im Stammverzeichnis mit Node.js, ImageMagick, Python mit `lupa.lua51` und FFmpeg ausführen.

```sh
node dev/export_action_vertical.mjs
node --test tests/assets/action_vertical.mjs
python tests/run.py
node dev/previews/preview_action_vertical.mjs /tmp/skycoat-vertical
```

Der normale Export liest die 24 PNG-Ebenen, erzeugt 162 TGA-Dateien einschließlich der zwölf seitlichen Rutschatlanten in `Skycoat_Palettes/Media/ActionBarVertical/` und schreibt `ActionBarVerticalData.lua`. Nur `--fit` ersetzt die editierbaren Ebenen aus dem vorhandenen Schneematerial und den Konturen des Manifests. Die Vorschau liest die tatsächlichen Texturpfade, Anker und Zustände aus dem Lua-Testclient. Sie zeigt die geschützten Flächen, einen Kontaktbogen und 20 Sekunden beschleunigtes Wetter.

Offline geprüft wurden beide Belegungen, das Zu- und Abschalten von 5 bei voller Auflage, die Rückkehr zur waagerechten Palette, Kälte, Tauen, Klassen und Geschwindigkeitsregler. Auf beiden Spalten liefen je 1.200 Wiederholungen eines unveränderten Zustands ohne neue Texturzuweisung oder Lua-Wechsel der Atlaszelle. Das ist keine Messung der Bildrate im Spiel.

Für die Abnahme beide Standardansichten bei UI-Skala 0,75 und 1,00 mit `/skycoat test night snow heavy` prüfen. Leiste 5 ein- und ausblenden, die rechte Bildschirmkante, den Zwischenraum, Tastenkürzel, Proc-Leuchten, Klicks und Reload kontrollieren. Danach `/skycoat weather clear` und `/skycoat temperature mild` für den Abbau verwenden. Mit `/skycoat live` zur Live-Simulation zurückkehren.
