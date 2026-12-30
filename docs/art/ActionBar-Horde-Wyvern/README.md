# Horde · Wyvern an der Hauptaktionsleiste

[Linke Vorlage](Wyvern-Left.svg) · [Rechte Vorlage](Wyvern-Right.svg) · [Referenzdaten](reference.json) · [Studio-Export](studio-export.json) · [Alle UI-Vorlagen](../README.md)

Refs #5 · Geometrie für beide Endstücke · WoW Forever 1.60.1, Build 71346, Interface 16001

Die [Originalaufnahme](WoWScrnShot_121326_202153.jpg) zeigt zwei Wyvern, den Seitenwechsler und eine waagerechte Reihe mit zwölf Tasten. Die [Messaufnahme](ActionBar-Wyvern-Messaufnahme.png) markiert die linke Textur. Der Export enthält beide Seiten. Zwischen der Tastenleiste und der rechten Wyvern bleibt in dieser Ansicht Platz. EXP, Mikromenü, Taschen und Zusatzleisten fehlen im Bild.

## Vorlagen verwenden

Beide SVG-Dateien zusammen mit den zwei unveränderten Aufnahmen im selben Ordner lassen. Die SVGs verknüpfen die Bilder relativ. Zum Bearbeiten in einem SVG-Editor mit Ebenen öffnen. Die Arbeitsfläche jeder Seite hat ein eigenes Koordinatensystem von **154 × 95 UI-Einheiten**. Die Ansicht von 616 × 380 px entspricht einer vierfachen Vergrößerung.

| Ebene | Verwendung |
| --- | --- |
| 01 · Studio reference | Ausschnitt der sauberen 3840 × 2160-Aufnahme, am Texturanker ausgerichtet |
| 02 · Studio measurement | Zum Abgleich einblenden. Die linke Textur trägt die Studio-Messlinien. |
| 03 · Weather artwork | Leere Zeichenebene für eigenes Wetter. Eine Kopie je Effekt und Variante verwenden. |
| 04 · Keep clear | Rot gestrichelte Schutzbereiche für die Gesichter sowie links für Seitenwechsel und Tasten |
| 05 · Approximate contacts | Türkise Hilfslinien für Kopf, zwei Flügelspitzen und Schwanz, je Seite am JPEG abgelesen |

Für Spieltexturen ausschließlich das eigene Wetter exportieren. Die Aussparungen der Flügel bleiben offen. Die Hilfslinien sind Näherungen. Eine genaue Alphakontur setzt zusätzliche verlustfreie Aufnahmen voraus.

## Anker und Messwerte

| Seite | Skycoat-Ziel und Layout | Studio-Pixelbereich | Pixelbereich im Original |
| --- | --- | --- | --- |
| Links | `actioncapleft` · `UI-HUD-ActionBar-Wyvern-Left-C60` | [369, 648) × [901, 1073) | [880, 1159) × [901, 1073) |
| Rechts | `actioncapright` · `UI-HUD-ActionBar-Wyvern-Right-C60` | [2681, 2960) × [901, 1073) | [3192, 3471) × [901, 1073) |

- **Bezugspunkt** ist jeweils `TOPLEFT` der eigenen Textur unter `MainActionBar.EndCaps.LeftEndCap.Texture` bzw. `MainActionBar.EndCaps.RightEndCap.Texture`. Die rechte Position bleibt unabhängig von der Breite der Tastenreihe.
- **Umrechnung** bei 100 % Vorschau und UI-Skala 0,640 ergibt 1,8 px je UI-Einheit. Zu `previewPx` kommt vor dem Runden `previewOriginPx` hinzu, hier rund +511 px in X und 0 px in Y. Die exakte Darstellung misst rund 277,2 × 171 px. Abrunden des Anfangs und Aufrunden des Endes ergeben für beide Seiten eine Messbox von 279 × 172 px.
- **Vorlagenkoordinaten** laufen von links oben nach rechts und unten. Für die Y-Verschiebung im WoW-Anker das Vorzeichen wechseln. Der [Adapter](../../../Skycoat/Profiles/Blizzard/ProfileEndCaps.lua) erkennt die Datei 7948326 als C60 und ordnet die unsuffigierten Wyvern-Atlanten getrennt zu. Die Atlasangabe 240 × 140 beschreibt die Ressource. Maßgeblich für die Vorlage ist die gerenderte Textur.
- **Schutzflächen** stammen aus dem Studio-Export und sind auf den lokalen Ausschnitt begrenzt. Die Gesichtsfelder sind bewusst großzügig gewählt. Auf der rechten Seite fehlen im Bild benachbarte Bedienelemente. Ihre Abstände im vollständigen HUD bleiben zu prüfen.

## Gestaltungsbrief für die Winterpaletten

Für beide C60-Profile gelten die Anker, Schutzflächen und das Original oben. Der warme Braunton der Wyvern bleibt zwischen den Schneetaschen sichtbar. Der Kamm trägt die höchste Bank. Beide Flügelspitzen, der Nacken und die Schwanzspitze erhalten einzelne flachere Auflagen. Die Lücken zwischen den Spitzen bleiben offen. Schnee darf am Ansatz bis zu vier UI-Einheiten über die Kante hängen. Loses Pulver fällt am äußeren Flügel und entlang des Nackens. Die Bewegung verändert die Schneemenge nicht.

