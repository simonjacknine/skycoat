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

local root, weatherEffects
local entries = {}

local function confirmDefaults(category, title)
    if InCombatLockdown() or not StaticPopupDialogs or not StaticPopup_Show then return end
    local dialog = "SKYCOAT_RESTORE_PAGE_DEFAULTS"
    if not StaticPopupDialogs[dialog] then
        StaticPopupDialogs[dialog] = {
            text = "Restore the Skycoat defaults for %s?", button1 = SETTINGS_DEFAULTS, button2 = CANCEL,
            timeout = 0, whileDead = true, hideOnEscape = true,
            OnAccept = function(_, selected)
                if InCombatLockdown() then return end
                for _, entry in ipairs(entries) do
                    if entry.category == selected then entry.setting:SetValueToDefault() end
                end
            end,
        }
    end
    StaticPopup_Show(dialog, title, nil, category)
end

-- Forever also uses its shared vertical layouts for search results, including
-- protected Social / Discord rows. Register only canvases with Settings and
-- keep each native list and its initializers private to the addon.
local function createPage(parent, title)
    local frame = CreateFrame("Frame", nil, nil, "SettingsListTemplate")
    frame:Hide()
    local category
    if parent then category = Settings.RegisterCanvasLayoutSubcategory(parent.category, frame, title)
    else category = Settings.RegisterCanvasLayoutCategory(frame, title) end
    local layout = CreateVerticalLayout()
    frame.Header.Title:SetText(title)
    frame.Header.DefaultsButton.Text:SetText(SETTINGS_DEFAULTS)
    frame.Header.DefaultsButton:SetScript("OnClick", function() confirmDefaults(category, title) end)
    frame:SetScript("OnShow", function() frame:Display(layout:GetInitializers()) end)
    return {category=category, layout=layout, frame=frame}
end

-- The native proxy setter already notifies its own listeners. Cache its new
-- value before dispatch so a linked change (e.g. Next!'s bar) still notifies once.
local function proxy(page, key, kind, name, default, get, set)
    local entry = {category = page.category, get = get, last = get()}
    local function write(value)
        if value == get() then return end
        entry.last = value
        set(value)
        entry.last = get()
    end
    entry.setting = Settings.RegisterProxySetting(page.category, "SKYCOAT_" .. key, kind, name, default, get, write)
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

local function settingValue(key)
    return function() return SkycoatDB[key] end
end

local function checkbox(page, key, label, tip, default, on, off)
    local setting = proxy(page, key, Settings.VarType.Boolean, label, default,
        settingValue(key),
        function(value) A.runOptionCommand(value and on or off) end)
    return page.layout:AddInitializer(Settings.CreateCheckboxInitializer(setting, nil, tip))
end

-- The public canvas has no initializer iterator. Parent and child are
-- always rows in the same private list, including late particle controls.
local function setParent(control, parent, predicate)
    control:SetParentInitializer(parent, predicate)
    control.IsParentInitializerInLayout = function() return true end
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
    wind = "A light breeze from 50% rain or snow intensity. At 80%, wind becomes moderate in snow and strong in rain.",
    sandstorm = "Blowing sand during sandstorms and a faint drift on dry desert ground. The Wind setting is independent.",
    fog = "Slowly drifting mist along unit frames, minimap, action bars, XP bar, chat windows and the quest tracker.",
    storm = "Preview only. The client does not report a separate thunderstorm signal.",
    lightning = "Preview only. Requires Allow lightning flashes on the Skycoat page, normal motion and an effect speed above 0%.",
}

local classControls, lastChild = {}, {}
local hasExtras = false
local function classCheckbox(class)
    local id = class.id
    local setting = proxy(weatherEffects, "class_"..id, Settings.VarType.Boolean, class.label, true,
        function() return A.profileClassEnabled(id) end, function(value) A.setProfileClassEnabled(id, value) end)
    local control = weatherEffects.layout:AddInitializer(Settings.CreateCheckboxInitializer(setting, nil,
        classTips[id] or "Show this effect on frames with a matching weather palette."))
    classControls[id] = control
    return control
end

