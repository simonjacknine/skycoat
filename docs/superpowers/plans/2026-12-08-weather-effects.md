# Umsetzung der Wetterreise

> Historical snapshot · [2026-12-08](../../Archive.md) · See the archive for current guidance.

> Historischer Entwurf für den früheren Konturrenderer. Der aktuelle [Profilvertrag](../../effect-architecture.md) ersetzt diesen Plan.

Grundlage ist das freigegebene [Konzept](../specs/2026-12-08-weather-effects-design.md).

1. In Skycoat.lua, Model.lua und Runoff.lua zwei unabhängige Uhren über Live-, Demo-, Pausen- und Speichergrenzen führen. Die Größen age, flow, dropP sowie gespeicherte Massen bei gegensätzlichen Reglerstellungen testen.
2. Gemeinsame Fristen für Außenkanten, Abfluss und Innenflächen einführen. Familien bei übersprungenen Zeichenschritten sichtbar halten. Den Wechsel vom ruhenden zum fallenden Eiszapfen über echte Zeichenaufrufe prüfen.
3. Neun Bildbanken offline erzeugen, Varianten bei der Platzierung auswählen und ihre tatsächliche Alpha-Fläche für Treffer verwenden. Bildanzahl, Einzigartigkeit, Erreichbarkeit, Kontaktpunkte und UV-Spiegelung prüfen.
4. Die bisherige Vier-Phasen-Demo durch eine pro Seed gemischte Wetterreise mit zusammenhängenden Materialübergängen ersetzen. Tatsächlich gezeichnete Familien einschließlich Schneefall über mehrere Seeds erfassen.
5. Den gesamten Lua-Testbestand ausführen, beide ZIPs alternierend messen und den geprüften Build mit Benchmarkmodul im Spielverzeichnis installieren. Der Spieltest erfolgt durch den Nutzer.
