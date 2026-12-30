# Quest Tracker · Primärer Kopfbereich C60

Refs #5

[Referenzdaten für die Palettenarbeit](reference.json)

Beide Ansichten stammen aus WoW Forever 1.60.1, Build 71346, bei 3840 × 2160 px, 100 % Vorschau und UI-Skala 0,640.

| Studio-Ansicht | Gesamtmaß im Messbild | Originalaufnahme unter `_forever_/Screenshots` |
| --- | ---: | --- |
| [Nativer Gesamtzustand](studio-export-native.json), nur „All Objectives“ sichtbar | 542 × 73 px | `WoWScrnShot_121026_201822.jpg` |
| [Geöffnet · eine Zielzeile](studio-export-one-line.json) | 540 × 192 px | `WoWScrnShot_121026_201813.jpg` |

Der [Quest-Tracker-Adapter](../../../Skycoat/Profiles/Blizzard/ProfileTracker.lua) ordnet beide Ansichten über die Atlasdatei `8268353` demselben Layout `UI-QuestTracker-Primary-Objective-Header-C60` zu. Die Ankertextur `ObjectiveTrackerFrame.Header.Background` misst **300 × 40 UI-Einheiten** und sitzt zentriert im Kopfrahmen mit **260 × 32 UI-Einheiten**. Die Höhe der Questliste hängt vom Inhalt ab. Titel, Filter und Minimieren-Schaltfläche gehören zu den geschützten Bereichen des Kopfes. Modulüberschriften, Questtexte und Bedienelemente der Liste bleiben ebenfalls frei.

Die Alpha-Konturen und die native Abnahme sind offen. Die Bilddateien sind 3840 px breit. Den gerundeten Wert 3841 unter `previewResolution.width` behalten beide Studio-Exporte bei. Beim nativen Gesamtzustand unterscheiden sich die ganzzahligen Y-Grenzen von Screenshot und JSON um einen Pixel. Die Metadaten halten beide Messwerte fest.

## Original-Screenshots

Unveränderte WoW-Forever-Aufnahmen aus dem Screenshot-Ordner (3840 × 2160, grüner Studio-Hintergrund). Die Originaldateien sind JPEGs und nicht für die verlustfreie Alpha-Rekonstruktion gedacht.

- [WoWScrnShot_121026_201822.jpg](WoWScrnShot_121026_201822.jpg)
- [WoWScrnShot_121026_201813.jpg](WoWScrnShot_121026_201813.jpg)

Erster Link: nativer Gesamtzustand. Zweiter Link: geöffnet mit einer Zielzeile.
