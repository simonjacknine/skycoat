# Skycoat · Performancevergleich vom 9. Dezember 2026

Verglichen wurden der Stand von `main` (c71b43d), das erste ausgelieferte Paletten-ZIP, das Paletten-ZIP mit Seitenkanten und der Architektur-Pilot (affd39c). Der aktuelle Paletten-Worktree stimmte beim Test byteweise mit dem zweiten ZIP überein. Zwischen beiden ZIPs unterscheiden sich ausschließlich `Overhang.lua`, `RimMaterial.lua` und `BrushView.lua`. Der Pilot besitzt eine andere Update-Steuerung und ist eine eigenständige Vergleichsbasis.

## CPU-Zeit im Live-Treiber

Mikrosekunden pro simuliertem UI-Bild, einschließlich der Bilder ohne Zeichnung. Jeder Tabellenwert ist der Median der neun Laufmittel. Die Änderung bezieht sich jeweils auf die CPU-Zeit, kleinere Werte sind günstiger.

| Szene | main | Palette vorher | Palette mit Kanten | Pilot | Kanten ggü. vorher | Kanten ggü. main |
|---|---:|---:|---:|---:|---:|---:|
| Klar, mild | 23,8 | 23,8 | 23,6 | 11,8 | -0,9 % | -0,9 % |
| Trockener Frost | 102,3 | 102,6 | 119,1 | 68,3 | +16,1 % | +16,4 % |
| Starker Schnee | 220,3 | 227,2 | 266,0 | 199,7 | +17,1 % | +20,8 % |
| Auftauen | 254,0 | 254,9 | 290,6 | 229,8 | +14,0 % | +14,4 % |
| Starker Regen | 238,8 | 239,6 | 242,4 | 198,5 | +1,2 % | +1,5 % |

Über die drei Seeds stieg die CPU-Zeit in jeder Winterszene. Die Spannweiten der relativen Zunahme lagen bei Trockener Frost 15,9 bis 17,8 %, Starker Schnee 15,3 bis 17,1 %, Auftauen 12,6 bis 18,2 %.

## Teure Einzelbilder

P95 und P99 in Millisekunden. Je 1.200 Bilder eines Laufs wurden sortiert. Die Tabelle zeigt den Median der neun Perzentile. Es werden sämtliche UI-Bilder berücksichtigt.

| Szene | P95 main | P95 vorher | P95 mit Kanten | P95 Pilot | P99 mit Kanten |
|---|---:|---:|---:|---:|---:|
| Klar, mild | 0,042 | 0,045 | 0,043 | 0,088 | 0,801 |
| Trockener Frost | 0,492 | 0,486 | 0,593 | 0,356 | 1,369 |
| Starker Schnee | 1,206 | 1,256 | 1,506 | 1,141 | 2,272 |
| Auftauen | 1,491 | 1,502 | 1,715 | 1,422 | 2,471 |
| Starker Regen | 1,318 | 1,328 | 1,344 | 1,139 | 2,134 |

## Geometrie und Texturen

Mediane aus drei getrennten Zählläufen. Δ wurde für jeden Seed paarweise berechnet. Texturänderungen umfassen Änderungen an Position, Größe, Farbe, Alpha, UV-Koordinaten und Eckpunkten sowie SetTexture und Sichtbarkeit. Vier SetVertexOffset-Aufrufe pro Viereck zählen als vier Änderungen. Die Spalte Bindungen zählt SetTexture-Aufrufe. Die Geometriespalte zählt vollständige Aufrufe von A.edgeClear.

| Szene | Änderungen/s vorher | Änderungen/s mit Kanten | Δ Änderungen/s | Δ davon Eckpunktänderungen/s | Δ Geometrieprüfungen/s | Δ Bindungen/s |
|---|---:|---:|---:|---:|---:|---:|
| Klar, mild | 0,0 | 0,0 | +0,0 | +0,0 | +0,0 | +0,0 |
| Trockener Frost | 2572,7 | 4575,1 | +2038,0 | +893,6 | +567,6 | +2,8 |
| Starker Schnee | 12489,0 | 15921,1 | +3432,1 | +1884,2 | +1262,2 | +29,6 |
| Auftauen | 17040,0 | 21556,1 | +4516,1 | +2308,2 | +974,5 | +18,7 |
| Starker Regen | 14199,5 | 14199,5 | +0,0 | +0,0 | +0,0 | +0,0 |

