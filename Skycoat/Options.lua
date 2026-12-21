local _, A = ...

A.effectProfileNames = A.effectProfiles
A.modeCommands = {lang="extended", kanten="edges", schmelze="thaw", schmiede="forge",
    klimawechsel="climate-tour", sandsturm="sandstorm"}
A.modeNames = {
    live = "Live", demo = "Weather journey", lang = "Extended weather study", loop = "Five-second loop",
    schmelze = "Snow to sunshine", kanten = "Weathered edges", schmiede = "Mountain to forge",
    klimawechsel = "Jungle and desert", sandsturm = "Tanaris sandstorm",
    material = "Surface deposits", test = "Manual test",
}

local root, weatherEffects, weatherLayout
local entries = {}

-- The native proxy setter already notifies its own listeners. Cache its new
-- value before dispatch so a linked change (e.g. Next!'s bar) still notifies once.
local function proxy(category, key, kind, name, default, get, set)
    local entry = {get = get, last = get()}
    local function write(value)
        if value == get() then return end
        entry.last = value
        set(value)
        entry.last = get()
    end
    entry.setting = Settings.RegisterProxySetting(category, "SKYCOAT_" .. key, kind, name, default, get, write)
    entries[#entries + 1] = entry
    return entry.setting
end

function A.refreshOptions()
    for _, entry in ipairs(entries) do
        local value = entry.get()
        if entry.last ~= value then
            entry.last = value
            entry.setting:NotifyUpdate()
        end
    end
end

-- The companion can temporarily replace the active settings after these
-- native controls have been registered.
local function settingValue(key)
    return function() return A.profileSettings[key] end
end

local function checkbox(category, key, label, tip, default, on, off)
    local setting = proxy(category, key, Settings.VarType.Boolean, label, default,
        settingValue(key),
        function(value) A.runOptionCommand(value and on or off) end)
    return Settings.CreateCheckbox(category, setting, tip)
end

local function section(layout, title)
    if layout and layout.AddInitializer and CreateSettingsListSectionHeaderInitializer then
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(title))
    end
end

local classTips = {
    snow = "Snow that collects on frames. Turning this off also hides loose and blowing snow.",
    ice = "Frost along outer edges and on portrait glass.",
    icefringe = "Short icicles along the rim. Turning this off also hides ice chips.",
    icechips = "Small fragments shed by the frozen fringe. Requires Material fractures.",
    icicle = "Long icicles can grow and thaw even when Material fractures is off.",
    snowlip = "Let a strong gust break off an exposed ledge of settled snow.",
    iceplate = "Let a frozen plate break away as the surface warms up.",
    rainfilm = "A wet surface left by rain or melting snow and ice.",
    runoff = "Drops that run off the frame during rain.",
    meltwater = "Water that drips from thawing snow and ice.",
    fog = "Light haze along the player and target frames, minimap, zone label and primary tracker header.",
    lightning = "Requires Allow lightning flashes on the Skycoat page, normal motion and an effect speed above 0%.",
}

local classControls, lastChild = {}, {}
local hasExtras = false
local function classCheckbox(class)
    local id = class.id
    local setting = proxy(weatherEffects, "class_"..id, Settings.VarType.Boolean, class.label, true,
        function() return A.profileClassEnabled(id) end, function(value) A.setProfileClassEnabled(id, value) end)
    local control = Settings.CreateCheckbox(weatherEffects, setting,
        classTips[id] or "Show this effect on frames with a matching weather palette.")
    classControls[id] = control
    return control
end

-- Particle packs can load before or after Settings. Forever appends new
-- controls to its vertical layout. Move only the new child behind its
-- material, leaving the renderer's registration and drawing order alone.
local function addExtraEffect(class)
    local material = class.particle and class.material
    local parent = classControls[material]
    local rows = parent and weatherLayout and weatherLayout.GetInitializers and weatherLayout:GetInitializers()
    if rows then
        local anchor = lastChild[material] or parent
        for i, row in ipairs(rows) do
            if row == anchor then
                local child = classCheckbox(class)
                child:SetParentInitializer(parent, function()
                    return A.profileClassEnabled(material) and (not class.fragments or A.profileSettings.fractures ~= false)
                end)
                if class.fragments and child.AddEvaluateStateCVar then
                    child:AddEvaluateStateCVar("SKYCOAT_fractures")
                end
                if rows[#rows] == child then
                    table.remove(rows)
                    table.insert(rows, i+1, child)
                end
                lastChild[material] = child
                return
            end
        end
    end
    if not hasExtras then
        section(weatherLayout, "Additional effects")
        hasExtras = true
    end
    classCheckbox(class)
end

function A.addProfileClassOption(class)
    if not weatherEffects then return end
    addExtraEffect(class)
    -- Forever builds a snapshot of the layout when the category is displayed.
    if SettingsPanel and SettingsPanel:IsShown() and SettingsPanel:GetCurrentCategory()==weatherEffects then
        SettingsPanel:DisplayCategory(weatherEffects)
    end
end

local function addWeatherEffects(category, layout)
    weatherEffects, weatherLayout = category, layout
    local classes = {}
    for _, class in ipairs(A.profileClasses) do classes[class.id] = class end
    local function group(title, ids)
        section(layout, title)
        for _, id in ipairs(ids) do classCheckbox(classes[id]) end
    end
    group("Snow", {"snowfall", "snow"})
    group("Frost and icicles", {"ice", "glaze", "icefringe", "icicle"})
    section(layout, "Breaks and fragments")
    local fractures = checkbox(category, "fractures", "Material fractures",
        "Allow snow ledges, ice plates and icicles to break and shed fragments.",
        true, "fractures on", "fractures off")
    for _, id in ipairs({"snowlip", "iceplate"}) do
        classCheckbox(classes[id]):SetParentInitializer(fractures, settingValue("fractures"))
    end
    group("Rain and meltwater", {"rain", "runoff", "rainfilm", "meltwater"})
    group("Wind, fog and storms", {"wind", "icewind", "fog", "storm", "lightning"})
    group("Sand", {"sandstorm", "sand"})
    for _, class in ipairs(A.profileClasses) do
        if not classControls[class.id] then addExtraEffect(class) end
    end
end

local function addPerformance(category, layout)
    local examples = {
        material = "snow buildup, ice and wet surfaces",
        gentle = "slow effects such as fog",
        fast = "falling snow, rain and wind",
        flash = "lightning reflections",
    }
    section(layout, "Maximum updates per second")
    for _, cadence in ipairs(A.profileCadences) do
        local id = cadence.id
        local setting = proxy(category, "hz_"..id, Settings.VarType.Number, cadence.label.." (Hz)", cadence.hz,
            function() return A.profileCadenceHz(id) end, function(value) A.setProfileCadenceHz(id, value) end)
        local tip = "Limits updates for %s. Lower values can save CPU time. Simulation and animation speeds stay the same. Default %d Hz."
        Settings.CreateSlider(category, setting, Settings.CreateSliderOptions(1, 60, 1),
            tip:format(examples[id] or cadence.label, cadence.hz))
    end
end

local function profileOptions()
    local options = Settings.CreateControlTextContainer()
    local tips = {"Show the base layers of the registered palette.",
        "Full weather along frames and exposed edges. This is the default.",
        "Adds snow, frost and runoff over buttons, portraits and other HUD surfaces."}
    for level, name in ipairs(A.effectProfileNames) do options:Add(level, name, tips[level]) end
    return options:GetData()
end

local function modeOptions()
    local options = Settings.CreateControlTextContainer()
    for _, mode in ipairs({"live", "test", "demo", "lang", "loop", "kanten", "material",
        "schmelze", "schmiede", "klimawechsel", "sandsturm"}) do
        options:Add(mode, A.modeNames[mode])
    end
    return options:GetData()
end

local function timeText(minute)
    return ("%02d:%02d"):format(math.floor(minute / 60) % 24, math.floor(minute) % 60)
end

local function testTime() return math.floor(A.runtime.manual.minute) % 1440 end

local function timeOptions()
    local options = Settings.CreateControlTextContainer()
    local current, preset = testTime(), false
    for _, entry in ipairs({{390, "Morning"}, {780, "Day"}, {1170, "Dusk"}, {1380, "Night"}}) do
        options:Add(entry[1], entry[2] .. " · " .. timeText(entry[1]))
        if entry[1] == current then preset = true end
    end
    if not preset then options:Add(current, timeText(current)) end
    return options:GetData()
end

local function weatherOptions()
    local options = Settings.CreateControlTextContainer()
    for _, key in ipairs({"clear", "snow", "frost", "rain", "fog", "wind", "storm", "sand", "misc", "unknown"}) do
        options:Add(key, A.weatherNames[key])
    end
    return options:GetData()
end

local function levelOptions()
    local options = Settings.CreateControlTextContainer()
    if A.runtime.manual.level then
        for level, name in ipairs(A.levelNames) do options:Add(level, name) end
    else
        options:Add(0, "None")
    end
    return options:GetData()
end

local function addPresentations(category, layout)
    section(layout, "Playback")
    local mode = proxy(category, "mode", Settings.VarType.String, "Mode", "live",
        function() return A.runtime.mode end, function(value)
            A.runOptionCommand(value == "test" and "test dusk rain moderate" or A.modeCommands[value] or value)
        end)
    local modeControl = Settings.CreateDropdown(category, mode, modeOptions,
        "Live uses your current zone, time, and weather. Manual test lets you choose the time and weather.")
    checkbox(category, "seedRandom", "Randomize demo seed",
        "When off, demos use a fixed seed. Use /skycoat seed 1729 to set it. Changing the seed restarts the current demo.",
        false, "seed random", "seed fixed")

    section(layout, "Manual test")
    local function inTest() return A.runtime.mode == "test" end
    local function testDropdown(key, kind, label, tip, options, get, set, enabled)
        -- These session values belong to the running test. Resetting the addon
        -- to defaults returns to Live without starting another test.
        local setting = proxy(category, key, kind, label, nil, get, function(value)
            if inTest() then set(value) end
        end)
        local control = Settings.CreateDropdown(category, setting, options, tip)
        control:SetParentInitializer(modeControl, enabled or inTest)
        return control
    end
    testDropdown("testTime", Settings.VarType.Number, "Time of day", "Use /skycoat time 06:45 to set an exact time.",
        timeOptions, testTime, function(value) A.runOptionCommand("time " .. timeText(value)) end)
    testDropdown("testWeather", Settings.VarType.String, "Weather", "Changes the weather in the current manual test.",
        weatherOptions, function() return A.runtime.manual.kind end,
        function(value) A.runOptionCommand("weather " .. value) end)
    local level = testDropdown("testLevel", Settings.VarType.Number, "Weather intensity", "Clear and unknown weather have no intensity level.",
        levelOptions, function() return A.runtime.manual.level or 0 end,
        function(value) if A.levelNames[value] then A.runOptionCommand("intensity " .. A.levelNames[value]:lower()) end end,
        function() return inTest() and A.runtime.manual.level ~= nil end)
    if level.AddEvaluateStateCVar then level:AddEvaluateStateCVar("SKYCOAT_testWeather") end
end

local function speedSlider(category, key, label, command, maximum, tip)
    local setting = proxy(category, key, Settings.VarType.Number, label, 100,
        settingValue(key), function(value) A.runOptionCommand(command .. " " .. value) end)
    local range = Settings.CreateSliderOptions(0, maximum, 1)
    if range.SetLabelFormatter and MinimalSliderWithSteppersMixin then
        range:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value) return ("%d%%"):format(value) end)
    end
    Settings.CreateSlider(category, setting, range, tip)
