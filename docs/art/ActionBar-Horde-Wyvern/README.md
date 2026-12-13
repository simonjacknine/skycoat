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
- **Vorlagenkoordinaten** laufen von links oben nach rechts und unten. Für die Y-Verschiebung im WoW-Anker das Vorzeichen wechseln. Der [Adapter](../../../Skycoat/ProfileEndCaps.lua) erkennt die Datei 7948326 als C60 und ordnet die unsuffigierten Wyvern-Atlanten getrennt zu. Die Atlasangabe 240 × 140 beschreibt die Ressource. Maßgeblich für die Vorlage ist die gerenderte Textur.
- **Schutzflächen** stammen aus dem Studio-Export und sind auf den lokalen Ausschnitt begrenzt. Die Gesichtsfelder sind bewusst großzügig gewählt. Auf der rechten Seite fehlen im Bild benachbarte Bedienelemente. Ihre Abstände im vollständigen HUD bleiben zu prüfen.

## Prüfstand

Die Bilddateien und der JSON-Export liegen unverändert vor. Die Positionen beider Wyvern stimmen in Messbild und Original überein. Die [Prüfung](../../../tests/wyvern_reference.mjs) kontrolliert Prüfsummen, beide Anker, Koordinaten und Vorlagenebenen.

```sh
node --test tests/wyvern_reference.mjs
```

Stand vom 13. Dezember 2026 für #5. Die beiden Vorlagen sind erfasst. Eine eigene Wetterpalette, Phasen, Abriss und Ingame-Abnahme bei UI-Skala 0,75 und 1,00 stehen noch aus. Die Greifenpalette bleibt ausschließlich den Greifen zugeordnet.
