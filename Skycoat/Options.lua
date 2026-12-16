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

local root,weatherEffects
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

local function classCheckbox(class)
    local id=class.id
    local setting=proxy(weatherEffects,"class_"..id,Settings.VarType.Boolean,class.label,true,
        function() return A.profileClassEnabled(id) end,function(value) A.setProfileClassEnabled(id,value) end)
    local tip=id=="lightning" and "Requires Lightning reflections and normal motion."
        or "Show this effect on frames with a matching weather palette."
    Settings.CreateCheckbox(weatherEffects,setting,tip)
end

function A.addProfileClassOption(class)
    if not weatherEffects then return end
    classCheckbox(class)
    -- Forever builds a snapshot of the layout when the category is displayed.
    if SettingsPanel and SettingsPanel:IsShown() and SettingsPanel:GetCurrentCategory()==weatherEffects then
        SettingsPanel:DisplayCategory(weatherEffects)
    end
end

local function addWeatherEffects(category)
    weatherEffects=Settings.RegisterVerticalLayoutSubcategory(category,"Weather effects")
    for _,class in ipairs(A.profileClasses) do classCheckbox(class) end
    for _,cadence in ipairs(A.profileCadences or {}) do
        local id=cadence.id
        local setting=proxy(weatherEffects,"hz_"..id,Settings.VarType.Number,cadence.label.." (Hz)",cadence.hz,
            function() return A.profileCadenceHz(id) end,function(value) A.setProfileCadenceHz(id,value) end)
        Settings.CreateSlider(weatherEffects,setting,Settings.CreateSliderOptions(1,60,1),
            "Maximum updates per second for active effects in this category.")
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
    for _, mode in ipairs({"live", "demo", "lang", "kanten", "loop", "schmelze", "schmiede", "klimawechsel",
        "sandsturm", "material", "test"}) do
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
    for _, key in ipairs({"clear", "rain", "snow", "storm", "sand", "fog", "frost", "dew", "wind", "misc", "unknown"}) do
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

local function addPresentations(category)
    local mode = proxy(category, "mode", Settings.VarType.String, "Mode", "live",
        function() return A.runtime.mode end, function(value)
            A.runOptionCommand(value == "test" and "test dusk rain moderate" or A.modeCommands[value] or value)
        end)
    local modeControl = Settings.CreateDropdown(category, mode, modeOptions,
        "Live uses your current zone, time, and weather. Manual test lets you choose the time and weather.")

    local function inTest() return A.runtime.mode == "test" end
    local function testDropdown(key, kind, label, tip, options, get, set)
        -- These session values belong to the running test. Resetting the addon
        -- to defaults returns to Live without starting another test.
        local setting = proxy(category, key, kind, label, nil, get, function(value)
            if inTest() then set(value) end
        end)
        local control = Settings.CreateDropdown(category, setting, options, tip)
        control:SetParentInitializer(modeControl, inTest)
    end
    testDropdown("testTime", Settings.VarType.Number, "Time of day", "Use /skycoat time 06:45 to set an exact time.",
        timeOptions, testTime, function(value) A.runOptionCommand("time " .. timeText(value)) end)
    testDropdown("testWeather", Settings.VarType.String, "Weather", "Changes the weather in the current manual test.",
        weatherOptions, function() return A.runtime.manual.kind end,
        function(value) A.runOptionCommand("weather " .. value) end)
    testDropdown("testLevel", Settings.VarType.Number, "Weather intensity", "Controls how quickly deposits build up in the manual test.",
        levelOptions, function() return A.runtime.manual.level or 0 end,
        function(value) if A.levelNames[value] then A.runOptionCommand("intensity " .. A.levelNames[value]:lower()) end end)
    checkbox(category, "seedRandom", "Randomize demo seed",
        "When off, demos use a fixed seed. Use /skycoat seed 1729 to set it. Changing the seed restarts the current demo.",
        false, "seed random", "seed fixed")
end

