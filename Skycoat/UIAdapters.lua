local _, A = ...
local byKey, byAddon, byID = {}, {}, {}
local loadedAddons = {}
local singleKeys = {}
for _, key in ipairs(A.edgeKeys) do singleKeys[key] = {[key] = true} end

local function readable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function readableTable(value)
    return readable(value) and type(value) == "table" and not (issecrettable and issecrettable(value))
        and (not canaccesstable or canaccesstable(value))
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
        detect = definition.detect, keySet = {}, addonSet = {}, count = "Inspect UI / " .. definition.id,
        obstacles = {}, descriptions = {}}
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
        provider.obstacles[key] = {}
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

function A.seedAdapterBenchmarkCounters(count)
    for _, provider in pairs(byID) do count(provider.count, 0) end
end

local function append(obstacles, frame)
    if readable(frame) and (type(frame) == "table" or type(frame) == "userdata") then
        obstacles[#obstacles + 1] = frame
    end
end

local function truncate(list, length)
    for i = #list, length + 1, -1 do list[i] = nil end
end

local function appendAll(to, from)
    for i = 1, #from do append(to, from[i]) end
end

local function sameList(a, b)
    if #a ~= #b then return false end
    for i = 1, #a do if not readable(a[i]) or not readable(b[i]) or a[i] ~= b[i] then return false end end
    return true
end

local function copyFields(previous)
    local result = {}
    if previous then for field,value in pairs(previous) do result[field] = value end end
    return result
end

-- These containers belong to the provider. A previous snapshot can still be
-- used for clipping after the provider edits its own tables in place.
local geometryDepth = {segments=2, blocks=2, disks=2, mapLips=2, rim=1, capsule=1, obstacles=1}
local fieldCounts = setmetatable({}, {__mode="k"})
local function snapshotFields(source, previous, depth)
    assert(readableTable(source))
    local result, count = previous, 0
    local childDepth = depth and depth - 1
    if previous and depth == 1 then
        local same = true
        for field,value in next,source do
            if issecretvalue and (issecretvalue(field) or issecretvalue(value) or issecretvalue(previous[field]))
                or previous[field] ~= value then
                same = false
                break
            end
            count = count + 1
        end
        if same and count == fieldCounts[previous] then return previous end
        count = 0
    end
    for field,value in next,source do
        if issecretvalue then assert(not issecretvalue(field)) end
        if depth or field ~= "provider" then
            count = count + 1
            local old = previous and previous[field]
            local private = issecretvalue and (issecretvalue(value) or issecretvalue(old))
            local nested = childDepth or geometryDepth[field]
            if nested and nested > 0 and not (issecretvalue and issecretvalue(value)) and type(value) == "table" then
                value = snapshotFields(value, not private and type(old) == "table" and old or nil, nested)
            end
            if not previous or private or old ~= value then
                if result == previous then result = copyFields(previous) end
                result[field] = value
            end
        end
    end
    -- Equal counts and values prove the key sets match, including for rows
    -- without numeric indices. Check for deletions only when something changed.
    if previous and result == previous and count == fieldCounts[previous] then return previous end
    if previous then
        for field in pairs(previous) do
            if depth or field ~= "provider" then
                local value = source[field]
                if readable(value) and value == nil then
                    if result == previous then result = copyFields(previous) end
                    result[field] = nil
                end
            end
        end
    end
    result = result or {}
    fieldCounts[result] = count
    return result
end

local function inspect(provider, key, obstacles)
    if A.countBenchmark then A.countBenchmark(provider.count) end
    local geometry, claimed, occupied, attachments = provider.inspect(key)
    append(obstacles, occupied)
    if readable(attachments) and type(attachments) == "table" then
        assert(readableTable(attachments))
        for _, frame in ipairs(attachments) do append(obstacles, frame) end
    end
    if not (readable(geometry) and readable(claimed))
        or geometry and (not readableTable(geometry) or not readable(geometry.anchor) or not readable(geometry.owner)) then
        appendAll(obstacles, provider.obstacles[key])
        return nil, true, false
    end
    if geometry then
        append(obstacles, geometry.anchor)
        if geometry.owner ~= geometry.anchor then append(obstacles, geometry.owner) end
        local extra = geometry.obstacles
        if readable(extra) and type(extra) == "table" then
            assert(readableTable(extra))
            for _, frame in ipairs(extra) do append(obstacles, frame) end
        end
        local description = snapshotFields(geometry, provider.descriptions[key])
        description.provider = provider.id
        return description, true, true
    end
    return nil, claimed, true
end

local function inspectKey(key, previous, work)
    local providers = byKey[key]
    if not providers then return end
    local occupied = work.occupied
    truncate(occupied, 0)
    local claims = 0
    for i = 1, #providers do
        local provider = providers[i]
        if not provider.active and not provider.removed then
            if C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded then
                local now=GetTime()
                if now>=provider.nextLoadCheck then
                    provider.nextLoadCheck=now+30
                    for _,name in pairs(provider.addonSet) do
                        if addonLoaded(name) then activate(provider); break end
                    end
                end
            elseif provider.detect then
                local ok,detected=pcall(provider.detect)
                if ok and readable(detected) and detected then activate(provider) end
            end
        end
        if provider.active then
            local obstacles = work.candidate
            truncate(obstacles, 0)
            local ok, geometry, claimed, cache = pcall(inspect, provider, key, obstacles)
            local good = provider.obstacles[key]
            if not ok then
                obstacles, geometry, claimed = good, nil, true
            elseif cache then
                for j = 1, #obstacles do good[j] = obstacles[j] end
                truncate(good, #obstacles)
                provider.descriptions[key] = geometry
            end
            if provider.active and claimed then
                appendAll(occupied, obstacles)
                claims = claims + 1
                local claim = work.claims[claims]
                if not claim then claim = {}; work.claims[claims] = claim end
                claim.provider, claim.geometry, claim.last = provider, geometry, #occupied
            end
        end
    end
    -- Later callbacks can unregister an earlier claimant. Finalize once every
    -- inspector has returned; compact only the removed providers' footprints.
    local read, written, active = 0, 0, 0
    local owner, description
    for i = 1, claims do
        local claim = work.claims[i]
        if claim.provider.active then
            active = active + 1
            owner, description = claim.provider.id, claim.geometry
            if written ~= read then
                for j = read + 1, claim.last do occupied[written + j - read] = occupied[j] end
            end
            written = written + claim.last - read
        end
        read = claim.last
        claim.provider, claim.geometry = nil, nil
    end
    if active == 0 then return end
    if active > 1 then owner, description = nil, nil end
    truncate(occupied, written)
    if previous and previous.provider == owner and previous.geometry == description
        and sameList(previous.obstacles, occupied) then return previous end
    local entry = {provider=owner, geometry=description, obstacles={}}
    appendAll(entry.obstacles, occupied)
    return entry
end

-- Inspect disabled targets as well, since their controls can still obstruct neighbors.
local freeScan = {candidate={}, occupied={}, claims={}}
function A.inspectUI(keys, snapshot)
    snapshot = snapshot or {}
    -- External callbacks may start a second scan while the first is collecting
    -- claims. Each active scan has separate scratch, including on the same key.
    local work = freeScan or {candidate={}, occupied={}, claims={}}
    freeScan = work.next
    for _, key in ipairs(A.edgeKeys) do
        if not keys or keys[key] then snapshot[key] = inspectKey(key, snapshot[key], work) end
    end
    truncate(work.candidate, 0)
    truncate(work.occupied, 0)
    work.next, freeScan = freeScan, work
    return snapshot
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

local function edgeRow(pool, key)
    if not pool then return {} end
    local row = pool[key]
    if not row then row = {}; pool[key] = row end
    return row
end

local function rectLine(segments, pool, i, x1, y1, x2, y2, nx, ny, face)
    local s = edgeRow(pool, i)
    s.x1, s.y1, s.x2, s.y2, s.nx, s.ny, s.face = x1, y1, x2, y2, nx, ny, face
    segments[i] = s
end

-- The anchor must be an identified piece of this UI's decoration. Distances
-- are in the anchor's own units and follow it at any effective UI scale.
function A.uiOuterEdge(owner, anchor, shape, minHeight, scratch)
    if not (A.edgeVisible(owner) and A.edgeVisible(anchor)) then return end
    local w, h = anchor:GetSize()
    if not (A.finite(w) and A.finite(h) and w >= 12 and h >= (minHeight or 12)) then return end
    local g
    if shape == "rect" and scratch then
        local ax, ay = anchor:GetCenter()
        local scale = anchor:GetEffectiveScale()
        if not A.finite(scale) then return end
        g = A.nativeEdgeGeometry(owner, anchor, scratch, ax, ay, scale, w, h)
        if not g then return end
    else
        g = {owner = owner, anchor = anchor, segments = {}, blocks = {}}
    end
    g.uiShape = shape
    local x, y = w / 2, h / 2
    if shape == "round" then
        -- Round art can have slightly asymmetric trim. Keep the effect outside
        -- its widest extent and cap the resulting gap on the narrower axis.
        if math.abs(w-h)>math.max(1,math.min(4,.03*math.min(w,h))) then return end
        local radius=math.max(x,y)
        for _, arc in ipairs({{14,75,"top"}, {105,161,"top"}, {201,256,"bottom"}, {280,343,"bottom"}}) do
            g.segments[#g.segments + 1] = {
                cx = 0, cy = 0, r = radius, a = math.rad(arc[1]), b = math.rad(arc[2]), face = arc[3],
            }
        end
        g.innerRadius = radius - 1
    elseif shape == "rect" then
        local trim = math.min(4, x / 3, y / 3)
        local rim = edgeRow(scratch, "actionRim")
        rim.left, rim.right, rim.bottom, rim.top = -x, x, -y, y
        g.rim = rim
        local lines = scratch and scratch.lines
        rectLine(g.segments, lines, 1, -x+trim, y, x-trim, y, 0, 1, "top")
        rectLine(g.segments, lines, 2, -x+trim, -y, x-trim, -y, 0, -1, "bottom")
        rectLine(g.segments, lines, 3, -x, -y+trim, -x, y-trim, -1, 0, "side")
        rectLine(g.segments, lines, 4, x, -y+trim, x, y-trim, 1, 0, "side")
        local inner = edgeRow(scratch and scratch.boxes, 1)
        inner.left, inner.right, inner.bottom, inner.top = -x+1, x-1, -y+1, y-1
        g.blocks[1] = inner
    else
        return
    end
    return g
end