-- Particle packs can load before or after Settings. Forever appends new
-- controls to its vertical layout. Move only the new child behind its
-- material, leaving the renderer's registration and drawing order alone.
local function addExtraEffect(class)
    local material = class.particle and class.material
    local parent = classControls[material]
    local rows = parent and weatherEffects.layout:GetInitializers()
    if rows then
        local anchor = lastChild[material] or parent
        for i, row in ipairs(rows) do
            if row == anchor then
                local child = classCheckbox(class)
                setParent(child, parent, function()
                    return A.profileClassEnabled(material) and (not class.fragments or SkycoatDB.fractures ~= false)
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
        section(weatherEffects.layout, "Additional effects")
        hasExtras = true
    end
    classCheckbox(class)
end

function A.addProfileClassOption(class)
    if not weatherEffects then return end
    addExtraEffect(class)
    -- Forever builds a snapshot of the layout when the category is displayed.
    if weatherEffects.frame:IsVisible() then
        weatherEffects.frame:RepairDisplay(weatherEffects.layout)
    end
end

local function addWeatherEffects(page)
    local layout = page.layout
    weatherEffects = page
    local classes = {}
    for _, class in ipairs(A.profileClasses) do classes[class.id] = class end
    local function group(title, ids)
        section(layout, title)
        for _, id in ipairs(ids) do classCheckbox(classes[id]) end
    end
    group("Snow", {"snowfall", "snow"})
    group("Frost and icicles", {"ice", "glaze", "icefringe", "icicle"})
    section(layout, "Breaks and fragments")
    local fractures = checkbox(page, "fractures", "Material fractures",
        "Allow snow ledges, ice plates and icicles to break and shed fragments.",
        true, "fractures on", "fractures off")
    for _, id in ipairs({"snowlip", "iceplate"}) do
        setParent(classCheckbox(classes[id]), fractures, settingValue("fractures"))
    end
    group("Rain and meltwater", {"rain", "runoff", "rainfilm", "meltwater"})
    group("Wind, fog and storms", {"wind", "icewind", "fog", "storm", "lightning"})
    group("Sand", {"sandstorm", "sand"})
    for _, class in ipairs(A.profileClasses) do
        if not classControls[class.id] then addExtraEffect(class) end
    end
end

local function addPerformance(page)
    local layout = page.layout
    local examples = {
        material = "snow buildup, ice and wet surfaces",
        gentle = "slow effects such as fog",
        fast = "falling snow, rain and wind",
        flash = "lightning reflections",
    }
    section(layout, "Maximum updates per second")
    for _, cadence in ipairs(A.profileCadences) do
        local id = cadence.id
        local setting = proxy(page, "hz_"..id, Settings.VarType.Number, cadence.label.." (Hz)", cadence.hz,
            function() return A.profileCadenceHz(id) end, function(value) A.setProfileCadenceHz(id, value) end)
        local tip = "Limits updates for %s. Lower values can save CPU time. Simulation and animation speeds stay the same. Default %d Hz."
        layout:AddInitializer(Settings.CreateSliderInitializer(setting, Settings.CreateSliderOptions(1, 60, 1),
            tip:format(examples[id] or cadence.label, cadence.hz)))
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
    if not A.runtime.manual.level then options:Add(0, "None") end
    if A.weatherHasLevel(A.runtime.manual.kind) then
        for level, name in ipairs(A.levelNames) do options:Add(level, name) end
    end
    return options:GetData()
end

local function addPresentations(page)
    local layout = page.layout
    section(layout, "Playback")
    local mode = proxy(page, "mode", Settings.VarType.String, "Mode", "live",
        function() return A.runtime.mode end, function(value)
            A.runOptionCommand(value == "test" and "test dusk rain moderate" or A.modeCommands[value] or value)
        end)
    local modeControl = layout:AddInitializer(Settings.CreateDropdownInitializer(mode, modeOptions,
        "Live uses your current zone, time, and weather. Manual test lets you choose the time and weather."))
    checkbox(page, "seedRandom", "Randomize demo seed",
        "When off, demos use a fixed seed. Use /skycoat seed 1729 to set it. Changing the seed restarts the current demo.",
        false, "seed random", "seed fixed")

    section(layout, "Manual test")
    local function inTest() return A.runtime.mode == "test" end
    local function testDropdown(key, kind, label, tip, options, get, set, enabled)
        -- These session values belong to the running test. Resetting the addon
        -- to defaults returns to Live without starting another test.
        local setting = proxy(page, key, kind, label, nil, get, function(value)
            if inTest() then set(value) end
        end)
        local control = layout:AddInitializer(Settings.CreateDropdownInitializer(setting, options, tip))
        setParent(control, modeControl, enabled or inTest)
        return control
    end
    testDropdown("testTime", Settings.VarType.Number, "Time of day", "Use /skycoat time 06:45 to set an exact time.",
        timeOptions, testTime, function(value) A.runOptionCommand("time " .. timeText(value)) end)
    testDropdown("testWeather", Settings.VarType.String, "Weather", "Changes the weather in the current manual test.",
        weatherOptions, function() return A.runtime.manual.kind end,
        function(value) A.runOptionCommand("weather " .. value) end)
    local level = testDropdown("testLevel", Settings.VarType.Number, "Weather intensity", "Changes the strength of precipitation, wind, fog or a simulated storm.",
        levelOptions, function() return A.runtime.manual.level or 0 end,
        function(value) if A.levelNames[value] then A.runOptionCommand("intensity " .. A.levelNames[value]:lower()) end end,
        function() return inTest() and A.weatherHasLevel(A.runtime.manual.kind) end)
    if level.AddEvaluateStateCVar then level:AddEvaluateStateCVar("SKYCOAT_testWeather") end
end

local function speedSlider(page, key, label, command, maximum, tip)
    local setting = proxy(page, key, Settings.VarType.Number, label, 100,
        settingValue(key), function(value) A.runOptionCommand(command .. " " .. value) end)
    local range = Settings.CreateSliderOptions(0, maximum, 1)
    if range.SetLabelFormatter and MinimalSliderWithSteppersMixin then
        range:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value) return ("%d%%"):format(value) end)
    end
    page.layout:AddInitializer(Settings.CreateSliderInitializer(setting, range, tip))
