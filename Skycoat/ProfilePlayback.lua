local _, A = ...
local readable = A.readableProfileValue
local Playback = {}
Playback.__index = Playback

local points = {TOPLEFT=0, TOP=.5, TOPRIGHT=1, LEFT=0, CENTER=.5, RIGHT=1,
    BOTTOMLEFT=0, BOTTOM=.5, BOTTOMRIGHT=1}

local function insideFreeHalf(layer, width, side)
    if not side then return true end
    local left = points[layer.relativePoint] * width + layer.x - points[layer.point] * layer.width
    if side == "LEFT" then return left + layer.width <= width end
    return left >= 0
end

local function positive(value)
    return A.finite(value) and value > 0
end

local function validSequence(paths)
    if not readable(paths) or type(paths) ~= "table" or #paths == 0 then return false end
    local count = 0
    for i, path in pairs(paths) do
        if not positive(i) or i ~= math.floor(i) or i > #paths or not readable(path) or type(path) ~= "string" or path == "" then
            return false
        end
        count = count + 1
    end
    return count == #paths
end

A.validWeatherPhases = validSequence

local function validLayer(layer)
    return readable(layer) and type(layer) == "table" and readable(layer.class) and type(layer.class) == "string" and layer.class ~= ""
        and readable(layer.point) and points[layer.point] and readable(layer.relativePoint) and points[layer.relativePoint]
        and A.finite(layer.x) and A.finite(layer.y) and positive(layer.width) and positive(layer.height)
        and readable(layer.frameSeconds) and (layer.frameSeconds == nil or positive(layer.frameSeconds)) and validSequence(layer.phases)
end

local function hide(row)
    if row.shown then
        row.texture:Hide()
        row.shown = false
    end
end

function A.newProfilePlayback()
    return setmetatable({pool={}, classes={}}, Playback)
end

function Playback:hide()
    for _, row in ipairs(self.pool) do hide(row) end
end

function Playback:clearClass(class)
    local layers = self.classes[class]
    if layers then
        for _, row in ipairs(layers) do hide(row) end
    end
end

local function bindFrame(self, parent, anchor, width, height, side)
    local frame = self.frame
    if not frame then
        frame = CreateFrame("Frame", nil, parent)
        frame.ignoreInLayout = true
        frame:EnableMouse(false)
        frame:EnableMouseWheel(false)
        if A.ownedFrames then A.ownedFrames[frame] = true end
        self.frame = frame
    elseif self.frameParent ~= parent then
        frame:SetParent(parent)
    end
    if self.frameAnchor ~= anchor or self.side ~= side then
        frame:ClearAllPoints()
        if side then frame:SetPoint(side, anchor, side, 0, 0)
        else frame:SetAllPoints(anchor) end
    end
    if side and (self.side ~= side or self.width ~= width or self.height ~= height) then
        frame:SetSize(width, height)
    end
    self.side = side
    self.frameParent, self.frameAnchor = parent, anchor
end

-- Atlas measurements are already resolved into the parent's layout units by the adapter.
function Playback:bind(parent, anchor, profile, width, height, side)
    if not readable(profile) then profile = nil end
    if self.profile and self.profile == profile and self.frameParent == parent and self.frameAnchor == anchor
        and self.width == width and self.height == height and self.side == side then return true end
    if self.profile then
        for i = 1, self.used do
            local row = self.pool[i]
            hide(row)
            row.phases, row.thaw = nil, nil
        end
        self.classes, self.profile = {}, nil
    end
    if not parent or not anchor or type(profile) ~= "table" or not readable(profile.layers) or type(profile.layers) ~= "table"
        or not positive(profile.width) or not positive(profile.height) or not positive(width) or not positive(height)
        or (side ~= nil and side ~= "LEFT" and side ~= "RIGHT")
        or (InCombatLockdown and InCombatLockdown()) then return false end

    local sx, sy = width / profile.width, height / profile.height
    local used = 0
    for _, layer in ipairs(profile.layers) do
        if validLayer(layer) and insideFreeHalf(layer, profile.width, side) then
            if used == 0 then bindFrame(self, parent, anchor, width, height, side) end
            used = used + 1
            local row = self.pool[used]
            if not row then
                local texture = self.frame:CreateTexture(nil, "ARTWORK")
                texture:Hide()
                row = {texture=texture}
                self.pool[used] = row
            end
            local texture = row.texture
            texture:ClearAllPoints()
            texture:SetPoint(layer.point, self.frame, layer.relativePoint, layer.x * sx, layer.y * sy)
            texture:SetSize(layer.width * sx, layer.height * sy)
            -- A profile without separate thaw art recedes through the same painted phases.
            row.phases, row.thaw = layer.phases, layer.phases
            if not readable(layer.thaw) then row.thaw = nil
            elseif layer.thaw ~= nil then row.thaw = validSequence(layer.thaw) and layer.thaw end
            row.frameSeconds = layer.frameSeconds
            if not row.ready then row.path = nil end
            local layers = self.classes[layer.class]
            if not layers then layers = {}; self.classes[layer.class] = layers end
            layers[#layers + 1] = row
        end
    end
    if used == 0 then return false end
    self.used, self.profile, self.width, self.height = used, profile, width, height
    return true
end

local function paintPhase(row, path)
    if path ~= row.path then
        if A.countBenchmark then A.countBenchmark("Profile texture assignments", 1) end
        row.ready = row.texture:SetTexture(path) ~= false
        row.path = path
    end
    if not row.ready then
        hide(row)
        return false
    end
    if not row.shown then
        row.texture:Show()
        row.shown = true
    end
    return true
end

-- A clock deadline is useful only while an active strip has another frame to show.
function Playback:setClass(class, amount, motionClock, isThaw)
    local layers = self.classes[class]
    if not layers then return false, -math.huge, 1 end
    if not positive(amount) then self:clearClass(class); return false, -math.huge, 0 end
    amount = math.min(amount, 1)
    -- All amounts in (lower, upper] produce the current pose for these rows.
    local moving, lower, upper = false, 0, 1
    for _, row in ipairs(layers) do
        local paths = row.phases
        if isThaw then paths = row.thaw end
        if not paths then
            hide(row)
        elseif row.frameSeconds and #paths > 1 then
            local clock = A.finite(motionClock) and motionClock or 0
            local index = 1 + math.floor(clock / row.frameSeconds) % #paths
            if paintPhase(row, paths[index]) then
                moving = true
            else
                -- A missing frame makes this loop incomplete. Retry only on a fresh binding.
                if paths == row.phases then row.phases = nil end
                if paths == row.thaw then row.thaw = nil end
            end
        else
            local count = #paths
            local index = math.ceil(amount * count)
            lower = math.max(lower, (index - 1) / count)
            upper = math.min(upper, index / count)
            paintPhase(row, paths[index])
        end
    end
    return moving, lower, upper
end
