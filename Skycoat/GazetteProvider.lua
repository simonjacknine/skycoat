-- Optional Addon Gazette API v1. The receiver can load before or after Skycoat.
local addonName = ...
local api = _G.AddonGazette
if api ~= nil then
    if type(api) ~= "table" or api.apiVersion ~= 1 or type(api.Register) ~= "function" then return end
elseif C_AddOns then
    if C_AddOns.DoesAddOnExist and not C_AddOns.DoesAddOnExist("AddonGazette") then return end
    if C_AddOns.GetAddOnEnableState and C_AddOns.GetAddOnEnableState("AddonGazette") == 0 then return end
end

local locale = GetLocale and GetLocale() == "deDE" and "deDE" or "enUS"
local function text(en, de)
    if locale == "deDE" then return de end
    return en
end

-- Keep IDs stable across translations. Append new releases and update the
-- provider header below together with the TOC. Gazette skips cached fetches.
local function getReleases(after)
    local result = {}
    local function release(id, version, date, headline, ...)
        if after and id <= after then return end
        local changes, lines = {...}, {}
        for i, change in ipairs(changes) do lines[i] = change.text end
        result[#result + 1] = {
            id = id, version = version, date = date, headline = headline,
            changes = changes, lines = lines, -- Text fallback for older v1 receivers.
        }
    end
    local function change(kind, en, de)
        return {type = kind, text = text(en, de)}
    end

    release(1, "0.16.0", "2026-12-06", text("Weather on your interface", "Wetter auf der Benutzeroberfläche"),
        change("new", "Customize weather effects in Settings under AddOns → Skycoat.",
            "Passe die Wettereffekte in den Einstellungen unter AddOns → Skycoat an."))

    release(2, "0.17.1", "2026-12-06", text("Weather in combat", "Wetter im Kampf"),
        change("improved", "Weather effects stay visible in combat.",
            "Wettereffekte bleiben im Kampf sichtbar."),
        change("improved", "Snow and ice fit the action bars, minimap, unit frames and objective tracker more closely.",
            "Schnee und Eis passen sich besser an Aktionsleisten, Minikarte, Einheitenfenster und Zielverfolgung an."))

    release(3, "0.17.10", "2026-12-08", text("Rendering and performance", "Darstellung und Leistung"),
        change("improved", "Weather rendering takes less work. Check its cost with /skybench in the optional Skycoat_Benchmark addon.",
            "Die Wetterdarstellung benötigt weniger Rechenaufwand. Mit dem optionalen Addon Skycoat_Benchmark kannst du ihn über /skybench messen."))

    release(4, "0.18.2", "2026-12-08", text("Separate controls for weather and motion", "Wetter und Bewegung getrennt steuern"),
        change("new", "Use /skycoat simulation 50 to let snow build up and melt at half speed while animations keep their pace.",
            "Mit /skycoat simulation 50 wächst und schmilzt die Schneedecke halb so schnell. Die Animationen behalten ihr Tempo."))

    release(5, "0.18.4", "2026-12-08", text("Snow and icicle growth", "Schneedecken und Eiszapfen"),
        change("improved", "Effect intensity changes the density of snow. Flakes settle in more varied places.",
            "Die Effektstärke beeinflusst die Schneedichte. Flocken bleiben an unterschiedlichen Stellen liegen."),
        change("new", "Fully grown ice crystals can break apart.",
            "Ausgewachsene Eiskristalle können zerbrechen."))

    release(6, "0.19.0", "2026-12-10", text("Weather palettes for the HUD", "Wetterpaletten für das HUD"),
        change("new", "Skycoat selects artwork to match each supported frame and its layout.",
            "Skycoat wählt für jedes unterstützte UI-Element die zum Layout passende Wettergrafik aus."),
        change("important", "Each layout needs matching artwork. Install Skycoat_Palettes alongside Skycoat for the winter effects.",
            "Jedes Layout benötigt passende Grafiken. Installiere für die Wintereffekte Skycoat_Palettes zusammen mit Skycoat."),
        change("fixed", "Light snowfall no longer covers as much of a clear surface as heavy snowfall.",
            "Bei leichtem Schneefall bedeckt der Schnee eine freie Fläche nicht mehr so stark wie bei heftigem Schneefall."))
    return result
end

local provider = {
    schemaVersion = 1,
    currentReleaseId = 6,
    currentVersion = "0.19.0",
    profile = {
        title = "Skycoat", category = "interface", author = "SimonJackNine",
        logo = 136014, -- Spell_Nature_CallStorm, also used by the minimap button.
        locale = locale, refreshLocale = true,
        description = text("Bring snow, ice, rain and wind to your interface. Configure effects with /skycoat options.",
            "Schnee, Eis, Regen und Wind auf deiner Benutzeroberfläche. Mit /skycoat options passt du die Effekte an."),
    },
    getReleases = getReleases,
}

if api then
    if pcall then pcall(api.Register, addonName, provider) else api.Register(addonName, provider) end
    return
end

local queue = _G.AddonGazettePendingV1
if queue == nil then
    _G.AddonGazettePendingV1 = {{addonName, provider}}
elseif type(queue) == "table" then
    -- Gazette only consumes the first 256 positions, including sparse queues.
    for i = 1, 256 do
        if queue[i] == nil then
            queue[i] = {addonName, provider}
            break
        end
    end
end