end

local function addGeneral(page)
    local layout = page.layout
    section(layout, "General")
    checkbox(page, "enabled", "Enable frame weather", "Show weather on the surfaces selected under Frames.",
        true, "on", "off")
    local profile = proxy(page, "effekt", Settings.VarType.Number, "Effect profile", 2,
        settingValue("effekt"), function(value) A.runOptionCommand("effect " .. value) end)
    layout:AddInitializer(Settings.CreateDropdownInitializer(profile, profileOptions, "Choose how much detail appears along the edges and inside frames."))
    checkbox(page, "minimapIcon", "Show minimap button", "Open Skycoat settings from the minimap. Weather on the minimap is controlled under Frames.",
        true, "icon on", "icon off")
    if layout and layout.AddInitializer and CreateSettingsButtonInitializer then
        local label = GetLocale() == "deDE" and "Einrichtung wiederholen" or "Repeat setup"
        local function repeatSetup() A.runOptionCommand("setup") end
        layout:AddInitializer(CreateSettingsButtonInitializer("", label, repeatSetup, nil, true))
    end

    section(layout, "Simulation and motion")
    speedSlider(page, "simulationSpeed", "Simulation speed (%)", "simulation", 200,
        "Controls how fast snow builds up or melts, surfaces get wet and wind builds. Lower values run fewer simulation steps. At 0% deposits hold while particles can move.")
    speedSlider(page, "effectSpeed", "Effect speed (%)", "speed", 300,
        "Controls particles, slides, falling ice and ripples. At 0% motion pauses while deposits can grow or melt.")

    section(layout, "Accessibility")
    checkbox(page, "reduced", "Reduce motion", "Holds weather animations and disables lightning reflections.",
        false, "motion reduced", "motion normal")
    checkbox(page, "blitz", "Allow lightning flashes", "Allow brief reflections during simulated thunderstorms. Requires Lightning under Weather effects and normal motion.",
        false, "lightning on", "lightning off")
end

local function addFrames(page)
    local layout = page.layout
    local listed = {}
    local function frame(key, tip, name)
        listed[key] = true
        local command = "module " .. key
        checkbox(page, key, name or A.moduleNames[key], tip or "Shows weather on this frame.",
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
    frame("next", "Toggles weather on the Next! Target Tracker, Target Picker and objective bar together.", "Next! Tracker & Picker")
    frame("nextbar", "Toggles weather on the Next! objective bar independently.")
    for _, key in ipairs(A.moduleKeys) do
        if not listed[key] then frame(key) end
    end
end

function A.registerOptions()
    if root then return true end
    if not (Settings and Settings.VarType and SettingsListMixin and CreateVerticalLayout
        and Settings.RegisterCanvasLayoutCategory and Settings.RegisterCanvasLayoutSubcategory
        and Settings.RegisterAddOnCategory and Settings.RegisterProxySetting and Settings.CreateControlTextContainer
        and Settings.CreateCheckboxInitializer and Settings.CreateDropdownInitializer
        and Settings.CreateSliderInitializer and Settings.CreateSliderOptions) then return false end

    local page = createPage(nil, "Skycoat")
    addGeneral(page)
    addFrames(createPage(page, "Frames"))
    if A.profileClasses then addWeatherEffects(createPage(page, "Weather effects")) end
    if A.profileCadences then addPerformance(createPage(page, "Performance")) end
    addPresentations(createPage(page, "Demos"))
    Settings.RegisterAddOnCategory(page.category)
    root = page.category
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
