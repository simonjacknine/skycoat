local _, A = ...
local providers = {}

-- A provider claims only the modules it actually replaces. A claim with no
-- geometry reserves the module while its frame is hidden or unreadable.
function A.registerUIAdapter(name, inspect)
    providers[#providers + 1] = {name = name, inspect = inspect}
end

-- Inspect once per layout refresh, including disabled modules. Their visible
-- replacement frames still occupy space next to other weather effects.
function A.inspectUI()
    local snapshot = {}
    for _, key in ipairs(A.edgeKeys) do
        for _, provider in ipairs(providers) do
            local ok, geometry, claimed, occupied, attachments = pcall(provider.inspect, key)
            if not ok or geometry or claimed then
                local entry = snapshot[key]
                if not entry then
                    entry = {obstacles = {}}
                    snapshot[key] = entry
                    entry.provider = provider.name
                    entry.geometry = ok and geometry or nil
                else
                    -- Two active replacement UIs can coexist on different
                    -- modules. On one module there is no reliable draw target.
                    entry.provider = nil
                    entry.geometry = nil
                end
                if ok and geometry then
                    geometry.provider = provider.name
                    local obstacles = entry.obstacles
                    obstacles[#obstacles + 1] = geometry.anchor
                    if geometry.owner ~= geometry.anchor then obstacles[#obstacles + 1] = geometry.owner end
                    for _, frame in ipairs(geometry.obstacles or {}) do obstacles[#obstacles + 1] = frame end
                elseif ok and occupied then
                    -- A borderless panel still obscures another module's weather.
                    entry.obstacles[#entry.obstacles + 1] = occupied
                end
                -- Detached controls can remain visible after their window closes.
                if ok and attachments then
                    for _, frame in ipairs(attachments) do
                        entry.obstacles[#entry.obstacles + 1] = frame
                    end
                end
            end
        end
    end
    return snapshot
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
