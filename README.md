# Skycoat

Skycoat bringt Tageslicht, Regen, Schnee und Sand an die Rahmen von WoW Forever. Die Optionen findest du über das Symbol am Minimaprand oder mit `/skycoat optionen`.

## Installation

Kopiere den Ordner `Skycoat` nach `Interface/AddOns` deiner Forever-Installation. Danach liegt die Addon-Datei unter `Interface/AddOns/Skycoat/Skycoat.toc`. Die Vorführung startet mit `/skycoat demo`. Mit `/skycoat live` kehrst du zu den Spieldaten zurück. [Addon-Dokumentation und Testbefehle](Skycoat/README.md)

## Entwicklung

Unter `Skycoat/` liegen die Lua-Module und die vom Client geladenen TGA-Texturen. Die Offline-Tests in `tests/` laden das Addon aus seiner TOC-Datei. Du kannst sie mit Python und Lupa ausführen.

```sh
python -m pip install lupa
python tests/run.py
```

Die Skripte in `dev/` erzeugen Wettertexturen und Offline-Vorschauen. Die Bildverarbeitung benötigt NumPy und Pillow. Die Filmrenderer verwenden zusätzlich Lupa, FFmpeg sowie die Linux-Schriften DejaVu und Open Sans. Für eine Vorschau lege ein eigenes Geländebild unter `.cache/terrain.png` ab. Die UI-Referenztexturen lassen sich lokal abrufen.

```sh
python -m pip install numpy Pillow lupa
python dev/preview_art.py .cache/native
python dev/render_preview.py still
```

Mit `SKYCOAT_ART` und `SKYCOAT_TERRAIN` kannst du andere Speicherorte für Referenztexturen und Geländebild wählen.