end

local function addGeneral(category, layout)
    section(layout, "General")
    checkbox(category, "enabled", "Enable frame weather", "Show weather on the surfaces selected under Frames.",
        true, "on", "off")
    local profile = proxy(category, "effekt", Settings.VarType.Number, "Effect profile", 2,
        settingValue("effekt"), function(value) A.runOptionCommand("effect " .. value) end)
    Settings.CreateDropdown(category, profile, profileOptions, "Choose how much detail appears along the edges and inside frames.")
    checkbox(category, "minimapIcon", "Show minimap button", "Open Skycoat settings from the minimap. Weather on the minimap is controlled under Frames.",
        true, "icon on", "icon off")
    if layout and layout.AddInitializer and CreateSettingsButtonInitializer then
        local label = GetLocale() == "deDE" and "Einrichtung wiederholen" or "Repeat setup"
        local function repeatSetup() A.runOptionCommand("setup") end
        layout:AddInitializer(CreateSettingsButtonInitializer("", label, repeatSetup, nil, true))
    end

    section(layout, "Simulation and motion")
    speedSlider(category, "simulationSpeed", "Simulation speed (%)", "simulation", 200,
        "Controls how fast snow builds up or melts, surfaces get wet and wind builds. Lower values run fewer simulation steps. At 0% deposits hold while particles can move.")
    speedSlider(category, "effectSpeed", "Effect speed (%)", "speed", 300,
        "Controls particles, slides, falling ice and ripples. At 0% motion pauses while deposits can grow or melt.")

    section(layout, "Accessibility")
    checkbox(category, "reduced", "Reduce motion", "Holds weather animations and disables lightning reflections.",
        false, "motion reduced", "motion normal")
    checkbox(category, "blitz", "Allow lightning flashes", "Allow brief reflections during thunderstorms. Requires Lightning under Weather effects and normal motion.",
        false, "lightning on", "lightning off")
