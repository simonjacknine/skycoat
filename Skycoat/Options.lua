local _, A = ...

A.effectProfileNames = {"Gering", "Balanced", "Immersiv"}
A.modeNames = {
    live = "Live", demo = "Präsentation", lang = "Lange Wetterstudie", loop = "GIF-Loop",
    schmelze = "Schnee → Sonne", kanten = "Kantenwetter", schmiede = "Schmiedeprobe",
    klimawechsel = "Dschungel und Wüste", sandsturm = "Sandsturm in Tanaris",
    material = "Materialspuren", test = "Einzeltest",
}

local root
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

local function checkbox(category, db, key, label, tip, default, on, off)
    local setting = proxy(category, key, Settings.VarType.Boolean, label, default,
        function() return db[key] end,
        function(value) A.runOptionCommand(value and on or off) end)
    return Settings.CreateCheckbox(category, setting, tip)
end

local function profileOptions()
    local options = Settings.CreateControlTextContainer()
    local tips = {"Einzelne Tropfen, flache Pfützen und dünne Ablagerungen.",
        "Mäßige Pfützen und Ablagerungen. Dies ist die Voreinstellung.",
        "Mehr Tropfen, größere Pfützen, dickere Schneeschichten und höhere Sandwehen."}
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
    for _, entry in ipairs({{390, "Morgen"}, {780, "Tag"}, {1170, "Dämmerung"}, {1380, "Nacht"}}) do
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
        options:Add(0, "Entfällt")
    end
    return options:GetData()
end

local function addPresentations(category, db)
    local mode = proxy(category, "mode", Settings.VarType.String, "Betriebsart", "live",
        function() return A.runtime.mode end, function(value)
            A.runOptionCommand(value == "test" and "test daemmerung regen mittel" or value)
        end)
    local modeControl = Settings.CreateDropdown(category, mode, modeOptions,
        "Live verwendet die aktuelle Spielerzone, Uhrzeit und Wetterlage. Im Einzeltest wählst du Zeit und Wetter selbst.")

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
    testDropdown("testTime", Settings.VarType.Number, "Tageszeit", "Eine genaue Uhrzeit kannst du mit /skycoat zeit 06:45 setzen.",
        timeOptions, testTime, function(value) A.runOptionCommand("zeit " .. timeText(value)) end)
    testDropdown("testWeather", Settings.VarType.String, "Wetter", "Wechselt das Wetter im laufenden Einzeltest.",
        weatherOptions, function() return A.runtime.manual.kind end,
        function(value) A.runOptionCommand("wetter " .. A.weatherNames[value]:lower()) end)
    testDropdown("testLevel", Settings.VarType.Number, "Wetterstärke", "Bestimmt, wie schnell sich Material im Einzeltest ansammelt.",
        levelOptions, function() return A.runtime.manual.level or 0 end,
        function(value) if A.levelNames[value] then A.runOptionCommand("staerke " .. A.levelNames[value]:lower()) end end)
    checkbox(category, db, "seedRandom", "Zufall bei jedem Demostart",
        "Ausgeschaltet verwendet jede Vorführung denselben Startwert. Mit /skycoat seed 1729 setzt du einen festen Wert. Ein Wechsel startet die laufende Vorführung neu.",
        false, "seed zufall", "seed fest")
end

function A.registerOptions(db)
    if root then return true end
    if not (Settings and Settings.VarType and Settings.RegisterVerticalLayoutCategory
        and Settings.RegisterVerticalLayoutSubcategory and Settings.RegisterAddOnCategory and Settings.RegisterProxySetting
        and Settings.CreateCheckbox and Settings.CreateDropdown and Settings.CreateControlTextContainer) then return false end

    local category = Settings.RegisterVerticalLayoutCategory("Skycoat")
    local surfaces = Settings.RegisterVerticalLayoutSubcategory(category, "Rahmen")
    local demos = Settings.RegisterVerticalLayoutSubcategory(category, "Vorführungen")
    checkbox(category, db, "enabled", "Rahmenwetter aktivieren", "Zeigt Licht und Wetter auf den ausgewählten Rahmen.",
        true, "an", "aus")
    local profile = proxy(category, "effekt", Settings.VarType.Number, "Effektstärke", 2,
        function() return db.effekt end, function(value) A.runOptionCommand("effekt " .. value) end)
    Settings.CreateDropdown(category, profile, profileOptions, "Bestimmt, wie deutlich Licht, Tropfen und Ablagerungen auf den Rahmen erscheinen.")
    checkbox(category, db, "reduced", "Weniger Bewegung", "Beruhigt Tropfen, Flocken und Dampf und unterdrückt Blitzreflexe.",
        false, "bewegung weniger", "bewegung normal")
    checkbox(category, db, "blitz", "Lokaler Blitzreflex", "Erlaubt bei Gewitter einen kurzen Lichtreflex auf dem Rahmen.",
        false, "blitz an", "blitz aus")
    checkbox(category, db, "wischen", "Ablagerungen wegwischen", "Streiche mit dem freien Mauszeiger über Schnee, Sand oder Wasser.",
        false, "wischen an", "wischen aus")
    checkbox(category, db, "minimapIcon", "Minimap-Symbol anzeigen", "Öffnet diese Einstellungen über ein Symbol an der Minimap.",
        true, "symbol an", "symbol aus")

    for _, key in ipairs(A.moduleKeys) do
        local name, tip = A.moduleNames[key], "Zeigt Wetter an diesem Rahmen."
        if key == "next" then
            name, tip = "Next! Questfenster", "Schaltet das Wetter für Questfenster und Zielleiste von Next! gemeinsam um."
        elseif key == "nextbar" then
            tip = "Schaltet das Wetter an der Zielleiste von Next! einzeln um."
        end
        local command = "modul " .. key
        checkbox(surfaces, db, key, name, tip, true, command .. " an", command .. " aus")
    end
    addPresentations(demos, db)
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
