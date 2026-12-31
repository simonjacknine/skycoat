local addon, A = ...

A.iconTexture = "Interface\\AddOns\\" .. addon .. "\\Media\\Skycoat.tga"
A.effectProfileNames = A.effectProfiles

local root, weatherEffects, generalPage, framesPage, demosPage
local entries = {}
local pendingRanges = {}

local function useStepper()
    return A.gamepadInterface() ~= false
end

function A.demoSlidersVisible()
    return demosPage and demosPage.frame:IsVisible() and useStepper()
end

local function confirmDefaults(category, title)
    if InCombatLockdown() or not StaticPopupDialogs or not StaticPopup_Show then return end
    local dialog = "SKYCOAT_RESTORE_PAGE_DEFAULTS"
    if not StaticPopupDialogs[dialog] then
        StaticPopupDialogs[dialog] = {
            text = "Restore the Skycoat defaults for %s?", button1 = SETTINGS_DEFAULTS, button2 = CANCEL,
            timeout = 0, whileDead = true, hideOnEscape = true,
            OnAccept = function(_, selected)
                if InCombatLockdown() then return end
                if selected == framesPage.category then
                    A.resetSurfaceEffects()
                    A.resetSurfaceProfiles()
                end
                for _, entry in ipairs(entries) do
                    if entry.category == selected and entry.hasDefault then entry.setting:SetValueToDefault() end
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
    frame.Header.Title:SetText(parent and title or "|T" .. A.iconTexture .. ":24:24|t " .. title)
    frame.Header.DefaultsButton.Text:SetText(SETTINGS_DEFAULTS)
    frame.Header.DefaultsButton:SetScript("OnClick", function() confirmDefaults(category, title) end)
    local page = {category=category, layout=layout, frame=frame}
    frame:SetScript("OnShow", function()
        if page.prepare then page.prepare() end
        frame:Display(layout:GetInitializers())
        if page.prepare then A.refreshOptions() end
    end)
    return page
end

-- Cache the new value before dispatch so the proxy notifies its listeners once.
local function proxy(page, key, kind, name, default, get, set)
    local entry = {category = page.category, hasDefault = default ~= nil, get = get, last = get()}
    local function write(value)
        if value == get() then return end
        entry.last = value
        set(value)
        entry.last = get()
    end
    entry.setting = Settings.RegisterProxySetting(page.category, "SKYCOAT_" .. key, kind, name, default, get, write)
    entries[#entries + 1] = entry
    return entry.setting, entry
end

function A.refreshOptions()
    for _, entry in ipairs(entries) do
        local value = entry.get()
        local notify = entry.last ~= value
        -- One control serves several frames. Refresh the inheritance option
        -- when its source changes, even if the preset number stays the same.
        if entry.inherit then
            local label = entry.inherit()
            notify = notify or label ~= entry.lastLabel
            entry.lastLabel = label
        elseif entry.extraLabel then
            local label = value == 0 and entry.extraLabel() or nil
            if label ~= entry.lastLabel then
                if not label or not entry.lastLabel then
                    -- The old slider cannot accept a value outside its range.
                    -- Rebind the row after the callback, before the next draw.
                    if A.demoSlidersVisible() then
                        pendingRanges[entry.setting] = true
                        A.requestInputOptionsRefresh()
                    end
                    notify = false
                else
                    notify = true -- another exact time at the same slider position
                end
                entry.lastLabel = label
            end
        end
        entry.last = value
        if notify then entry.setting:NotifyUpdate() end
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
        return layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(title))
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

local classControls, classForRow, lastChild = {}, {}, {}
local hasExtras = false
local function classCheckbox(class)
    local id = class.id
    local setting = proxy(weatherEffects, "class_"..id, Settings.VarType.Boolean, class.label, true,
        function() return A.profileClassEnabled(id) end, function(value) A.setProfileClassEnabled(id, value) end)
    local control = weatherEffects.layout:AddInitializer(Settings.CreateCheckboxInitializer(setting, nil,
        classTips[id] or "Show this effect on frames with a matching weather palette."))
    classControls[id], classForRow[control] = control, class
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
    A.refreshSurfaceOptions()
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

local function profileOptions(inherit)
    local options = Settings.CreateControlTextContainer()
    if inherit then options:Add(0, inherit()) end
    local tips = {"Show the base layers of the registered palette.",
        "Full weather along frames and exposed edges.",
        "Adds snow, frost and runoff over buttons, portraits and other HUD surfaces."}
    for level, name in ipairs(A.effectProfileNames) do options:Add(level, name, tips[level]) end
    return options:GetData()
end

-- Closing a menu in Forever restores controller focus and updates the
-- protected interact target. Use an inline stepper on the private canvas
-- instead. Only one initializer for a setting is ever displayed.
local function showMenu()
    return not useStepper()
end

local function sliderRow(page, setting, tip, low, high, label, shown)
    local range = Settings.CreateSliderOptions(low, high, 1)
    range:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, label)
    local slider = page.layout:AddInitializer(Settings.CreateSliderInitializer(setting, range, tip))
    slider:AddShownPredicate(shown)
    return slider
