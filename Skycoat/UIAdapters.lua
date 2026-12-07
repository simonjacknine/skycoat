local _, A = ...
local byKey, byAddon, byID = {}, {}, {}
local loadedAddons = {}

local function readable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function addonLoaded(name)
    if loadedAddons[name:lower()] then return true end
    local query = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if not query then return false end
    local ok, loaded = pcall(query, name)
    return ok and readable(loaded) and loaded == true
end

local function notify(provider, key)
    if not provider.active or not A.onUIAdapterChanged then return end
    if key == nil then A.onUIAdapterChanged(provider.keySet)
    elseif provider.keySet[key] then A.onUIAdapterChanged({[key] = true}) end
end

local function activate(provider)
    if provider.active then return end
    provider.active = true
    if provider.subscribe then
        local ok, unsubscribe = pcall(provider.subscribe, function(key)
            if not readable(key) then return end
            if A.measureBenchmarkRoot then A.measureBenchmarkRoot("Adapter layout signal", notify, provider, key)
            else notify(provider, key) end
        end)
        if ok and type(unsubscribe) == "function" then
            if provider.removed then pcall(unsubscribe) else provider.unsubscribe = unsubscribe end
        end
    end
end

function A.uiAddonLoaded(name)
    if not readable(name) or type(name) ~= "string" then return end
    local providers = byAddon[name:lower()]
    if not providers then return end
    loadedAddons[name:lower()] = true
    local keys = {}
    local changed
    for _, provider in ipairs({unpack(providers)}) do
        if not provider.removed and not provider.active then
            activate(provider)
            for key in pairs(provider.keySet) do keys[key] = true end
            changed = true
        end
    end
    if changed then return keys end
end

