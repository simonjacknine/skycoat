# Skycoat auf CurseForge veröffentlichen

Der [Workflow](../.github/workflows/provider-generate.yml) baut mit [BigWigs Packager 2.7.0](https://github.com/BigWigsMods/packager/tree/01e8631a69c69d7654c788d152630d5fed9e3812) ein ZIP für WoW Forever. In `Interface/AddOns` liegen danach `Skycoat/` und `Skycoat_Palettes/` nebeneinander. Addon Gazette ist auf CurseForge als optionale Abhängigkeit verknüpft. Die Entwicklungsdateien bleiben außerhalb des ZIPs.

| Auslöser | Ergebnis |
| --- | --- |
| Push auf `main` oder manueller Start auf einem Branch | Geprüftes ZIP als Actions-Artefakt, ohne Zugangsdaten |
| Manueller Start auf einem passenden Tag oder Tag-Push bei deaktiviertem Upload | Geprüftes ZIP und zweisprachige `release-notes.md` als getrennte Dateien im Artefakt |
| Erster Lauf beim Anlegen eines neuen `vX.Y.Z`-Tags bei aktiviertem Upload | Zusätzlich Upload des geprüften ZIPs als stabile Version auf CurseForge |

## Einmalig einrichten

Unter **GitHub → Settings → Secrets and variables → Actions** im Repository `simonjacknine/skycoat` hinterlegen.

| Bereich | Name | Wert |
| --- | --- | --- |
| Secrets | `CF_API_TOKEN` | [CurseForge-API-Token](https://authors.curseforge.com/account/api-tokens) eines Kontos mit Uploadrecht für Skycoat |
| Variables | `CURSEFORGE_PROJECT_ID` | Numerische Projekt-ID von **Skycoat** auf CurseForge |
| Variables | `CURSEFORGE_ENABLED` | Zunächst leer lassen. Erst unmittelbar vor dem gewünschten Release auf `true` setzen. |

Den Token ausschließlich als Secret speichern. Für den geprüften Upload erhält ihn nur der letzte Schritt eines getrennten Jobs. Der eingebaute GitHub-Token hat Lesezugriff. Ein persönlicher GitHub-Token ist dafür entbehrlich.

Empfohlen ist eine Tag-Regel für `v*`, die das Anlegen auf Release-Verantwortliche beschränkt und nachträgliche Änderungen und Löschungen unterbindet. Keine parallele automatische Paketveröffentlichung über ein zweites CurseForge-Deployment einrichten.

## Release vorbereiten

1. **Neue Version wählen.** Die sechs importierten Gazette-Einträge bis einschließlich `0.19.0` bleiben der bisherigen Historie vorbehalten. Der erste öffentliche Release 1.0.0 hat die ID 7. Der Provider liefert jeweils nur die installierte Version auf Englisch und Deutsch aus. Es werden keine Einträge aus Git-Commits erzeugt.
2. **Beide Sprachen pflegen.** In [CHANGELOG.md](../CHANGELOG.md) und [CHANGELOG.de.md](../CHANGELOG.de.md) je einen Abschnitt mit derselben Überschrift `## [X.Y.Z] - YYYY-MM-DD` anlegen. Übernommene Entwürfe aus den unveröffentlichten Bereichen verschieben. In [Skycoat.toc](../Skycoat/Skycoat.toc) und [Skycoat_Palettes.toc](../Skycoat_Palettes/Skycoat_Palettes.toc) die Version ohne führendes `v` eintragen. Beide TOCs müssen dieselbe WoW-Forever-Schnittstelle ausweisen.
3. **Gazette aktualisieren.** Mit dem [festgelegten Generator](../README.md#release-builds-with-addon-gazette-bigwigs-and-curseforge) `python dev/gazette.py update` ausführen. Die beiden Changelogs, beide TOCs, `.gazette/Skycoat.json` und `Skycoat/GazetteProvider.lua` gemeinsam einchecken. IDs werden fortlaufend vergeben. Der Generator bleibt für die bestehende Registrierung bei Schema 1. Die aktuelle [Gazette-Integration für BigWigs](https://github.com/simonjacknine/addongazette/blob/b569b31f01bc26790e0e7d14327e9489aa2a23f9/docs/BIGWIGS.md) prüft dieses Schema und den Inhalt des Archivs.
4. **Build prüfen.** Den Stand auf `main` bauen lassen oder unter **Actions → Build Skycoat with Addon Gazette and BigWigs → Run workflow** starten. Im Artefakt `Skycoat-<Version>` liegt `Skycoat.zip`. Beide Ordner im Spiel testen. Mit installiertem Gazette die Registrierung über `/gazette check Skycoat` kontrollieren.
5. **Veröffentlichen.** Nach Freigabe den Upload aktivieren und am geprüften Commit den passenden neuen Tag `vX.Y.Z` anlegen und pushen. Die Version muss mit TOC und neuestem Gazette-Eintrag übereinstimmen. Der Schalter bleibt für weitere neue Tags aktiv, bis er deaktiviert wird. Für eine einmalige Auslieferung danach wieder auf `false` setzen.

## Was die Auslieferung prüft

BigWigs läuft immer mit `-d`. Anschließend [komprimiert Skycoat die Texturen im ZIP verlustfrei](Palettenkomprimierung.md#verlustfreie-komprimierung-beim-paketbau). Erst danach überprüft Gazette die verpackten TOCs und den Provider und erstellt die Prüfsumme. Zusätzlich vergleicht Skycoat alle Dateien beider Spielordner bytegenau mit dem Checkout. Die englischen und deutschen Texte des Tags liegen außerhalb des Spiel-ZIPs. Die Ingame-Texte lädt Skycoat aus dem Provider.

Der Upload-Job prüft die Tag-Zuordnung und die SHA-256-Prüfsummen von ZIP und Markdown erneut. Er sucht bei CurseForge ausschließlich die genaue Forever-Version aus den beiden TOCs. Für Interface `16001` ist dies `1.60.1` mit dem Versionstyp `88568`. Die Datei-ID im Log bestätigt die Annahme durch CurseForge. Die Freischaltung auf der Plattform kann später erfolgen.

**Bei Fehlern** zuerst auf CurseForge prüfen, ob bereits eine Datei angenommen wurde. Der Workflow wiederholt den POST nach einem Timeout nicht. Manuelle Starts, erneute Workflow-Läufe und das Verschieben eines Tags lösen keinen Upload aus. Ein bereits gebauter Tag wird durch späteres Eintragen der Secrets nicht nachträglich veröffentlicht. Bestehende Tags nicht löschen und neu anlegen. Bei Bedarf eine neue korrigierte Version vorbereiten.

## Lokale Prüfungen ohne Zugangsdaten

Mit Python 3.12, Node.js 24 und der [Gazette-Umgebung aus der README](../README.md#release-builds-with-addon-gazette-bigwigs-and-curseforge) im Repository ausführen. Für den BigWigs-Test separate Checkouts von Gazette und Packager verwenden.

```sh
git clone https://github.com/simonjacknine/addongazette.git ../skycoat-gazette-action
git clone https://github.com/BigWigsMods/packager.git ../skycoat-packager
export SKYCOAT_GAZETTE_ACTION_DIR=../skycoat-gazette-action
export SKYCOAT_PACKAGER_DIR=../skycoat-packager
git -C "$SKYCOAT_GAZETTE_ACTION_DIR" checkout --detach b569b31f01bc26790e0e7d14327e9489aa2a23f9
git -C "$SKYCOAT_PACKAGER_DIR" checkout --detach 01e8631a69c69d7654c788d152630d5fed9e3812
python -m pip install --only-binary=:all: --require-hashes -r dev/compression-requirements.txt
python tests/weather_zip.py
python tests/gazette_workflow.py
python tests/bigwigs_workflow.py
python tests/curseforge_workflow.py
```

Der BigWigs-Test baut und komprimiert ein kleines Beispiel in einem temporären Git-Repository. Der Upload-Test verwendet eine simulierte CurseForge-API.

Mit `python dev/compress_weather.py` lässt sich ein noch ungeprüftes BigWigs-Paket unter `.release/Skycoat.zip` lokal komprimieren. Ein anderer ZIP-Pfad kann als Argument angegeben werden. Für die hashgeprüften Pakete werden Linux oder Windows auf x86-64 unterstützt. Für die Auslieferung immer die endgültige Datei prüfen und deren Prüfsumme verwenden.
