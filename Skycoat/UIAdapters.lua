local _, A = ...
local byKey, byID = {}, {}
local singleKeys = {}
for _, key in ipairs(A.edgeKeys) do singleKeys[key] = {[key] = true} end

local readable = A.readableProfileValue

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

function A.registerUIAdapter(definition, inspect)
    if type(definition) == "string" then
        definition = {id = definition, keys = A.edgeKeys, inspect = inspect}
    end
    assert(type(definition.id) == "string" and not byID[definition.id], "invalid or duplicate UI adapter ID")
    assert(type(definition.inspect) == "function", "UI adapter needs an inspector")
    local provider = {id = definition.id, subscribe = definition.subscribe,
        keySet = {}, addonSet = {}}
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
    local function onLoad()
        if provider.removed or provider.active then return end
        activate(provider)
        notify(provider)
    end
    if not definition.addons then onLoad(); return end
    for addon, name in pairs(provider.addonSet) do
        provider.addonSet[addon] = A.whenAddonLoaded(name, onLoad) or false
        if provider.active or provider.removed then break end
    end
end

local function remove(index, key, provider)
    -- Subscribers may unregister synchronously. Leave a traversal's
    -- existing array intact and publish the remaining members to later calls.
    local providers = index[key]
    local remaining = {}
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
    for _, cancel in pairs(provider.addonSet) do
        if type(cancel) == "function" then cancel() end
    end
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