| Familie | Wetter und Zustände pro Seite |
|---|---|
| I01 · Reif | Kälte, vier Stufen und eigener Rückgang |
| S02 / R05 · Schnee und Tauwasser | V01 als erste Passprobe, V02–V04 im gemeinsamen Motiv der Hauptleiste. Acht Wachstumsbilder, Vollbild, acht nasse Rückzugsbilder. Halt bei Frost. |
| S01 · Flocken | Schneefall über den Auflagen, gleiche Fallgeschwindigkeit wie bei den Greifen |
| S04 · Rutschen | Schneefall, Wind oder Tauwasser auf liegendem Schnee, drei Dichten mit Klumpen und Pulver. Kein Bruch der tragenden Decke. |
| W01 / W02 · Eiswind und Schneetreiben | Einzelne kalte Böe und drei Sturmverläufe entlang der jeweiligen Silhouette |

## Master und Spieltexturen

Der [Studio-Import](../../../dev/action_studio.mjs) übernimmt je Seite Ziel, Layout, Anker, Maße, Schutzrechtecke und die vier Hilfslinien aus `reference.json`. Der [Wintermaster](../ActionBar-Winter/master.json) ergänzt den Nackenverlauf aus derselben Aufnahme. Alle Koordinaten bleiben lokal in UI-Einheiten. Die Witterungsschichten verwenden feste Leinwände ohne Verschiebung zwischen den Phasen.

| Quelle | Lage und Raster je Seite | Verzeichnis unter `Skycoat_Palettes/Media` |
|---|---|---|
| [I01, S02 und R05](../ActionBar-Winter/README.md) | X 0, Y −14, 154 × 80 UI, 256 × 128 px. RGBA-Bild und Maske je Motiv. | `ActionBar` |
| [S04](../ActionBar-Schneerutschen/README.md) | X 12 links bzw. 54 rechts, Y 0, 88 × 84 UI. Zwei Bahnen je Seite in einer 128 × 128 px großen Zelle. | `ActionBar` |
| [S01](../WinterHarmony/master.json) | X 0, Y −15, 154 × 66 UI. 256 × 64 px pro Zelle. | `Harmony` |
| [W01](../IceWind/master.json) und [W02](../StormGusts/master.json) | X 0, Y −10, 154 × 60 UI. 256 × 64 px pro Zelle. | `IceWind` und `Gusts` |

Die Dateien beginnen mit `WyvernLeft` oder `WyvernRight`. Pro Seite entstehen 75 Standbilder und acht native FlipBooks mit je 32 Zellen. Die [Registrierung](../../../Skycoat_Palettes/Blizzard/ActionBarWinter.lua) zieht das Schneemotiv gemeinsam mit der Haupt- und EXP-Leiste. Bei ruhiger Kälte hält die Auflage. Wind und lockere Klumpen können aussetzen, ohne das Motiv zu wechseln.

## Export und Prüfstand

Die Bilddateien und der JSON-Export liegen unverändert vor. Die Positionen beider Wyvern stimmen in Messbild und Original überein. Die [Prüfung](../../../tests/assets/wyvern_reference.mjs) kontrolliert Prüfsummen, beide Anker, Koordinaten und Vorlagenebenen.

```sh
node dev/export_action_winter.mjs
node dev/export_winter_harmony.mjs
node dev/export_ice_wind.mjs
node dev/export_storm_gusts.mjs
node --test tests/assets/*.mjs
python tests/run.py
node dev/previews/preview_wyvern_winter.mjs /tmp/skycoat-wyvern
```

Der normale Export liest die editierbaren PNGs. `--fit` baut die Ebenen der gesamten jeweiligen Familie neu auf. Die [Vorschau](../../../dev/previews/preview_wyvern_winter.mjs) zeigt beide Ausschnitte nebeneinander. Der Kontaktbogen erhält den grünen Hintergrund. Die MP4 zeigt V03 mit Seed 6257 bei beschleunigten Wetterwechseln. Die Variantenübersicht zeigt V01–V04 im selben Maßstab.

**Stand 14. Dezember 2026 · Refs #5.** Produziert und offline geprüft. Der [Bildtest](../../../tests/assets/wyvern_winter.mjs) kontrolliert alle Phasen und Bewegungszellen. Der [Lua-Test](../../../tests/profiles/profile_wyvern_winter.lua) lädt beide Addons, prüft die Anker und wechselt die beiden Seiten einzeln zwischen Wyvern und Greif.

**Im Client offen.** Bei 0,75 und 1,00 zuerst V01 mit `/skycoat seed 6261`, `/skycoat test night snow heavy` und `/skycoat temperature cold` prüfen. Danach V02–V04, Windstille, `/skycoat weather clear` und `/skycoat temperature mild` prüfen. Dabei XP, Mikromenü, Taschen und Zusatzleisten einblenden. Augen, Flügelöffnungen, erste Taste, Seitenwechsel, Klicks und Reload prüfen. Mit `/skycoat live` zurückkehren.
