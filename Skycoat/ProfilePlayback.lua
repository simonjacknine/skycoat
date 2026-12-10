local _, A = ...
local readable = A.readableProfileValue
local Playback = {}
Playback.__index = Playback

local points = {TOPLEFT=0, TOP=.5, TOPRIGHT=1, LEFT=0, CENTER=.5, RIGHT=1,
    BOTTOMLEFT=0, BOTTOM=.5, BOTTOMRIGHT=1}

local function insideFreeHalf(layer, width, side, fall)
    if not side then return true end
    if fall and fall.flipbook then return false end
    local left = points[layer.relativePoint] * width + layer.x - points[layer.point] * layer.width
    local dx = fall and fall.x or 0
    if side == "LEFT" then return left + layer.width + math.max(0,dx) <= width end
    return left + math.min(0,dx) >= 0
end

local function positive(value)
    return A.finite(value) and value > 0
end

-- Authored sequences and variant families must not contain holes or metadata.
local function array(items, allowEmpty)
    if not readable(items) or type(items) ~= "table" or not allowEmpty and #items == 0 then return false end
    local count = 0
    for i in pairs(items) do
        if not positive(i) or i ~= math.floor(i) or i > #items then return false end
        count = count + 1
    end
    return count == #items
end

local function validSequence(paths)
    if not array(paths) then return false end
    for _, path in ipairs(paths) do
        if not readable(path) or type(path) ~= "string" or path == "" then return false end
    end
    return true
end
A.validWeatherPhases = validSequence

function A.profileEffectTier()
    local settings=A.profileSettings or SkycoatDB
    local tier=settings and settings.effekt
    return A.finite(tier) and tier>=1 and tier<=3 and tier or 2
end

