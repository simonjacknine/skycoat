# FlareUI · Vorlagen für Skycoat

[Vorlagenübersicht](../README.md) · [FlareUI-Integration #28](https://github.com/simonjacknine/skycoat/issues/28)

Hier sammeln wir geprüfte Referenzen und Messprofile für jedes UI-Element und seine Layoutvarianten. Die Integration und die Prüfung im Spiel stehen noch aus.

## Questtracker

| Zustand | Ablage | Original | Messbild | Studio-JSON |
| --- | --- | --- | --- | --- |
| Quests ausgeklappt, Ziele sichtbar | `QuestTracker/Expanded/` | offen | offen | offen |
| Dieselben Quests eingeklappt, Titel sichtbar | `QuestTracker/Collapsed/` | offen | offen | offen |

Für beide Aufnahmen bleibt der Tracker selbst geöffnet. So lässt sich vergleichen, wie sich seine Höhe und die freie Fläche neben Text, Schaltflächen und gegebenenfalls dem Next!-Questkompass ändern.

1. Den sichtbaren Tracker außerhalb des Kampfes mit `/foreverui flare tracker live` öffnen. Bei **100 %** Vorschau **Neu vermessen** wählen.
2. Auf einfarbigem Hintergrund mit **Screenshot** eine saubere Aufnahme ohne Messlinien erstellen.
3. Position und Skala beibehalten, **Pixelmessung** einschalten und mit der WoW-Screenshot-Taste das Messbild aufnehmen. Mit **JSON kopieren** den Export für diesen Zustand sichern.
4. Die Quests im HUD einklappen und die Aufnahme ab Schritt 1 wiederholen. Beide Exporte getrennt sichern, da sie dieselbe Profil-ID `flare.tracker.native` verwenden.

## Zuordnung der Vorlagen

Die unbeschnittenen Originale bleiben privat. Nur [geprüfte Aufnahmen](../palette-production.md#2-verify-the-reference) mit neutralen Dateinamen veröffentlichen. Pro Zustand liegt der zugehörige Studio-Export als `studio-export.json` bei. Für die Zuordnung prüfen wir Profil-ID, FlareUI-Version, Client-Build, Auflösung, UI-Skala und Vorschau-Skala. Fehlende Messwerte bleiben offen.

Studio kennzeichnet den sichtbaren Originalrahmen `FlareUI_ObjectiveTracker` mit `sample.mode = live`. Die Vorschauen `flare.tracker.preview` und `flare.tracker.header` werden separat geführt.
