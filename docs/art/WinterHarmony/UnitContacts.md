# Schnee und Eis an Porträt und Leisten · Refs #5

Vorlage ist [kompakter Winterschnee bis Tiefschnee](../concepts/skycoat_playerframe_concept.jpg).
Für das [Spielerporträt](../PlayerFrame-S02/master.json) und das
[Zielporträt](../TargetFrame-PortraitOn-C60/Winter/master.json) gilt der vermessene
FrameTexture-Anker des jeweiligen Studio-Originals. Die beiden Rahmen haben
unterschiedliche Kontakte, Radien, Namensfelder und Abstände zu den Statusleisten.

* S02 erhält einen durchgehenden, gerundeten First vom Porträt über den Namen bis zum
  äußeren Beschlag. Die Schneehöhe wird in UI-Einheiten entlang der Leiste und am
  Porträt in Grad festgelegt. Nur der äußere Bogen und der abgerundete Abschluss
  dürfen überstehen. S03 und die innere Schneelippe setzen die Schattenseite fort.
* I01 und I02 bleiben auch ohne Schnee lesbar. Die Wölbung der I05-Platte läuft
  vor den beiden Ecken in die Glasur zurück. I03 trägt die hängenden Spitzen.
  Porträt, Stufe, Name, Lebens- und Ressourcenleisten sowie die kompakten
  Unterkanten des Zielrahmens behalten ihre bisherigen Schutzflächen.
* Player V01–V05 und Target V01–V04 behalten Wachstum, Ruhe, S04-Abriss, Rest,
  Reparatur und R05-Tauen. Bei I05 gehören Riss, Rest und fallendes Stück
  zur gleichen Kontur. Maßgeblich sind sowohl die Einzelansicht bei 1× als auch
  die Überlagerung mit Eis im vollständigen HUD.

## Reproduktion

Bei Änderungen an `crown` zuerst `node dev/fit_playerframe_crown.mjs`, dann
`python dev/export_playerframe_snow.py` ausführen.
Danach folgen `node dev/export_playerframe_surface.mjs --fit`,
`node dev/export_playerframe_winter.mjs --fit`, `node dev/export_target_winter.mjs --fit`
und zuletzt `node dev/export_immersive_hud.mjs --fit`. Bei handbearbeiteten
PNG-Ebenen den jeweiligen Fit überspringen. Die Reihenfolge erhält die Abhängigkeit
der inneren Schneelippen von den äußeren Wachstums- und Taustufen.

Die I05-Platten haben mit `span` einen eigenen Höhenbereich. Die Reparatur
folgt der Breite des ablösbaren Teils in Masterpixeln. Der S04-Atlas am
Spieler hat links 48 Pixel Platz für die Drehung. Der angepasste Versatz
hält das Fragment beim Start an der ursprünglichen Position.

Das Modell ergänzt an abgelagertem Schnee einen optischen Reifanteil von
36 % seiner Masse, falls der natürliche Reif oder das Eis schwächer ist.
Diese Unterlage hat keinen Einfluss auf Wasserbilanz und Bruchzustände.
Bei ausgeschalteter Schneeklasse bleibt nur die eigenständige Vereisung.

Studio-Build 71346. Offline mit `tests/assets/unit_snow.mjs`, `tests/assets/target_winter.mjs`,
`tests/assets/player_surface.mjs`, `tests/engine/profile_classes.lua` und dem S04-Prüflauf
`dev/proof_playerframe_snow.py` geprüft. Ingame-Abnahme bei 0,75 und 1,00 offen.