function A.registerOptions()
    if root then return true end
    if not (Settings and Settings.VarType and Settings.RegisterVerticalLayoutCategory
        and Settings.RegisterVerticalLayoutSubcategory and Settings.RegisterAddOnCategory and Settings.RegisterProxySetting
        and Settings.CreateCheckbox and Settings.CreateDropdown and Settings.CreateControlTextContainer) then return false end

    local category = Settings.RegisterVerticalLayoutCategory("Skycoat")
    local surfaces = Settings.RegisterVerticalLayoutSubcategory(category, "Frames")
    local demos = Settings.RegisterVerticalLayoutSubcategory(category, "Demos")
    if A.profileClasses then addWeatherEffects(category) end
    checkbox(category, "enabled", "Enable frame weather", "Shows lighting and weather on selected frames.",
        true, "on", "off")
    local profile = proxy(category, "effekt", Settings.VarType.Number, "Effect intensity", 2,
        settingValue("effekt"), function(value) A.runOptionCommand("effect " .. value) end)
    Settings.CreateDropdown(category, profile, profileOptions, "Adjusts effect size, particle count, and how far deposits extend across frame edges. All profiles use the same brightness.")
    local speed = proxy(category, "effectSpeed", Settings.VarType.Number, "Effect speed (%)", 100,
        settingValue("effectSpeed"), function(value) A.runOptionCommand("speed " .. value) end)
    Settings.CreateSlider(category, speed, Settings.CreateSliderOptions(0, 300, 1),
        "Set the speed of particles, slides, falling ice and ripples. At 0% motion pauses while deposits can grow or melt.")
    local simulation = proxy(category, "simulationSpeed", Settings.VarType.Number, "Simulation speed (%)", 100,
        settingValue("simulationSpeed"), function(value) A.runOptionCommand("simulation " .. value) end)
    local range = Settings.CreateSliderOptions(0, 200, 1)
    if range.SetLabelFormatter and MinimalSliderWithSteppersMixin then
        range:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value) return ("%d%%"):format(value) end)
    end
    Settings.CreateSlider(category, simulation, range,
        "Set how quickly snow accumulates, surfaces get wet, and wind builds. 100% is the original rate. Lower values run fewer material updates. At 0% deposits hold and airborne particles keep moving.")
    checkbox(category, "reduced", "Reduce motion", "Holds weather animations and disables lightning reflections.",
        false, "motion reduced", "motion normal")
    checkbox(category, "fractures", "Material fractures", "Play authored breaks on supported weather layers.",
        true, "fractures on", "fractures off")
    checkbox(category, "blitz", "Lightning reflections", "Shows a brief reflection on frames during thunderstorms.",
        false, "lightning on", "lightning off")
    checkbox(category, "minimapIcon", "Show minimap button", "Adds a minimap button that opens these settings.",
        true, "icon on", "icon off")

    for _, key in ipairs(A.moduleKeys) do
        local name, tip = A.moduleNames[key], "Shows weather on this frame."
        if key == "actionbar" then
            tip = "Shows weather along each visible action bar and its end caps. Vertical bars have a top and two side edges."
        elseif key == "xp" then
            tip = "Shows weather on the exposed part of the experience bar. Action Bar 2 covers the left half and Action Bar 3 covers the right half."
        elseif key == "chat" then
            tip = "Shows weather on the outer edge of the selected chat window and visible undocked windows."
        elseif key == "next" then
            name, tip = "Next! Quest Window", "Toggles weather on the Next! quest window and objective bar together."
        elseif key == "nextbar" then
            tip = "Toggles weather on the Next! objective bar independently."
        end
        local command = "module " .. key
        checkbox(surfaces, key, name, tip, true, command .. " on", command .. " off")
    end
    addPresentations(demos)
    Settings.RegisterAddOnCategory(category)
    root = category
    return true
end

function A.openOptions()
    if not (root and Settings and Settings.OpenToCategory) then return false end
    Settings.OpenToCategory(root:GetID())
    -- Forever sends SETTINGS_PANEL_OPEN synchronously. An unavailable panel
    -- must not consume the first-login request.
    return SettingsPanel and SettingsPanel:IsShown() and SettingsPanel:GetCurrentCategory() == root
end