end

-- Desktop and gamepad share one numeric setting. Zero means that this
-- control inherits the preset named by its first option.
local function addProfileChoice(page, setting, tip, inherit, available)
    local function options() return profileOptions(inherit) end
    local function label(value)
        if value == 0 and inherit then return inherit() end
        return A.effectProfileNames[value]
    end
    local dropdown = page.layout:AddInitializer(Settings.CreateDropdownInitializer(setting, options, tip))
    dropdown:AddShownPredicate(function() return showMenu() and (not available or available()) end)
    local slider = sliderRow(page, setting, tip, inherit and 0 or 1, #A.effectProfileNames, label,
        function() return useStepper() and (not available or available()) end)
    if inherit then slider.reinitializeOnValueChanged = true end
end

local function followGlobal() return "Follow global preset" end

function A.refreshSurfaceOptions()
    if framesPage and framesPage.frame:IsVisible() then
        framesPage.dirty = true
        A.requestInputOptionsRefresh()
    end
end

function A.refreshInputOptions()
    if framesPage and framesPage.frame:IsVisible() then
        -- A changed selector needs fresh dropdown entries and slider bounds.
        -- For a simple selection, keep the current scroll position and focus.
        local dirty = framesPage.dirty
        if dirty and framesPage.prepare() then
            framesPage.frame:Display(framesPage.layout:GetInitializers())
        else
            framesPage.frame:RepairDisplay(framesPage.layout)
        end
        if dirty then A.refreshOptions() end
    end
    if generalPage and generalPage.frame:IsVisible() then
        generalPage.frame:RepairDisplay(generalPage.layout)
    end
    if demosPage and demosPage.frame:IsVisible() then
        demosPage.frame:RepairDisplay(demosPage.layout)
    end
    for setting in pairs(pendingRanges) do
        pendingRanges[setting] = nil
        if A.demoSlidersVisible() then setting:NotifyUpdate() end
    end
end

local modes = {"live", "test", "demo", "lang", "loop", "kanten", "material",
    "schmelze", "schmiede", "klimawechsel", "sandsturm"}
local weather = {"clear", "snow", "frost", "rain", "fog", "wind", "storm", "sand", "misc", "unknown"}
local times = {390, 780, 1170, 1380}
local timeNames = {"Morning", "Day", "Dusk", "Night"}

local function timeText(minute)
    return ("%02d:%02d"):format(math.floor(minute / 60) % 24, math.floor(minute) % 60)
end

local function testTime() return math.floor(A.runtime.manual.minute) % 1440 end