## Zuordnung zum Renderer

Ein separater Lauf am aktuellen Paket gruppierte die tatsächlichen Texturnachrichten nach der besitzenden Sprite-Familie und kennzeichnete die Aufrufe zur Hindernisprüfung auf ihrem Zeichenpfad. Die Tabelle zeigt für jede Winterszene die drei neuen Familien mit den meisten Schreibaufrufen. Es sind Mediane pro simulierter Sekunde.

| Szene | Häufigste Familie | Zweite | Dritte |
|---|---|---|---|
| Trockener Frost | Reif auf der inneren Kante (885/s) | Reif an Flanken und Unterseite (766/s) | Reif auf der inneren Flanke und Unterkante (387/s) |
| Starker Schnee | Schnee auf der inneren Oberkante (1601/s) | Reif auf der inneren Kante (931/s) | Schnee an Flanken und Unterseite (306/s) |
| Auftauen | Schnee auf der inneren Oberkante (1525/s) | Reif auf der inneren Kante (1374/s) | Schnee an Flanken und Unterseite (715/s) |

## Messaufbau

- Lua 5.1 mit Lupa, simulierte WoW-Forever-Client-API, fünf sichtbare Blizzard-Module einschließlich Spieler, Ziel, Hauptaktionsleiste, Minimap und Questtracker. Festes Layout, 60 UI-Bilder/s, Tag um 12 Uhr, immersive Effektstufe, 100 % Simulationstempo, normale Bewegung, Wischen aus.
- Die Live-Wetter- und Zonenschnittstellen lieferten mildes Wetter oder starken Regen im Wald von Elwynn sowie trockenen Frost oder starken Schnee in Dun Morogh. Für Tauwetter folgten auf 45 Sekunden Schnee ein Wechsel nach Elwynn und fünf Sekunden Vorlauf. Die übrigen Szenen hatten 25 Sekunden Vorlauf, die Schneeszene 45 Sekunden.
- Seeds 677402, 916525 und 60432, drei Zeitläufe je Seed und Szene, je 20 Sekunden. Vier Builds, 180 Zeitläufe und 216.000 gemessene UI-Bilder. Zusätzlich 60 Zählläufe und 15 Zuordnungsläufe. Die Builds liefen in wechselnder, reproduzierbar gemischter Reihenfolge auf demselben CPU-Kern. Jeder Lauf startete mit einer frischen Lua-VM.
- Gemessen wurde die Prozess-CPU-Zeit des Treibers einschließlich fälliger Timer und des gemeinsamen Testclients bei aktivem Garbage Collector. Die Leistungszeiten stammen aus Durchläufen ohne Aufrufzähler. Die Prüfsummen der beiden ZIPs und die Quellen sind im Reproduktionspaket angegeben.
- Die drei main-basierten Builds lieferten pro Seed und Szene dieselbe Schneemasse zu Beginn und am Ende. Auch Frost, Nässe und Flussphase stimmten am Ende überein. Die Ergebnisse enthalten weder GPU-Zeit noch die Kosten des nativen WoW-Texturbackends. Die früher in WoW beobachteten 5–30 % lassen sich daraus nicht ableiten.

## Konsequenz

Die auf die Rahmenmaske gezeichneten Schnee- und Reifschichten sowie die zusätzlichen orientierten Vierecke sind die ersten Kandidaten für eine Optimierung. Wenn Position, Normale, Breite, Tiefe und Hindernisse gleich bleiben, lässt sich dieselbe Platzierungsprüfung weiterverwenden. Bei reinen Farb- oder Alphaänderungen genügen die entsprechenden Texturaufrufe. Lagewechsel, verdeckende UI-Elemente, Abrutschen und Wischen müssen diese Wiederverwendung aufheben. Eine spätere Änderung lässt sich mit denselben Seeds und einer bildweisen Gegenprobe prüfen.
