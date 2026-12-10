local _, B = ...
local key, layout = "SkycoatBenchmarkSnow", "Benchmark snow strip"
local media = "Interface\\AddOns\\Skycoat_Benchmark\\Media\\"
local function sequence(prefix, count)
    local paths = {}
    for i = 1, count do paths[i] = media .. prefix .. i .. ".tga" end
    return paths
end

-- The comparison replay exports these test strips from the old tracker’s
-- submitted snow quads. They display only on the companion’s own frame.
local profile = {width=300, height=40, layers={
    {class="snow", point="BOTTOM", relativePoint="TOP", x=0, y=0, width=512, height=32,
        phases=sequence("OverBank", 3)},
    {class="snowfall", point="BOTTOM", relativePoint="TOP", x=0, y=0, width=512, height=32,
        phases=sequence("Snowfall", 8), frameSeconds=1/15},
}}
local frame
local function resolve()
    return layout, frame, frame, profile.width, profile.height
end

function B.mountSnowProfile()
    local A = B.core
    if not frame then
        frame = CreateFrame("Frame", nil, UIParent)
        frame:SetSize(profile.width, profile.height)
        frame:SetPoint("TOP", UIParent, "TOP", 0, -48)
        frame:EnableMouse(false)
        frame:EnableMouseWheel(false)
        frame.ignoreInLayout = true
    end
    frame:Show()
    A.registerWeatherProfile(key, layout, profile)
    A.registerWeatherTarget(key, resolve)
    return function()
        A.registerWeatherTarget(key, nil)
        A.registerWeatherProfile(key, layout, nil)
        frame:Hide()
    end
end

function B.snowVisible()
    return B.core.profileRenderer:isBound(key) and B.core.profileRenderer:visibleRegionCount(key) == #profile.layers
end
