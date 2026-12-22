# Skycoat · Vorlagen für UI-Elemente

Stand 15. Dezember 2026 · Refs #5 · [Wetterpaletten-Matrix](../Skycoat-Wetterpaletten-Matrix.md) · [Layout-IDs und Anker](../effect-architecture.md)

Die Übersicht unterscheidet **gemessene Ansichten**, **technische Entwürfe** aus Rahmendaten und **fertige Wettergrafiken**. Ein gemeinsames Motiv kann mehrere gleich geformte Leisten abdecken. Eine neue Aufnahme ist besonders wichtig, wenn die Silhouette, ein Anker oder die freie Kante wechselt.

## Native Oberfläche

| UI | Im Repo vorhanden | Noch aufnehmen oder ergänzen |
| --- | --- | --- |
| Endstücke der Hauptleiste | [Greifen beider Seiten](ActionBar-Mit-XP/README.md) und [beide Horde-Wyvern](ActionBar-Horde-Wyvern/README.md) mit eigenen Winterpaletten V01–V04 | Beide Wyvern im vollständigen HUD mit Taschen, Menü und XP auf Abstand prüfen. Für exakte Alphakanten ein Schwarz-Weiß-Paar ergänzen. |
| Hauptleiste | [Waagerecht mit XP](ActionBar-Mit-XP/README.md), zwölf Tasten mit Rahmen | Senkrechte Hauptleiste mit sichtbarem Rahmen, falls im aktiven Layout verfügbar. |
| Zusatzleisten | [2 links](ActionBar-Mit-XP-Und-Bar2-Links/README.md), [3 rechts](ActionBar-Mit-XP-Und-Bar3-Rechts/README.md), [2 und 3 zusammen](ActionBar-Mit-XP-Und-Bar2-Bar3/README.md). Für [4 und 5 senkrecht](ActionBar-Vertikal/README.md) existiert ein Rasterentwurf. | Zuerst 4 allein und 4 + 5 senkrecht. Dann 2/3 senkrecht und 4/5 waagerecht. Kurze Reihe und Spalte mit sechs Tasten, 6 × 2, 4 × 3 sowie elf Tasten in drei Reihen für die freie Restkante. 6–8 bei abweichenden Konturen aufnehmen. |
| Erfahrungsleiste | [Drei XP-Master und eine Kontrollansicht](XP-Bar-Varianten/README.md) für die volle, rechte, linke und gesperrte Wetterfläche. [Wintergrafik](ActionBar-Winter/README.md) am Atlas 1020 × 13 | Projektion im normalen HUD und verlustfreie Alphakanten prüfen. Beide Zusatzreihen zusammen liegen für Build 71427 als Bildkontrolle vor. Erholt und XP mit Rufleiste als Zusatzkontrolle. |
| Spielerrahmen | [Porträt und Master](PlayerFrame-S02/README.md) mit 198 × 71, [Winter](PlayerFrame-Winter/README.md) und [Oberflächen](PlayerFrame-Surface/README.md) | Für die Standardform genügt der Master. Den ursprünglichen Studio-Rohexport bei Gelegenheit ergänzen. Fahrzeug- und Ersatzrahmen sind eigene, derzeit nicht unterstützte Profile. |
| Zielrahmen | [Normales Ziel mit C60-Porträt](TargetFrame-PortraitOn-C60/README.md), 194 × 68 | Gold-Elite, geflügelter Boss, seltenes Ziel mit silbernem und mit goldenem Flügelornament. Standardform ohne C60 mit 192 × 67 aufnehmen, falls vorhanden. |
| Minimap | [Fester Standardring und Gebietsleiste](Minimap-Standardring/README.md) mit umliegenden Bedienelementen | Drehende Karte mit feststehender Kreisunterlage. Ausdrücklich als C60 ausgewiesene Ringvarianten separat erfassen, wenn der Client sie liefert. |
| Questtracker | [C60-Kopf „All Objectives“](QuestTracker-PrimaryHeader-C60/README.md), allein und mit einer Zielzeile | Standardkopf ohne C60, sofern vorhanden. Leer, eingeklappt und mit mehreren Quests als Kontrollansichten für Anker und Freiraum. |
| Chat | [Rechte Außenkante von ChatFrame1](ChatFrame1-RightRail/README.md) | Angedockt und abgedockt, jeweils mit und ohne Eingabefokus. Unterkante, Tabs und Eingabe sichtbar lassen. Größenänderung und transparenten Hintergrund mitprüfen. |

## Zusätzliche Oberflächen

| UI | Fehlende eigenständige Studio-Referenzen |
| --- | --- |
| Next! / QuestTargets · Hauptfenster | Einzelner Kompass und unterer Metallrand des Questfensters mit sichtbarem Inhalt. |
| Next! / QuestTargets · Target Picker | Fester Kopf 268 × 31 mit und ohne Suche, persönliche Liste, Kampfhinweis und Gamepad. [Quellmaße und Clientprüfung](../effect-architecture.md#next-und-questtargets) |
| Next! / QuestTargets · Zielleiste | Waagerechte und senkrechte Anordnung, jeweils ohne und mit sichtbarer Grundplatte. Zwischenräume, Füllung und Rand erfassen. |
| UI-Adapter · FlareUI 7.2.7 | Spieler- und Zielring, 244er Bronzeminimap, 250er Trackertitel mit und ohne C60, dünne XP-Leiste und Aktionsleisten mit Einzelfassungen in beiden Richtungen. |
| UI-Adapter · DaylightUI 2.6.3 | Spieler- und Zielporträtband, freier Minimapring, Tracker mit Linie bzw. Kasten sowie waagerechte und senkrechte Leisten mit Panel bzw. Square70. |

Für die optionalen Oberflächen jeweils die installierte Version festhalten. Nur tatsächlich verfügbare Formen aufnehmen. Eine Freigabe für eine Standardform lässt sich nicht auf anders geformte Skins übertragen.

## Nächste Aufnahmen

1. **Leiste 4, dann 4 + 5 senkrecht.** Mit gleicher Skalierung vergleichen, welche Kanten zwischen den Leisten sichtbar bleiben.
2. **XP und Horde im vollständigen HUD.** Leisten 2 und 3 einzeln und gemeinsam umschalten. Den Abstand zur rechten Wyvern mit eingeblendetem Menü prüfen.
3. **Zielornamente und drehende Minimap.** Die äußere Silhouette und die freie Fläche über den Bedienelementen sind hier entscheidend.
4. **Chat, Questtracker und Next!** Die Bedienzustände je Fenster getrennt erfassen. Weitere Leistenraster und die genutzten Skins ergänzen.

Pro Ansicht die unveränderte native Aufnahme, das Messbild und den zugehörigen Studio-JSON-Export zusammen ablegen. Möglichst 3840 × 2160, 100 % Vorschau und einen einfarbigen Hintergrund verwenden. Für den Ausschnitt im Original `captureRange` verwenden, sofern vorhanden. Die ungerundete Position bei simulierten Auflösungen ist `previewOriginPx + previewPx × simulation.fitScale`. Bei nativer Ansicht und 100 % Zoom genügt `previewOriginPx + previewPx`. Erst am Ende die Außenkanten runden. Für genaue Alphakonturen zusätzlich zwei deckungsgleiche, verlustfreie Aufnahmen auf Schwarz und Weiß anfertigen. Die spätere Prüfung im Spiel bei UI-Skala 0,75 und 1,00 separat dokumentieren.
