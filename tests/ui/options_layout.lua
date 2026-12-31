-- Inspect the native initializer order rather than the order of proxy creation.
local function rows(page)
    local names = {}
    local previous = SettingsPanel:GetCurrentCategory()
    if previous ~= page then Settings.OpenToCategory(page:GetID()) end
    for _, row in ipairs(page.frame.initializers) do
        names[#names+1] = row.heading and "["..row.heading.."]" or row.button or row.setting.variable:sub(9)
    end
    if previous and previous ~= page then Settings.OpenToCategory(previous:GetID()) end
    return table.concat(names, " ")
end

local function check(loadSettingsLast)
    SkycoatDB = {effectSetupComplete=true, effectSpeed=145, simulationSpeed=45,
        profileRates={fast=8}, profileClasses={icechips=false}}
    local C = dofile("tests/client.lua")
    local native = Settings
    if loadSettingsLast then Settings=nil end
    local A = C.load()
    local ui = C.settings
    local function get(key) return assert(ui.variables["SKYCOAT_"..key],key) end
    if not loadSettingsLast then
        Settings.OpenToCategory(get("class_snow").category:GetID())
        assert(not ui.variables.SKYCOAT_class_icechips)
    end
    C.loadAddon("Skycoat_Palettes")
    if loadSettingsLast then
        Settings=native
        C.event("ADDON_LOADED","Blizzard_Settings_Shared")
        Settings.OpenToCategory(get("class_snow").category:GetID())
    end
    assert(A.registerOptions() and #ui.categories==4)
    local root,frames,weather,demos=unpack(ui.categories)
    assert(rows(root)=="[General] enabled effekt minimapIcon Repeat setup [Simulation and motion] simulationSpeed effectSpeed [Accessibility] reduced blitz")
    local frameRows="[Unit frames] player target [Action and experience bars] actionbar actionBarProfile xp "..
        "[Map, quests and chat] minimap tracker chat [Effects by frame] surface surfaceProfile Reset this frame"
    assert(rows(demos)=="[Playback] mode seedRandom [Manual test] testTime testWeather testLevel")
    local modes=get("mode").options()
    assert(modes[1].value=="live" and modes[2].value=="test")
    local expected="[Snow] class_snowfall class_snow class_snowdrift class_snowslide "..
        "[Frost and icicles] class_ice class_glaze class_icefringe class_icechips class_icicle "..
        "[Breaks and fragments] fractures class_snowlip class_iceplate "..
        "[Rain and meltwater] class_rain class_runoff class_rainfilm class_meltwater "..
        "[Wind, fog and storms] class_wind class_icewind class_fog class_storm class_lightning "..
        "[Sand] class_sandstorm class_sand"
    -- The Player Frame supports every registered class. Keep the two lists in sync.
    for id in expected:gmatch("class_([%w_]+)") do frameRows=frameRows.." surface_"..id end
    assert(rows(frames)==frameRows,rows(frames))
    assert(rows(weather)==expected,rows(weather))
    assert(ui.current==weather and ui.visible[get("class_icechips")] and ui.visible[get("class_snowslide")])
    assert(get("effectSpeed").displayed==145 and get("simulationSpeed").displayed==45)
    assert(SkycoatDB.profileRates==nil and not ui.variables.SKYCOAT_hz_fast)
    for _, setting in pairs(ui.variables) do
        if setting.parentControl then assert(setting.control:IsParentInitializerInLayout()) end
    end
    local chips=get("class_icechips")
    assert(chips.parentControl==get("class_icefringe") and chips.watch==get("fractures"))
    assert(not chips.displayed and chips.enabled())
    ui.select("class_icechips",true)
    ui.select("class_icefringe",false)
    assert(not chips.enabled() and chips.displayed)
    ui.select("class_icefringe",true)
    ui.select("fractures",false)
    assert(not get("class_snowlip").enabled() and not get("class_iceplate").enabled() and not chips.enabled())
    C.command("fractures on")
    assert(get("class_snowlip").enabled() and get("class_iceplate").enabled() and chips.enabled())
    ui.select("class_snowslide",false)
    ui.select("class_snow",false)
    assert(not get("class_snowdrift").enabled() and not get("class_snowslide").enabled())
    ui.select("class_snow",true)
    assert(get("class_snowslide").enabled() and not get("class_snowslide").displayed)
    for _,id in ipairs({"pollen","dust"}) do
        A.registerProfileClass({id=id,label=id,category="gentle",sample=function() return 0,false end})
    end
    assert(rows(weather)==expected.." [Additional effects] class_pollen class_dust")
    ui.select("class_pollen",false)
    assert(not A.profileClassEnabled("pollen") and A.profileClassEnabled("dust"))
end

check(false)
check(true)

-- Clients without the optional section header initializer keep all settings.
local C = dofile("tests/client.lua")
CreateSettingsListSectionHeaderInitializer=nil
local A=C.load()
C.loadAddon("Skycoat_Palettes")
assert(not rows(C.settings.categories[3]):find("%["))
for _,class in ipairs(A.profileClasses) do assert(C.settings.variables["SKYCOAT_class_"..class.id]) end
print("Settings order, late material dependencies, saved preferences and optional headers verified.")
