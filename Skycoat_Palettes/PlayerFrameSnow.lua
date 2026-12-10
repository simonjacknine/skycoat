local addonName = ...
local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\PlayerFrame\\PlayerFrame"
local function phase(effect, name)
    return media .. effect .. "V01" .. name .. ".tga"
end

local function sequence(effect, name, count)
    local paths = {}
    for i = 1, count do paths[i] = phase(effect, name .. string.format("%02d", i)) end
    return paths
end

local function overlay(class, phases, thaw)
    return {
        class = class,
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = 0,
        y = 12,
        width = 198,
        height = 99,
        phases = phases,
        thaw = thaw,
    }
end

local full = phase("S02", "Full")
local snow = sequence("S02", "Grow", 11)
snow[12] = full
local thaw = sequence("S02", "Thaw", 11)
thaw[12] = full

local intact = phase("S04", "Intact")
local cracked = phase("S04", "Cracked")
local lip = sequence("S04", "Grow", 5)
-- The material can arm at 75% coverage, so its matched split source
-- must already be on screen before reaching the final cracked pose.
lip[6], lip[7], lip[8] = intact, intact, cracked
local snowLip = overlay("snowlip", lip, lip)
local rest = phase("S04", "Rest")
snowLip.fracture = {
    intact = intact,
    cracked = cracked,
    texture = phase("S04", "Fragment"),
    rest = rest,
    after = {phase("S04", "RestLow"), rest},
    x = 32,
    y = -8,
    seconds = .72,
    fadeSeconds = .21,
}

SkycoatWeatherProfiles.RegisterProfile("player", "UI-HUD-UnitFrame-Player-PortraitOn", {
    width = 198,
    height = 71,
    layers = {overlay("snow", snow, thaw), snowLip},
})
