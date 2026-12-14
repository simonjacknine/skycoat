# Code-Review der Wetterpaletten aus Issue #7

Geprüft wurde der Stand `7a47a4b` auf `skycoat/issue-7-wetterpaletten`. Die Gegenproben verwenden den Lua-5.1-Testclient, registrierte Testpaletten und die Oberflächen- und Ereignisdefinitionen von WoW Forever. Die folgenden Korrekturen gehören zum selben Review.

## Wettermodell und gespeicherter Zustand

| Fund | Korrektur und Gegenprobe |
| --- | --- |
| Bei +12 °C ergaben 15 Minuten starker Schneefall auf einer vorgewärmten Oberfläche je nach Schrittweite 1,67 % oder 65,75 % Schneedeckung. | Ablagerung und Tauen werden über denselben Zeitraum berechnet. Schritte von 0,25 Sekunden und ein einzelner Nachholschritt von 900 Sekunden ergeben beide 1,66 %. [Regressionstest](../tests/profile_world.lua) |
| Leichter Schneefall konnte dieselbe Fläche bedecken wie starker. | Die langfristige Deckung hängt von der Schneestärke ab. Ein vorhandener, tiefgefrorener Belag bleibt beim Wechsel zu leichtem Schneefall erhalten. [Regressionstest](../tests/profile_world.lua) |
| Während eines Kartenwechsels konnten Schneemodell, Taupalette und Eiszapfen das Restklima unterschiedlich auswerten. | Die Temperaturüberblendung steuert jetzt sowohl den Materialzustand als auch die Auswahl der Wachstums- und Taubilder. [Regressionstest](../tests/profile_classes.lua) |
| In einer sandigen Zone konnte ein Sandsturm bei anschließendem Starkregen eine volle Sandauflage hinterlassen. Auch windstille Witterung baute langfristig eine volle Auflage auf. | Ruhender Wüstensand erreicht höchstens 20 % Deckung. Niederschlag wäscht ihn ab. Im Vergleichsfall mit 96 % Bodensand, 90 Sekunden Sandsturm und 90 Sekunden Starkregen bleiben 0,06 % Deckung. [Regressionstest](../tests/profile_world.lua) |
| Bei der Migration alter Spielstände konnte 90 % Regenstärke als 90 % Nässe erscheinen, obwohl nur 2 % Oberflächenfilm gespeichert waren. Fehlerhafte Wetter- oder Bruchzähler konnten vorhandene Ablagerungen entwerten. | Die Migration übernimmt den belegten Regenfilm und das gebundene Eis getrennt. Unbrauchbare Zähler erhalten einen gültigen Startwert. Der Test erhält 2 % Nässe und 80 % Eis. [Regressionstest](../tests/profile_world.lua) |

## HUD und Addon-Integration