-- Choose one entire family of matching layers for this target and seed.
function A.profileVariant(profile, key, seed)
    if not readable(profile) or type(profile)~="table" or not readable(profile.layers)
        or not readable(profile.variants) then return end
    if profile.layers~=nil and not array(profile.layers,true) then return end
    if profile.variants==nil then return profile.layers and 0 end
    if not array(profile.variants) then return end
    for _, family in ipairs(profile.variants) do
        if not array(family) then return end
    end
    if not seed then
        local runtime=A.runtime
        local state=runtime and (runtime.mode=="live" and runtime.real or runtime.sim)
        local settings=A.profileSettings or SkycoatDB
        seed=state and state.seed or settings and settings.seed
    end
    if not A.finite(seed) then seed=1 end
    local salt=0
    for i=1,#key do salt=(salt*31+key:byte(i))%2147483647 end
    return 1+math.floor(A.unit(seed,salt)*#profile.variants)
end

local function integer(value)
    return positive(value) and math.floor(value) == value
end

local function validFlipBook(book)
    return readable(book) and type(book) == "table"
        and integer(book.rows) and integer(book.columns) and integer(book.frames)
        and book.frames <= book.rows * book.columns
        and positive(book.width) and positive(book.height)
        and A.finite(book.offsetX) and A.finite(book.offsetY)
end

local function validFall(fall, staged)
    return readable(fall) and type(fall)=="table" and A.finite(fall.x) and A.finite(fall.y)
        and positive(fall.seconds) and positive(fall.fadeSeconds) and fall.fadeSeconds<=fall.seconds
        and readable(fall.texture) and (fall.texture==nil or type(fall.texture)=="string" and fall.texture~="")
        and readable(fall.flipbook)
        and (fall.flipbook == nil or validFlipBook(fall.flipbook) and (staged or type(fall.texture) == "string"))
end

local function path(value)
    return readable(value) and type(value)=="string" and value~=""
end

local function validStages(stages, phases)
    if not array(stages) then return false end
    local previous = 0
    for _, stage in ipairs(stages) do
        if not readable(stage) or type(stage) ~= "table" or not integer(stage.phase)
            or stage.phase <= previous or stage.phase > #phases
            or not path(stage.cracked) or stage.cracked == phases[stage.phase]
            or not path(stage.texture) or not path(stage.rest) or not validSequence(stage.after) then return false end
        previous = stage.phase
    end
    return true
end

-- A complete authored split shares the base layer's anchor. An incomplete
-- transition leaves the ordinary material sequence available.
function A.profileFracture(layer)
    local split=layer.fracture
    if not readable(split) or type(split)~="table" or layer.frameSeconds or layer.fall
        or not readable(split.stages) or not validSequence(layer.phases) then return end
    local staged = split.stages ~= nil
    if not validFall(split, staged) then return end
    if staged then
        if split.flipbook and validStages(split.stages, layer.phases) then return split end
        return
    end
    if not split.flipbook and split.x==0 and split.y==0
        or not path(split.intact) or not path(split.texture) or not path(split.rest)
        or not validSequence(split.after) then return end
    local last=#layer.phases
    if not readable(split.cracked) then return end
    if split.cracked~=nil then
        if not path(split.cracked) or split.cracked~=layer.phases[last] then return end
        last=last-1
    end
    if layer.phases[last]==split.intact then return split end
end

local function validLayer(layer)
    return readable(layer) and type(layer) == "table" and readable(layer.class) and type(layer.class) == "string" and layer.class ~= ""
        and readable(layer.point) and points[layer.point] and readable(layer.relativePoint) and points[layer.relativePoint]
        and A.finite(layer.x) and A.finite(layer.y) and positive(layer.width) and positive(layer.height)
        and readable(layer.snowSite) and readable(layer.snowChoice)
        and (layer.snowSite==nil and layer.snowChoice==nil or layer.class=="snow"
            and integer(layer.snowSite) and layer.snowSite<=3 and integer(layer.snowChoice) and layer.snowChoice<=2)
        and readable(layer.minEffect) and (layer.minEffect==nil or positive(layer.minEffect) and layer.minEffect<=3
            and layer.minEffect==math.floor(layer.minEffect))
        and readable(layer.frameSeconds) and (layer.frameSeconds == nil or positive(layer.frameSeconds))
        and readable(layer.fall) and (layer.fall==nil or validFall(layer.fall) and layer.frameSeconds==nil) and validSequence(layer.phases)
end

local function hide(row)
    row.loopPaths = nil
    if row.shown then
        row.texture:Hide()
        row.shown = false
    end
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

-- Keep painting the latest model pose into the cache while the attached
-- rest is visible. The native completion callback publishes that pose once.
local function basePose(row, asset)
    if row.holding then row.follow=asset
    elseif asset then return paintPhase(row,asset)
    else hide(row) end
end

local flights = {}
local flightRate = 1

local function releaseFlight(flight)
    flights[flight] = nil
    hide(flight)
    local row=flight.row
    if row and row.holding then
        row.holding=false
        basePose(row,row.follow)
        row.follow=nil
    end
end

local function stopFlight(flight)
    if flight and flights[flight] then
        flight.group:Stop()
        releaseFlight(flight)
    end
end

function A.stopProfileFlights()
    for flight in pairs(flights) do stopFlight(flight) end
end

function A.setProfileFlightRate(rate)
    if rate==flightRate then return end
    for flight in pairs(flights) do
        if rate==0 then
            flight.group:Pause()
        else
            flight.group:SetAnimationSpeedMultiplier(rate)
            if flightRate==0 then flight.group:Play() end
        end
    end
    flightRate=rate
end

local function prepareFlight(frame, row, layer, sx, sy, fall)
    local book = fall.flipbook
    local slot = book and "flipbookFlight" or "translationFlight"
    local flight = row[slot]
    if not flight then
        local texture = frame:CreateTexture(nil, "ARTWORK")
        texture:Hide()
        local group = texture:CreateAnimationGroup()
        local move = group:CreateAnimation(book and "FlipBook" or "Translation")
        local fade = group:CreateAnimation("Alpha")
        move:SetOrder(1)
        if not book then move:SetSmoothing("IN") end
        fade:SetOrder(1)
        fade:SetFromAlpha(1)
        fade:SetToAlpha(0)
        flight = {row=row, texture=texture, group=group, move=move, fade=fade}
        group:SetScript("OnFinished", function() releaseFlight(flight) end)
        row[slot] = flight
    end
    row.flight = flight
    flight.texture:ClearAllPoints()
    if book then
        -- Each cell already contains the translated and rotated fragment.
        flight.texture:SetPoint(layer.point, frame, layer.relativePoint,
            (layer.x + book.offsetX) * sx, (layer.y + book.offsetY) * sy)
        flight.texture:SetSize(book.width * sx, book.height * sy)
        flight.move:SetFlipBookRows(book.rows)
        flight.move:SetFlipBookColumns(book.columns)
        flight.move:SetFlipBookFrames(book.frames)
    else
        flight.texture:SetPoint(layer.point, frame, layer.relativePoint, layer.x*sx, layer.y*sy)
        flight.texture:SetSize(layer.width*sx, layer.height*sy)
        flight.move:SetOffset(fall.x*sx, fall.y*sy)
    end
    flight.move:SetDuration(fall.seconds)
    flight.fade:SetStartDelay(fall.seconds-fall.fadeSeconds)
    flight.fade:SetDuration(fall.fadeSeconds)
    flight.asset = fall.texture or layer.phases[#layer.phases]
    if not flight.ready then flight.path=nil end
end

function A.newProfilePlayback()
    return setmetatable({pool={}, classes={}}, Playback)
end

function Playback:hide()
    for _, row in ipairs(self.pool) do stopFlight(row.flight); hide(row) end
end

function Playback:clearClass(class)
    local layers = self.classes[class]
    if layers then
        for _, row in ipairs(layers) do stopFlight(row.flight); hide(row) end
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
        frame:SetScript("OnHide", function()
            self.hidden=true
            for _, row in ipairs(self.pool) do stopFlight(row.flight) end
        end)
        frame:SetScript("OnShow", function() self.hidden=false end)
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
function Playback:bind(parent, anchor, profile, width, height, side, tier, variant, blocked)
    if not readable(profile) then profile = nil end
    tier = tier or 3
    if self.profile and self.tier==tier and self.variant==(variant or 0) and self.profile == profile and self.frameParent == parent and self.frameAnchor == anchor
        and self.width == width and self.height == height and self.side == side and self.blocked==blocked then return true end
    if self.profile then
        for i = 1, self.used do
            local row = self.pool[i]
            stopFlight(row.flight)
            hide(row)
            row.phases, row.thaw = nil, nil
        end
        self.classes, self.profile, self.blocked = {}, nil, nil
    end
    if not parent or not anchor or type(profile) ~= "table"
        or not positive(profile.width) or not positive(profile.height) or not positive(width) or not positive(height)
        or (side ~= nil and side ~= "LEFT" and side ~= "RIGHT")
        or (InCombatLockdown and InCombatLockdown()) then return false end

    if variant==nil then variant=A.profileVariant(profile, "", 1) end
    if variant==nil then return false end
    self.tier,self.variant,self.blocked=tier,variant,blocked
    local sx, sy = width / profile.width, height / profile.height
    self.cyclingSnow=false
    local siteChoices={}
    local used = 0
    local function prepare(layers)
        for _, layer in ipairs(layers) do
            if validLayer(layer) and tier >= (layer.minEffect or 1) and insideFreeHalf(layer, profile.width, side, layer.fall) then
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
                local split
                if not (blocked and blocked[layer]) then split=A.profileFracture(layer) end
                if split and not insideFreeHalf(layer,profile.width,side,split) then split=nil end
                row.split, row.stageSplits, row.selectedSplit, row.restoreSplit=split,nil,nil,false
                if split and split.stages then
                    row.stageSplits, row.restoreSplit = {}, true
                    for _, stage in ipairs(split.stages) do
                        row.stageSplits[layer.phases[stage.phase]] = stage
                    end
                end
                local flight=split or layer.fall
                row.canFall=flight~=nil
                if flight then prepareFlight(self.frame,row,layer,sx,sy,flight) end
                row.site,row.choice=layer.snowSite,layer.snowChoice
                row.single=layer.class=="snow" and {row} or nil
                if row.site then
                    self.cyclingSnow=true
                    local choices=siteChoices[row.site] or {}
                    choices[#choices+1]=row.choice
                    siteChoices[row.site],row.choices=choices,choices
                end
                row.generation,row.coverSeed=nil,nil
                row.frameSeconds = layer.frameSeconds
                if not row.ready then row.path = nil end
                local subscribers = self.classes[layer.class]
                if not subscribers then subscribers = {}; self.classes[layer.class] = subscribers end
                subscribers[#subscribers + 1] = row
            end
        end
    end
    if profile.layers then prepare(profile.layers) end
    if variant>0 then prepare(profile.variants[variant]) end
    if used == 0 then return false end
    self.used, self.profile, self.width, self.height = used, profile, width, height
    return true
end

local function loopFrame(row, paths, clock, tickSeconds)
    local step = math.floor(clock / row.frameSeconds)
    local count = #paths
    local index = 1 + step % count
    if row.loopPaths == paths then
        local elapsed = step - row.loopStep
        if tickSeconds == 0 or elapsed == 0 then
            index = row.loopIndex
        elseif elapsed > 0 and elapsed % count == 0 and tickSeconds
            and elapsed <= math.ceil(tickSeconds / row.frameSeconds) then
            -- When each tick spans whole loops, rotate the sampled phase once
            -- per tick. The clock keeps late subscribers on the same frame.
            index = 1 + (step + math.floor(step / elapsed)) % count
        end
    end
    row.loopPaths, row.loopStep, row.loopIndex = paths, step, index
    return index
end

-- A clock deadline is useful only while an active strip has another frame to show.
local function paintRows(self, layers, amount, motionClock, isThaw, fracture, fade, tickSeconds, broken, breakAmount)
    if fracture and not self.hidden and flightRate>0 then
        for _,row in ipairs(layers) do
            local split = row.split
            local selected
            if row.stageSplits then
                selected = row.stageSplits[row.path]
                row.restoreSplit = false
            elseif split and (row.path == split.intact or row.path == split.cracked) then
                selected = split
            end
            if row.canFall and row.shown and (not split or selected) then
                local flight=row.flight
                stopFlight(flight)
                if paintPhase(flight,selected and selected.texture or flight.asset)
                    and (not selected or paintPhase(row,selected.rest)) then
                    row.holding = selected ~= nil
                    row.selectedSplit = selected
                    flights[flight]=true
                    flight.group:SetAnimationSpeedMultiplier(flightRate)
                    flight.group:Play()
                else
                    hide(flight)
                    -- An unavailable split asset leaves the ordinary material
                    -- in control until a fresh bind can retry the palette.
                    if split then row.split,row.stageSplits,row.selectedSplit,row.canFall=nil,nil,nil,false end
                end
            end
        end
    end
    if not positive(amount) then
        for _,row in ipairs(layers) do basePose(row,nil) end
        return false, -math.huge, 0
    end
    amount = math.min(amount, 1)
    -- All amounts in (lower, upper] produce the current pose for these rows.
    local moving, lower, upper = false, 0, 1
    local opacity = 1
    if fade then
        local index=math.ceil(amount*32)
        opacity=index/32
        lower,upper=(index-1)/32,opacity
    end
    for _, row in ipairs(layers) do
        if opacity~=(row.opacity or 1) then
            row.texture:SetAlpha(opacity)
            row.opacity=opacity
        end
        local paths = row.phases
        if row.stageSplits then
            if row.restoreSplit then
                if broken and A.finite(breakAmount) and breakAmount > 0 then
                    local source = row.phases[math.ceil(math.min(breakAmount, 1)*#row.phases)]
                    row.selectedSplit = row.stageSplits[source]
                end
                row.restoreSplit = false
            end
            if not broken then row.selectedSplit = nil end
        end
        local selected = row.stageSplits and row.selectedSplit
        if broken and selected then paths = selected.after
        elseif broken and row.split and not row.stageSplits then paths = row.split.after
        elseif isThaw then paths = row.thaw end
        if not paths then
            basePose(row,nil)
        elseif row.frameSeconds and #paths > 1 then
            local clock = A.finite(motionClock) and motionClock or 0
            local index = loopFrame(row, paths, clock, tickSeconds)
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
            basePose(row, paths[index])
        end
    end
    return moving, lower, upper
end

-- Three births spaced a seed-defined interval apart. Each birth is paired
-- with the onset of thaw two births earlier. The slot is free before reuse.
local function coverEnvelope(row, age)
    if age<0 then return 0 end
    if age<2 then return math.min(1,age/row.growTime),false end
    return math.max(0,1-(age-2)/row.thawTime),true
end

local function coverPose(row, seed, time)
    if row.coverSeed~=seed then
        row.coverSeed=seed
        row.interval=12+8*A.unit(seed,701)
        row.startSlot=(row.site-1+math.floor(3*A.unit(seed,702)))%3
        stopFlight(row.flight)
        row.selectedSplit=nil
        row.generation=nil
    end
    local beat=time/row.interval
    local generation=math.floor((beat-row.startSlot)/3)
    if generation<0 then return 0 end
    local age=beat-row.startSlot-3*generation
    if row.generation~=generation then
        local roll=A.hash(seed,3*generation+row.site)
        row.canRelease=A.unit(roll,706)<.5
        row.activeChoice=row.choices[1+math.floor(#row.choices*A.unit(roll,703))]
        row.growTime=.78+.48*A.unit(roll,704)
        row.thawTime=.70+.30*A.unit(roll,705)
        row.generation=generation
        stopFlight(row.flight)
        row.selectedSplit=nil
    end
    if row.activeChoice~=row.choice then return 0 end
    return coverEnvelope(row,age)
end

function Playback:setClass(class, amount, clock, thaw, fracture, fade, tick, broken, breakAmount, state)
    local layers=self.classes[class]
    if not layers then return false,-math.huge,1 end
    if not self.cyclingSnow or class~="snow" then
        return paintRows(self,layers,amount,clock,thaw,fracture,fade,tick,broken,breakAmount)
    end
    local seed=state and (state.coverSeed or state.seed) or 1
    local time=state and state.coverTime or 0
    local lower,upper=-math.huge,1
    for _,row in ipairs(layers) do
        local scale,localThaw=1,false
        if row.site then scale,localThaw=coverPose(row,seed,time) end
        local eligible,releaseMass=broken,breakAmount
        if row.site and broken then
            eligible=false
            if row.generation and scale>0 and state and state.coverBreakTime and breakAmount
                and (row.canRelease or A.runtime and A.runtime.mode=="test") then
                local age=state.coverBreakTime/row.interval-row.startSlot-3*row.generation
                if age>=0 and age<2 then
                    releaseMass=breakAmount*coverEnvelope(row,age)
                    eligible=row.stageSplits and row.stageSplits[row.phases[math.ceil(releaseMass*#row.phases)]]~=nil
                end
            end
        end
        if scale<=0 then stopFlight(row.flight) end
        local _,lo,hi=paintRows(self,row.single,amount*scale,clock,thaw or localThaw,
            fracture and eligible,fade,tick,eligible,releaseMass)
        if scale>0 then
            lower=math.max(lower,lo/scale)
            upper=math.min(upper,hi/scale)
        end
    end
    return false,lower,upper
end