-- Dropdowns keep their existing values. A slider needs numeric positions,
-- so both controls translate through the same ordered list and command.
local function demoChoice(page, key, title, tip, choice)
    local values, get, parent = choice.values, choice.get, choice.parent
    local function index()
        local current = get()
        for i, value in ipairs(values) do
            if value == current then return i end
        end
        return 0
    end
    local function label(i)
        if i == 0 and choice.extra then return choice.extra() end
        return choice.names[values[i]]
    end
    local function options()
        local list = Settings.CreateControlTextContainer()
        local extra = choice.extra and index() == 0
        if extra and choice.hasLevels then list:Add(get(), choice.extra()) end
        if not choice.hasLevels or choice.hasLevels() then
            for i, value in ipairs(values) do list:Add(value, label(i)) end
        end
        if extra and not choice.hasLevels then list:Add(get(), choice.extra()) end
        return list:GetData()
    end
    local function apply(value)
        if not choice.enabled or choice.enabled() then choice.set(value) end
    end
    local function depend(control, owner, weatherKey)
        if owner then setParent(control, owner, choice.enabled) end
        if choice.hasLevels and control.AddEvaluateStateCVar then
            control:AddEvaluateStateCVar(weatherKey)
        end
    end
    local kind = type(values[1]) == "number" and Settings.VarType.Number or Settings.VarType.String
    local menuSetting = proxy(page, key, kind, title, choice.default, get, apply)
    local menu = page.layout:AddInitializer(Settings.CreateDropdownInitializer(menuSetting, options, tip))
    menu:AddShownPredicate(showMenu)
    depend(menu, parent and parent.menu, "SKYCOAT_testWeather")

    local padSetting, entry = proxy(page, key.."Pad", Settings.VarType.Number, title, nil, index,
        function(i) if values[i] then apply(values[i]) end end)
    local function normal() return useStepper() and (not choice.extra or index() ~= 0) end
    local pad = sliderRow(page, padSetting, tip, 1, #values, label, normal)
    depend(pad, parent and parent.pad, "SKYCOAT_testWeatherPad")
    if choice.extra then
        -- Exact times, indoor scenes and absent intensities have no preset.
        -- Position zero exists only while displaying such a value.
        entry.extraLabel = choice.extra
        entry.lastLabel = index() == 0 and choice.extra() or nil
        local extra = sliderRow(page, padSetting, tip, 0, #values, label,
            function() return useStepper() and index() == 0 end)
        extra.reinitializeOnValueChanged = true
        depend(extra, parent.pad, "SKYCOAT_testWeatherPad")
    end
    return {menu=menu, pad=pad}
end

local function addPresentations(page)
    demosPage = page
    local layout = page.layout
    section(layout, "Playback")
    local mode = demoChoice(page, "mode", "Mode",
        "Live uses your current zone, time, and weather. Manual test lets you choose the time and weather.",
        {
            values=modes, names=A.modeNames, default="live",
            get=function() return A.runtime.mode end,
            set=function(value)
                A.runOptionCommand(value == "test" and "test dusk rain moderate" or A.modeCommands[value] or value)
            end,
        })
    checkbox(page, "seedRandom", "Randomize demo seed",
        "When off, demos use a fixed seed. Use /skycoat seed 1729 to set it. Changing the seed restarts the current demo.",
        false, "seed random", "seed fixed")

    section(layout, "Manual test")
    local function inTest() return A.runtime.mode == "test" end
    local function hasLevels() return A.weatherHasLevel(A.runtime.manual.kind) end
    local labels = {}
    for i, minute in ipairs(times) do labels[minute] = timeNames[i] .. " · " .. timeText(minute) end
    demoChoice(page, "testTime", "Time of day", "Use /skycoat time 06:45 to set an exact time.", {
        values=times, names=labels, parent=mode, enabled=inTest,
        get=testTime, extra=function() return timeText(testTime()) end,
        set=function(value) A.runOptionCommand("time " .. timeText(value)) end,
    })
    demoChoice(page, "testWeather", "Weather", "Changes the weather in the current manual test.", {
        values=weather, names=A.weatherNames, parent=mode, enabled=inTest,
        get=function() return A.runtime.manual.kind end,
        extra=function() return A.weatherNames[A.runtime.manual.kind] end,
        set=function(value) A.runOptionCommand("weather " .. value) end,
    })
    demoChoice(page, "testLevel", "Weather intensity", "Changes the strength of precipitation, wind, fog or a simulated storm.", {
        values={1,2,3}, names=A.levelNames, parent=mode, hasLevels=hasLevels,
        enabled=function() return inTest() and hasLevels() end,
        get=function() return A.runtime.manual.level or 0 end,
        extra=function() return "None" end,
        set=function(value)
            if A.levelNames[value] then A.runOptionCommand("intensity " .. A.levelNames[value]:lower()) end
        end,
    })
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
    generalPage = page
    local profile = proxy(page, "effekt", Settings.VarType.Number, "Effect profile", 2,
        settingValue("effekt"), function(value) A.runOptionCommand("effect " .. value) end)
    addProfileChoice(page, profile, "Choose how much detail appears along the edges and inside frames.")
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

-- Only the selector grows with the number of frames. A checkbox always
-- edits the selected surface, never the previously displayed one.
local function addSurfaceEditor(page)
    local layout = page.layout
    local items, controls = {}, {}
    local index, menu, pad, padRow, firstClassRow = 1
    local pendingKey
    local tip = "Choose a frame to customize. Frame selection updates after combat. Effects disabled under Weather effects stay off everywhere."
    local function populated() return #items > 0 end
    local function key() return items[index] and items[index].key or "" end
    local function inheritedProfile()
        if A.moduleSettingKey(key()) == "actionbar" then return "Follow Action Bars" end
        return followGlobal()
    end
    local function choose(i)
        if not items[i] then return end
        -- Keep the previous key while its checkboxes are still on screen.
        if InCombatLockdown() then
            pendingKey = items[i].key
            A.refreshSurfaceOptions()
            A.refreshOptions()
            return
        end
        pendingKey = nil
        index = i
        A.refreshOptions()
        A.requestInputOptionsRefresh()
    end
    local function choices()
        local options = Settings.CreateControlTextContainer()
        for _, item in ipairs(items) do options:Add(item.key, item.label) end
        return options:GetData()
    end
    local function find(value)
        for i, item in ipairs(items) do
            if item.key == value then return i end
        end
    end
    local function stepper()
        local range = Settings.CreateSliderOptions(1, math.max(2, #items), 1)
        range:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right,
            function(i) return items[i] and items[i].label or "" end)
        local slider = Settings.CreateSliderInitializer(pad, range, tip)
        slider:AddShownPredicate(function() return #items > 0 and useStepper() end)
        setParent(slider, menu, function() return #items > 1 end)
        layout:GetInitializers()[padRow] = slider
    end
    local function selector()
        local header = section(layout, "Effects by frame")
        if header and header.AddShownPredicate then header:AddShownPredicate(populated) end
        local setting = proxy(page, "surface", Settings.VarType.String, "Frame", nil, key,
            function(value) choose(find(value)) end)
        menu = layout:AddInitializer(Settings.CreateDropdownInitializer(setting, choices, tip))
        menu:AddShownPredicate(function() return #items > 0 and showMenu() end)
        pad = proxy(page, "surfacePad", Settings.VarType.Number, "Frame", nil,
            function() return index end, choose)
        padRow = #layout:GetInitializers() + 1
        stepper()
        local profile, entry = proxy(page, "surfaceProfile", Settings.VarType.Number, "Frame profile", nil,
            function() return populated() and A.surfaceProfile(key()) or 0 end,
            function(value) if populated() then A.setSurfaceProfile(key(), value) end end)
        entry.inherit, entry.lastLabel = inheritedProfile, inheritedProfile()
        addProfileChoice(page, profile,
            "Set this frame's detail level. Some frames use the same artwork for Balanced and Immersive. " ..
            "Layout changes wait until combat ends.", inheritedProfile, populated)
        if CreateSettingsButtonInitializer then
            local function reset()
                if not populated() then return end
                local id = key()
                A.resetSurfaceEffects(id)
                A.setSurfaceProfile(id, 0)
            end
            local button = layout:AddInitializer(CreateSettingsButtonInitializer("", "Reset this frame", reset,
                "Restore this frame's inherited profile and effect choices. Its master switch stays unchanged.", true))
            if button.AddShownPredicate then button:AddShownPredicate(populated) end
        end
        firstClassRow = #layout:GetInitializers() + 1
    end
    local function checkboxFor(class)
        local id = class.id
        local function supported() return items[index] and items[index].classes[id] == true end
        local function editable() return supported() and A.surfaceEffectAvailable(key(), id) end
        local setting = proxy(page, "surface_"..id, Settings.VarType.Boolean, class.label, nil,
            function() return supported() and A.surfaceEffectEnabled(key(), id) or false end,
            function(value) if editable() then A.setSurfaceEffectEnabled(key(), id, value) end end)
        local control = Settings.CreateCheckboxInitializer(setting, nil,
            classTips[id] or "Show this effect on the selected frame when enabled under Weather effects.")
        control:AddShownPredicate(supported)
        setParent(control, menu, editable)
        if control.AddEvaluateStateCVar then
            control:AddEvaluateStateCVar("SKYCOAT_class_"..id)
            if class.fragments or id == "snowlip" or id == "iceplate" then
                control:AddEvaluateStateCVar("SKYCOAT_fractures")
            end
            if class.particle and controls[class.material] then
                control:AddEvaluateStateCVar("SKYCOAT_class_"..class.material)
                control:AddEvaluateStateCVar("SKYCOAT_surface_"..class.material)
            end
        end
        return control
    end
    function page.prepare()
        page.dirty = nil
        local keyBefore, previous = key(), items
        if pendingKey and not InCombatLockdown() then
            keyBefore, pendingKey = pendingKey, nil
        end
        items = A.surfaceEffectOptions()
        index = find(keyBefore) or 1
        if not menu and #items == 0 then return false end
        if not menu then selector()
        elseif #previous ~= #items then stepper() end
        -- Mirror Weather effects order, including late particle packs.
        local at = firstClassRow
        for _, row in ipairs(weatherEffects.layout:GetInitializers()) do
            local class = classForRow[row]
            if class then
                if not controls[class.id] then
                    controls[class.id] = checkboxFor(class)
                    table.insert(layout:GetInitializers(), at, controls[class.id])
                end
                at = at + 1
            end
        end
        if #previous ~= #items then return true end
        for i, item in ipairs(items) do
            if item.key ~= previous[i].key or item.label ~= previous[i].label then return true end
        end
        return false
    end
end

local function addFrames(page)
    local layout = page.layout
    local listed = {}
    local function frame(key, tip)
        listed[key] = true
        local command = "module " .. key
        checkbox(page, key, A.moduleNames[key], tip or "Shows weather on this frame.",
            true, command .. " on", command .. " off")
    end
    section(layout, "Unit frames")
    frame("player")
    frame("target")
    section(layout, "Action and experience bars")
    frame("actionbar", "Shows weather along each visible action bar and its end caps. Vertical bars have a top and two side edges.")
    local profile = proxy(page, "actionBarProfile", Settings.VarType.Number, "Action bar profile", nil,
        A.actionBarProfile, A.setActionBarProfile)
    addProfileChoice(page, profile,
        "Set the default for Action Bars. Individual frame profiles take precedence. " ..
        "The Micro Menu, Bag Bar and main bar beneath the XP bar show weather only in Immersive. " ..
        "Layout changes wait until combat ends.", followGlobal)
    frame("xp", "Shows weather on exposed sections of the experience bar, including gaps between visible buttons on Action Bars 2 and 3.")
    section(layout, "Map, quests and chat")
    frame("minimap", "Shows weather on the minimap. The minimap button has its own switch on the Skycoat page.")
    frame("tracker")
    frame("chat", "Shows weather on the outer edge of the selected chat window and visible undocked windows.")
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
    framesPage = createPage(page, "Frames")
    addFrames(framesPage)
    addSurfaceEditor(framesPage)
    if A.profileClasses then addWeatherEffects(createPage(page, "Weather effects")) end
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