| Fund | Korrektur und Gegenprobe |
| --- | --- |
| Endete der Kampf während eines Ladebildschirms, konnte Skycoat im Kampfzustand bleiben. Beim Wechsel zur Gamepad-Oberfläche konnte die alte Leistenauflage stehen bleiben. | Beim Welteintritt liest Skycoat den aktuellen Lockdown-Status. Der Wechsel der Eingabeoberfläche aktualisiert die betroffenen Leisten, Endstücke und die EXP-Leiste. [Ladebildschirm](../tests/profile_layout_events.lua) · [Gamepad-Wechsel](../tests/profile_hud_routing.lua) |
| Die EXP-Auflage blieb sichtbar, wenn sich die Originalgrafik bei gleicher Größe änderte, transparent wurde oder die Leiste ihren Anker wechselte. | Grafik-, Sichtbarkeits- und Platzierungsänderungen lösen die Bindung neu auf. Bei einer Überblendung führt erst der Wechsel zwischen sichtbar und unsichtbar zur Neuberechnung. [Regressionstest](../tests/profile_bindings.lua) |
| Schnelle Änderungen an Aktionsleiste 3 und 4 konnten vorübergehend die falsche Hälfte der EXP-Leiste belegen. | Der gemeldete Einstellungswert gilt sofort. Nach Blizzards zehnsekündigem Cache-Intervall erfolgt der Abgleich. Die [aktuelle Zuordnung](effect-architecture.md#belegung-der-xp-leiste) verwendet seit dem 14. Dezember Leisten 2 und 3. Die Testgrafik misst 1020 × 13, jede Hälfte 510 × 13 UI-Einheiten. [Regressionstest](../tests/profile_xp_split.lua) |
| Beim Öffnen oder Schließen des DaylightUI-Bearbeitungsmodus konnte die Aktionsleistenauflage im falschen Zustand bleiben. Next! wertete einen transparenten Trenner als sichtbar und plante nach Erkennung seiner Leiste weitere Suchaufrufe für fremde Frames. | Die DaylightUI-Befehle aktualisieren die betroffenen Leisten. Next! prüft die Deckkraft des Trenners und beendet die Frame-Suche nach dem ersten Fund. [DaylightUI](../tests/profile_skin_surfaces.lua) · [Next!](../tests/next_bar.lua) |

## Wiedergabe und Vorschau

| Fund | Korrektur und Gegenprobe |
| --- | --- |
| Bei 1 Hz konnte ein Blitz ausfallen oder über seine 450 ms hinaus sichtbar bleiben. Eine Animation konnte bei ganzzahligen Vielfachen ihrer Periodendauer immer dasselbe Bild zeigen. | Anfang und Ende eines Blitzes haben eigene Termine. Wiederholt die gewählte Taktung exakt dieselbe Animationsphase, zeigt die Wiedergabe beim nächsten regulären Termin das nächste vorbereitete Bild. [Wetterwechsel](../tests/profile_weather_transitions.lua) · [Wiedergabe](../tests/profile_playback.lua) |
| Bei reduzierter Bewegung konnte sich das Animationsbild durch eine Änderung der Deckkraft verschieben. Ein bereits während der Pause erfolgter Eiszapfenbruch konnte beim Fortsetzen verspätet abgespielt werden. | Ein gehaltenes Bild bleibt bei Deckkraftänderungen stehen. Während der Pause registrierte Brüche gelten beim Fortsetzen als verarbeitet. [Wiedergabe](../tests/profile_playback.lua) · [Eiszapfen](../tests/profile_icicle.lua) |
| Ein Szenenwechsel konnte bis zum nächsten Klassentakt noch den alten Schnee oder das vorige Regenbild zeigen. Beim Hinzufügen einer zweiten HUD-Fläche wurde auch die erste Fläche neu gezeichnet und ihr nächster Termin verschoben. | Eine neue Szene zeichnet sofort aus ihrem eigenen Zustand. Beim Hinzufügen einer Fläche zwischen zwei Takten zeichnet nur die neue Fläche. [Szenenwechsel](../tests/profile_weather_transitions.lua) · [Treiber](../tests/profile_driver.lua) |
| Bei Simulationsgeschwindigkeit 0 % blieb die Kapitelanzeige der sichtbaren Wetterreise stehen. Im fünfsekündigen Aufnahmeloop unterschieden sich Start und Ende bei einzelnen Regenkanälen und bei Bildraten wie 59 FPS. | Die Reisezeit läuft bei pausiertem Material weiter. Regen, Film, Wind und Dunst erhalten eine periodische Startpose. Die Wiedergabe berücksichtigt die Zyklusgrenze auch zwischen zwei normalen Zeichenterminen. Geprüft bei 59 und 23 FPS sowie mit pausierter Animation. [Getrennte Uhren](../tests/independent_clocks.lua) · [Aufnahmeloop](../tests/scenes.lua) |

## Benchmark

| Fund | Korrektur und Gegenprobe |
| --- | --- |
| Während einer Schneemessung geöffnete Einstellungen konnten an der temporären Vorschau hängen bleiben. Nutzeränderungen und die Position des Minimap-Symbols gingen beim Beenden teilweise verloren. Beim Start zwischen zwei Zeichenterminen konnte die vorherige Vorschau zurückspringen. | Eine bewusste Einstellungsänderung beendet den kontrollierten Schneetest und gilt in der wiederhergestellten Szene. Eine reine Statusabfrage lässt den Test weiterlaufen. Die Minimap schreibt in die Kontoeinstellungen. Der Szenenwechsel sichert die Uhr zum tatsächlichen Startzeitpunkt. [Regressionstest](../tests/benchmark_preview.lua) |
| Ein verschwundener Schneestreifen konnte als erfolgreiche Messung enden. Bei sofortigem Stopp war eine Spitze von null sichtbaren Regionen möglich, obwohl zwei angezeigt wurden. | Beide Messmodi kontrollieren die Sichtbarkeit beider Testschichten. Verschwindet eine Schicht, führt der Bericht den Lauf als unterbrochen. Der Spitzenwert enthält die Startprobe. [Regressionstest](../tests/benchmark_preview.lua) |

## Prüfung

102 von 102 Lua-5.1-Testprogrammen bestanden. Der Offline-Replay lief mit Seed 1729 bei UI-Skalierung 0,75 und 1,00 über je drei Durchläufe. Bei zehn Sekunden konstantem Schnee verzeichnete der vorbereitete Streifen auf beiden Skalierungen 151 UI-Schreibaufrufe und keine Geometrieabfragen. Beim Übergang von Schnee zu klarem Wetter waren es 144 Schreibaufrufe und ebenfalls keine Geometrieabfragen. Diese Zähler beziehen sich auf den Renderer im Replay. Der native CPU-Anteil und die Darstellung mit den Produktionsgrafiken aus Issue #5 bleiben im WoW-Forever-Client zu prüfen. [Replay und Ingame-Messverfahren](performance-0.19.0.md)
