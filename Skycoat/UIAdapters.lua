local _, A = ...
local byKey, byAddon, byID = {}, {}, {}
local loadedAddons = {}
local singleKeys = {}
for _, key in ipairs(A.edgeKeys) do singleKeys[key] = {[key] = true} end

local readable = A.readableProfileValue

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
    elseif provider.keySet[key] then A.onUIAdapterChanged(singleKeys[key]) end
end

local function activate(provider)
    if provider.active or provider.removed then return end
    provider.active = true
    if provider.subscribe then
        local ok, unsubscribe = pcall(provider.subscribe, provider.signal)
        if ok and type(unsubscribe) == "function" then
            if provider.removed then pcall(unsubscribe) else provider.unsubscribe = unsubscribe end
        end
    end
end

function A.uiAddonLoaded(name)
    if not readable(name) or type(name) ~= "string" then return end
    local addon = name:lower()
    local providers = byAddon[addon]
    if not providers or loadedAddons[addon] then return end
    loadedAddons[addon] = true
    local keys = providers.loadKeys
    local changed
    for i = 1, #providers do
        local provider = providers[i]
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
        detect = definition.detect, keySet = {}, addonSet = {}}
    if provider.subscribe then
        provider.signal = function(key)
            if not readable(key) then return end
            if A.measureBenchmarkRoot then A.measureBenchmarkRoot("Adapter layout signal", notify, provider, key)
            else notify(provider, key) end
        end
    end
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
        local providers = byAddon[addon] or {loadKeys = {}}
        providers[#providers + 1] = provider
        byAddon[addon] = providers
        if addonLoaded(name) then active = true end
    end
    if active then activate(provider) else provider.nextLoadCheck=GetTime()+30 end
    notify(provider)
end

local function remove(index, key, provider)
    -- Subscribers/inspectors may unregister synchronously. Leave a traversal's
    -- existing array intact and publish the remaining members to later calls.
    local providers = index[key]
    local remaining = {loadKeys = providers.loadKeys}
    for _, candidate in ipairs(providers) do
        if candidate ~= provider then remaining[#remaining + 1] = candidate end
    end
    index[key] = #remaining > 0 and remaining or nil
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

-- A legacy provider without a prepared binding may own this key. Calling
-- its inspector here could scan minimap controls or compute old contours.
function A.hasUnmappedWeatherAdapter(key, knownOwners)
    local providers = byKey[key]
    if providers then
        for _, provider in ipairs(providers) do
            if provider.active and not (knownOwners and knownOwners[provider.id]) then return true end
        end
    end
    return false
end

function A.uiAdapterKeys(keys)
    if keys then for key in pairs(keys) do keys[key] = nil end else keys = {} end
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

-- The standalone historical renderer can request this registry when it loads
-- this chunk. The packaged addon only uses the ownership and signal APIs above.
return byKey, byID, addonLoaded, activate
