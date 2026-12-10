local addonName = ...
local prefix = "Interface\\AddOns\\" .. addonName .. "\\Media\\PlayerFrame\\PlayerFrameS02V01"
local function phase(name)
    return prefix .. name .. ".tga"
end

local full = phase("Full")
SkycoatWeatherProfiles.RegisterProfile("player", "UI-HUD-UnitFrame-Player-PortraitOn", {
    width = 198,
    height = 71,
    layers = {{
        class = "snow",
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = 0,
        y = 12,
        width = 198,
        height = 99,
        phases = {phase("Start"), phase("Light"), phase("Medium"), full},
        thaw = {phase("Rest"), phase("ThawLight"), phase("ThawMedium"), full},
    }},
})