end

local function addFrames(category, layout)
    local listed = {}
    local function frame(key, tip, name)
        listed[key] = true
        local command = "module " .. key
        checkbox(category, key, name or A.moduleNames[key], tip or "Shows weather on this frame.",
            true, command .. " on", command .. " off")
    end
    section(layout, "Unit frames")
    frame("player")
    frame("target")
    section(layout, "Action and experience bars")
    frame("actionbar", "Shows weather along each visible action bar and its end caps. Vertical bars have a top and two side edges.")
    frame("xp", "Shows weather on the exposed part of the experience bar. Action Bar 2 covers the left half and Action Bar 3 covers the right half.")
    section(layout, "Map, quests and chat")
    frame("minimap", "Shows weather on the minimap. The minimap button has its own switch on the Skycoat page.")
    frame("tracker")
    frame("chat", "Shows weather on the outer edge of the selected chat window and visible undocked windows.")
    section(layout, "Addons")
    frame("next", "Toggles weather on the Next! quest window and objective bar together.", "Next! Quest Window")
    frame("nextbar", "Toggles weather on the Next! objective bar independently.")
    for _, key in ipairs(A.moduleKeys) do
        if not listed[key] then frame(key) end
    end
end

function A.registerOptions()
    if root then return true end
    if not (Settings and Settings.VarType and Settings.RegisterVerticalLayoutCategory
        and Settings.RegisterVerticalLayoutSubcategory and Settings.RegisterAddOnCategory and Settings.RegisterProxySetting
        and Settings.CreateCheckbox and Settings.CreateDropdown and Settings.CreateControlTextContainer
        and Settings.CreateSlider and Settings.CreateSliderOptions) then return false end

    local category, layout = Settings.RegisterVerticalLayoutCategory("Skycoat")
    addGeneral(category, layout)
    addFrames(Settings.RegisterVerticalLayoutSubcategory(category, "Frames"))
    if A.profileClasses then addWeatherEffects(Settings.RegisterVerticalLayoutSubcategory(category, "Weather effects")) end
    if A.profileCadences then addPerformance(Settings.RegisterVerticalLayoutSubcategory(category, "Performance")) end
    addPresentations(Settings.RegisterVerticalLayoutSubcategory(category, "Demos"))
    Settings.RegisterAddOnCategory(category)
    root = category
    return true
end

function A.openOptions()
    if not (root and Settings and Settings.OpenToCategory) then return false end
    Settings.OpenToCategory(root:GetID())
    -- Forever sends SETTINGS_PANEL_OPEN synchronously. Keep the request
    -- pending if the panel could not open.
    return SettingsPanel and SettingsPanel:IsShown() and SettingsPanel:GetCurrentCategory() == root
end

function A.closeOptionsForSetup()
    if not SettingsPanel or not SettingsPanel:IsShown() then return true end
    SettingsPanel:Close(true)
    -- Let the native panel handle confirmation of other unsaved changes.
    return not SettingsPanel:IsShown()
end