function A.registerUIAdapter(definition, inspect)
    if type(definition) == "string" then
        definition = {id = definition, keys = A.edgeKeys, inspect = inspect}
    end
    assert(type(definition.id) == "string" and not byID[definition.id], "invalid or duplicate UI adapter ID")
    assert(type(definition.inspect) == "function", "UI adapter needs an inspector")
    local provider = {id = definition.id, inspect = definition.inspect, subscribe = definition.subscribe,
        detect = definition.detect, keySet = {}, addonSet = {}, count = "Inspect UI / " .. definition.id, obstacles = {}}
    for _, key in ipairs(definition.keys) do
        assert(A.moduleSalts[key] and not provider.keySet[key], "invalid or duplicate UI adapter key")
        provider.keySet[key] = true
    end
    for _, name in ipairs(definition.addons or {}) do
        local addon = name:lower()
        provider.addonSet[addon] = provider.addonSet[addon] or name
    end

    byID[provider.id] = provider
    for key in pairs(provider.keySet) do
        local providers = byKey[key] or {}
        providers[#providers + 1] = provider
        byKey[key] = providers
    end
    local active = not definition.addons
    for addon, name in pairs(provider.addonSet) do
        local providers = byAddon[addon] or {}
        providers[#providers + 1] = provider
        byAddon[addon] = providers
        if addonLoaded(name) then active = true end
    end
    if active then activate(provider) end
    notify(provider)
end

local function remove(index, key, provider)
    local providers = index[key]
    for i, candidate in ipairs(providers) do
        if candidate == provider then table.remove(providers, i); break end
    end
    if #providers == 0 then index[key] = nil end
end

function A.unregisterUIAdapter(id)
    local provider = byID[id]
    if not provider then return end
    local wasActive = provider.active
    provider.active, provider.removed = false, true
    byID[id] = nil
    for key in pairs(provider.keySet) do remove(byKey, key, provider) end
    for addon in pairs(provider.addonSet) do remove(byAddon, addon, provider) end
    if provider.unsubscribe then pcall(provider.unsubscribe) end
    if wasActive and A.onUIAdapterChanged then A.onUIAdapterChanged(provider.keySet) end
end

function A.seedAdapterBenchmarkCounters(count)
    for _, provider in pairs(byID) do count(provider.count, 0) end
end

local function append(obstacles, frame)
    if readable(frame) and (type(frame) == "table" or type(frame) == "userdata") then
        obstacles[#obstacles + 1] = frame
    end
end

local function inspect(provider, key)
    if A.countBenchmark then A.countBenchmark(provider.count) end
    local geometry, claimed, occupied, attachments = provider.inspect(key)
    local obstacles = {}
    append(obstacles, occupied)
    if readable(attachments) and type(attachments) == "table" then
        for _, frame in ipairs(attachments) do append(obstacles, frame) end
    end
    if not (readable(geometry) and readable(claimed))
        or geometry and (type(geometry) ~= "table" or not readable(geometry.anchor) or not readable(geometry.owner)) then
        for _, frame in ipairs(provider.obstacles[key] or {}) do append(obstacles, frame) end
        return nil, true, obstacles, false
    end
    if geometry then
        append(obstacles, geometry.anchor)
        if geometry.owner ~= geometry.anchor then append(obstacles, geometry.owner) end
        local extra = geometry.obstacles
        if readable(extra) and type(extra) == "table" then
            for _, frame in ipairs(extra) do append(obstacles, frame) end
        end
        -- Keep the adapter's source description independent of the resolved layout.
        local description = {}
        for field, value in pairs(geometry) do description[field] = value end
        description.provider = provider.id
        return description, true, obstacles
    end
    return nil, claimed, obstacles
end

local function inspectKey(key)
    local providers = byKey[key]
    if not providers then return end
    local entry
    for _, provider in ipairs(providers) do
        -- Older clients and the standalone preview have no add-on query API.
        if not provider.active and provider.detect and not (C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded) then
            local ok, detected = pcall(provider.detect)
            if ok and readable(detected) and detected then activate(provider) end
        end
        if provider.active then
            local ok, geometry, claimed, obstacles, cache = pcall(inspect, provider, key)
            if not ok then obstacles = provider.obstacles[key]
            elseif cache ~= false then provider.obstacles[key] = obstacles end
            if not ok or claimed then
                if not entry then
                    entry = {obstacles = {}, provider = provider.id, geometry = ok and geometry or nil}
                else
                    -- More than one provider claims the same logical target.
                    entry.provider, entry.geometry = nil, nil
                end
                for _, frame in ipairs(obstacles or {}) do append(entry.obstacles, frame) end
            end
        end
    end
    return entry
end

-- Inspect disabled targets as well, since their controls can still obstruct neighbors.
function A.inspectUI(keys, snapshot)
    snapshot = snapshot or {}
    for _, key in ipairs(A.edgeKeys) do
        if not keys or keys[key] then snapshot[key] = inspectKey(key) end
    end
    return snapshot
end

function A.uiAdapterKeys()
    local keys = {}
    for key, providers in pairs(byKey) do
        for _, provider in ipairs(providers) do
            if provider.active then keys[key] = true; break end
        end
    end
    return keys
end

function A.uiAdapterActionKeys(keys)
    for _, key in ipairs(A.edgeKeys) do
        if A.actionBarNames[key] then keys[#keys + 1] = key end
    end
    return keys
end

-- The anchor must be an identified piece of this UI's decoration. Distances
-- are in the anchor's own units and follow it at any effective UI scale.
function A.uiOuterEdge(owner, anchor, shape, minHeight)
    if not (A.edgeVisible(owner) and A.edgeVisible(anchor)) then return end
    local w, h = anchor:GetSize()
    if not (A.finite(w) and A.finite(h) and w >= 12 and h >= (minHeight or 12)) then return end
    local g = {owner = owner, anchor = anchor, uiShape = shape, segments = {}, blocks = {}}
    local x, y = w / 2, h / 2
    if shape == "round" then
        if math.abs(w - h) > 1 then return end
        local radius = math.min(x, y)
        for _, arc in ipairs({{14,75,"top"}, {105,161,"top"}, {201,256,"bottom"}, {280,343,"bottom"}}) do
            g.segments[#g.segments + 1] = {
                cx = 0, cy = 0, r = radius, a = math.rad(arc[1]), b = math.rad(arc[2]), face = arc[3],
            }
        end
        g.innerRadius = radius - 1
    elseif shape == "rect" then
        local trim = math.min(4, x / 3, y / 3)
        g.rim = {left = -x, right = x, bottom = -y, top = y}
        g.segments = {
            {x1=-x+trim, y1=y, x2=x-trim, y2=y, nx=0, ny=1, face="top"},
            {x1=-x+trim, y1=-y, x2=x-trim, y2=-y, nx=0, ny=-1, face="bottom"},
            {x1=-x, y1=-y+trim, x2=-x, y2=y-trim, nx=-1, ny=0, face="side"},
            {x1=x, y1=-y+trim, x2=x, y2=y-trim, nx=1, ny=0, face="side"},
        }
        g.blocks[1] = {left=-x+1, right=x-1, bottom=-y+1, top=y-1}
    else
        return
    end
    return g
end
