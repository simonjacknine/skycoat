local _, A = ...
local min, huge = math.min, math.huge

A.profileCadences = {
    {id="material", label="Surface deposits", hz=10},
    {id="gentle", label="Slow motion", hz=5},
    {id="fast", label="Fast motion", hz=15},
    {id="flash", label="Lightning", hz=33},
}

local rates = {}
for _, category in ipairs(A.profileCadences) do rates[category.id] = category end
function A.profileCadenceHz(id)
    local category = rates[id]
    if not category then return end
    local saved = SkycoatDB and SkycoatDB.profileRates
    local hz = type(saved) == "table" and saved[id]
    if A.finite(hz) then return math.max(1, min(60, math.floor(hz + .5))) end
    return category.hz
end

-- Bindings survive between model samples. Only classes used by a bound profile
-- subscribe, and a class shared by multiple surfaces samples the model once.
local renderer = {nextDue=huge}
A.profileRenderer = renderer
local slots, groups, active = {}, {}, {}

local function activate(id, group)
    for _, def in ipairs(A.profileClasses) do
        if def.id == id and rates[def.category] and A.profileClassEnabled(id) then
            group.definition, group.sampleNow = def, true
            active[id] = group
            renderer.nextDue = 0
            return
        end
    end
end

function renderer:unbind(key)
    local slot = slots[key]
    if not slot or not slot.profile then return false end
    for id in pairs(slot.player.classes) do
        local group = groups[id]
        group.views[slot] = nil
        if not next(group.views) then active[id], groups[id] = nil, nil end
    end
    slot.player:bind(nil)
    slot.profile, slot.anchor, slot.parent = nil, nil, nil
    if not next(active) then self.nextDue = huge end
    return true
end

function renderer:bind(key, enabled)
    local parent, anchor, profile, width, height
    if enabled then
        if A.countBenchmark then A.countBenchmark("Profile resolutions", 1) end
        parent, anchor, profile, width, height = A.resolveWeatherProfile(key)
    end
    local slot = slots[key]
    if not profile then return self:unbind(key) end
    if slot and slot.profile == profile and slot.anchor == anchor and slot.parent == parent
        and slot.width == width and slot.height == height then return false end
    local replaced = self:unbind(key)
    if not slot then slot = {player=A.newProfilePlayback()}; slots[key] = slot end
    if not slot.player:bind(parent, anchor, profile, width, height) then return replaced end
    slot.parent, slot.anchor, slot.profile, slot.width, slot.height = parent, anchor, profile, width, height
    for id in pairs(slot.player.classes) do
        local group = groups[id]
        if not group then group = {views={}, at=0}; groups[id] = group end
        group.views[slot] = {fresh=true}
        activate(id, group)
    end
    return true
end

function renderer:clear()
    for key in pairs(slots) do self:unbind(key) end
end

function renderer:isBound(key)
    return slots[key] and slots[key].profile ~= nil
end

function renderer:hasSubscribers()
    return next(active) ~= nil
end

function renderer:classChanged(id, enabled)
    local group = groups[id]
    if not group then return end
    if enabled then
        group.at = 0
        for _, view in pairs(group.views) do view.fresh = true end
        activate(id, group)
    else
        active[id] = nil
        for slot, view in pairs(group.views) do
            slot.player:clearClass(id)
            view.moving = false
        end
        if not next(active) then self.nextDue = huge end
    end
    return true
end

function A.setProfileCadenceHz(id, value)
    if not rates[id] or not A.finite(value) or not SkycoatDB then return end
    value = math.max(1, min(60, math.floor(value + .5)))
    if value == A.profileCadenceHz(id) then return end
    if type(SkycoatDB.profileRates) ~= "table" then SkycoatDB.profileRates = {} end
    SkycoatDB.profileRates[id] = value
    local rescheduled = false
    for _, group in pairs(active) do
        if group.definition.category == id and group.lastDraw then
            group.at = group.lastDraw + 1 / value
            renderer.nextDue = min(renderer.nextDue, group.at)
            rescheduled = true
        end
    end
    if rescheduled and A.wakeProfileDriver then A.wakeProfileDriver() end
    if A.refreshOptions then A.refreshOptions() end
end

-- A static strip can hold its painted stage across many distinct model samples.
-- All subscribers agree on the intersection of their current mass ranges.
local function stageChanged(binding, amount, thaw)
    return not binding.lower or binding.thaw ~= thaw or amount <= binding.lower or amount > binding.upper
end

function renderer:update(state, now, clock, sample, motion)
    local due = huge
    for id, group in pairs(active) do
        if sample or group.sampleNow then
            if A.countBenchmark then A.countBenchmark("Profile model samples", 1) end
            local amount, thaw = group.definition.sample(state)
            group.amount = A.finite(amount) and math.max(0, min(1, amount)) or 0
            group.isThaw = thaw == true
        end
        local amount, thaw = group.amount, group.isThaw
        local changed = stageChanged(group, amount, thaw)
        if group.sampleNow or (changed or motion and group.moving) and now + .000001 >= group.at then
            local moving, lower, upper = false, -huge, 1
            for slot, view in pairs(group.views) do
                if view.fresh or stageChanged(view, amount, thaw) or motion and view.moving then
                    if A.countBenchmark then A.countBenchmark("Profile playback updates", 1) end
                    view.moving, view.lower, view.upper = slot.player:setClass(id, amount, clock, thaw)
                    view.thaw, view.fresh = thaw, false
                end
                moving = moving or view.moving
                lower, upper = math.max(lower, view.lower), min(upper, view.upper)
            end
            group.moving, group.lower, group.upper, group.thaw = moving, lower, upper, thaw
            group.sampleNow, group.lastDraw = false, now
            group.at = now + 1 / A.profileCadenceHz(group.definition.category)
            changed = false
        end
        if changed or motion and group.moving then due = min(due, group.at) end
    end
    self.nextDue = due
end
