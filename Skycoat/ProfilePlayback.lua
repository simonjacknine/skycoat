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

local function targetSalt(key)
    local salt=0
    for i=1,#key do salt=(salt*31+key:byte(i))%2147483647 end
    return salt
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
    return 1+math.floor(A.unit(seed,targetSalt(key))*#profile.variants)
end

local function integer(value)
    return positive(value) and math.floor(value) == value
end

local function validGrid(book)
    return readable(book) and type(book) == "table"
        and integer(book.rows) and integer(book.columns) and integer(book.frames)
        and book.frames <= book.rows * book.columns
end

local function validFlipBook(book)
    return validGrid(book) and positive(book.width) and positive(book.height)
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
    if not validFall(split, staged) or not readable(split.rebuild)
        or split.rebuild~=nil and not validSequence(split.rebuild) then return end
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

local function validColor(value)
    return A.finite(value) and value>=0 and value<=1
end

local function validTint(tint)
    return readable(tint) and (tint==nil or type(tint)=="table"
        and validColor(tint[1]) and validColor(tint[2]) and validColor(tint[3]))
end

local function applyTint(row,tint)
    if tint then row.texture:SetVertexColor(tint[1],tint[2],tint[3])
    elseif row.tinted then row.texture:SetVertexColor(1,1,1) end
    row.tinted=tint~=nil
end

local function validLayer(layer)
    return readable(layer) and type(layer) == "table" and readable(layer.class) and type(layer.class) == "string" and layer.class ~= ""
        and readable(layer.point) and points[layer.point] and readable(layer.relativePoint) and points[layer.relativePoint]
        and A.finite(layer.x) and A.finite(layer.y) and positive(layer.width) and positive(layer.height)
        and validTint(layer.tint) and readable(layer.snowCover)
        and (layer.snowCover==nil or layer.snowCover==true and layer.class=="snow")
        and readable(layer.snowCycle)
        and (layer.snowCycle==nil or layer.snowCycle==true and layer.class=="snow")
        and readable(layer.minEffect) and (layer.minEffect==nil or positive(layer.minEffect) and layer.minEffect<=3
            and layer.minEffect==math.floor(layer.minEffect))
        and readable(layer.frameSeconds) and (layer.frameSeconds == nil or positive(layer.frameSeconds))
        and readable(layer.fall) and (layer.fall==nil or validFall(layer.fall) and layer.frameSeconds==nil) and validSequence(layer.phases)
        and readable(layer.loop) and (layer.loop==nil or validGrid(layer.loop)
            and positive(layer.loop.seconds) and readable(layer.loop.byAmount)
            and readable(layer.loop.fallHeight) and (layer.loop.fallHeight==nil
                or layer.class=="snowfall" and positive(layer.loop.fallHeight))
            and readable(layer.loop.once) and (layer.loop.once==nil or layer.loop.once==true and layer.loop.byAmount==nil)
            and readable(layer.loop.water) and (layer.loop.water==nil or layer.loop.water==true
                and (layer.class=="runoff" or layer.class=="rainfilm" or layer.class=="rain" or layer.class=="storm")
                and layer.loop.once==nil)
            and readable(layer.loop.pulse) and (layer.loop.pulse==nil or layer.loop.pulse==true
                and layer.loop.water and layer.class=="runoff" and layer.loop.byAmount==nil)
            and readable(layer.loop.gust)
            and (layer.loop.gust==true and layer.class=="snowdrift" and #layer.phases>=3
                    and layer.loop.once==nil and layer.loop.byAmount==nil
                or layer.loop.gust==nil and (layer.loop.byAmount==true or layer.loop.byAmount==nil and #layer.phases==1))
            and layer.frameSeconds==nil
            and layer.fall==nil and readable(layer.fracture) and layer.fracture==nil
            and readable(layer.thaw) and layer.thaw==nil)
end
A.validWeatherLayer = validLayer

-- Native repeats never subscribe to the Lua frame clock. Only visible
-- animations take part in rate changes. A paused first paint shows cell 1.
local flights, repeats = {}, {}
local flightRate = 1
local paintPhase

-- Keep a separate seeded stream for every exposed ledge. Pick only at
-- transparent book boundaries. Weather opacity never chooses the sheet.
local function nextGust(row)
    local seed=row.owner.gustSeed
    if seed~=row.gustSeed then
        row.gustSeed=seed
        row.gustDraw=A.hash(seed,row.gustSalt)
        row.gustIndex=nil
    end
    local previous=row.gustIndex
    row.gustDraw=A.hash(row.gustDraw,7937)
    local index=1+row.gustDraw%(#row.phases-(previous and 1 or 0))
    if previous and index>=previous then index=index+1 end
    row.gustIndex=index
    return row.phases[index]
end

local function setGrid(animation, book)
    animation:SetFlipBookRows(book.rows)
    animation:SetFlipBookColumns(book.columns)
    animation:SetFlipBookFrames(book.frames)
end

-- Each native book has its own stream. Advance only when that book wraps,
-- never on a model sample, a density change or a speed-slider update.
local function waterCycle(row)
    local seed=row.owner.waterSeed or 1
    if seed~=row.waterSeed then
        row.waterSeed=seed
        row.waterDraw=A.hash(seed,row.waterSalt)
    end
    local draw=A.hash(row.waterDraw,row.waterDraw%65521)
    row.waterDraw=draw
    local rest=row.loop.pulse and not row.rest and draw%100<32 or false
    -- Only authored tracks with transparent first and last cells can skip
    -- a pass. A resting track keeps its native clock, even while drying.
    if rest~=(row.rest or false) then
        row.rest=rest
        row.texture:SetAlpha(rest and 0 or row.opacity or 1)
    end
    local jitter=A.unit(draw,8731)
    if rest then row.waterRate=.95+1.4*jitter
    elseif row.loop.pulse then row.waterRate=.71+.52*jitter
    else row.waterRate=1+row.waterSpread*(2*jitter-1) end
end

local function prepareRepeat(row, layer, height, scale)
    local loop=layer.loop
    if not row.repeatGroup then
        local group=row.texture:CreateAnimationGroup()
        row.repeatGroup=group
        row.book=group:CreateAnimation("FlipBook")
        row.book:SetOrder(1)
    end
    -- The seeded pulse starts each strike. Never wrap to the bright first
    -- cell while waiting for the driver's dark boundary on a slow client.
    local mode=(loop.once or layer.class=="lightning") and "NONE" or "REPEAT"
    if row.repeatMode~=mode then
        row.repeatGroup:SetLooping(mode)
        if mode=="NONE" then
            row.repeatGroup:SetScript("OnFinished",function()
                repeats[row]=nil
                row.texture:Hide()
                row.shown=false
            end)
        elseif row.repeatMode then
            row.repeatGroup:SetScript("OnFinished",nil)
        end
        row.repeatMode=mode
    end
    if loop.water then
        row.waterSpread=layer.class=="runoff" and .29 or layer.class=="rainfilm" and .19 or .12
        row.repeatGroup:SetScript("OnLoop",function(group)
            if repeats[row] and row.shown and flightRate>0 then
                waterCycle(row)
                group:SetAnimationSpeedMultiplier(flightRate*row.waterRate)
            end
        end)
    elseif loop.gust then
        row.repeatGroup:SetScript("OnLoop",function()
            if repeats[row] and row.shown and flightRate>0 then
                paintPhase(row,nextGust(row))
            end
        end)
    end
    setGrid(row.book,loop)
    local duration=loop.seconds
    if loop.fallHeight then duration=duration*height*scale/loop.fallHeight end
    if loop.gust then duration=duration*(.91+.18*A.unit(row.gustSalt,37)) end
    row.book:SetDuration(duration)
end

local function startRepeat(row)
    if repeats[row] then return end
    repeats[row]=true
    if row.loop.water then waterCycle(row) end
    if flightRate==0 then
        row.texture:SetTexCoord(0,1/row.loop.columns,0,1/row.loop.rows)
        row.firstCell=true
    else
        row.repeatGroup:SetAnimationSpeedMultiplier(flightRate*(row.waterRate or 1))
        row.repeatGroup:Play()
    end
end

local function stopRepeat(row)
    if not repeats[row] then return end
    repeats[row]=nil
    if not row.firstCell then row.repeatGroup:Stop() end
    if row.rest then
        row.texture:SetAlpha(row.opacity or 1)
        row.rest=nil
    end
    row.firstCell=nil
    row.texture:SetTexCoord(0,1,0,1)
end

local function hide(row)
    row.loopPaths = nil
    if row.shown then
        if row.loop then stopRepeat(row) end
        row.texture:Hide()
        row.shown = false
    end
end

paintPhase=function(row, path)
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
        if row.loop and not row.owner.hidden then startRepeat(row) end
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

local function applyRate(group,rate)
    if rate==0 then
        group:Pause()
    else
        group:SetAnimationSpeedMultiplier(rate)
        if flightRate==0 then group:Play() end
    end
end

function A.setProfileFlightRate(rate)
    if rate==flightRate then return end
    for flight in pairs(flights) do applyRate(flight.group,rate) end
    for row in pairs(repeats) do
        if row.firstCell then
            row.firstCell=nil
            row.texture:SetTexCoord(0,1,0,1)
        end
        applyRate(row.repeatGroup,rate*(row.waterRate or 1))
    end
    flightRate=rate
end

-- Class order is independent of pack registration and pool reuse. A
-- released fragment keeps its parent sublevel for an exact first cell.
local depth={rainfilm=-4,ice=-3,glaze=-2,icefringe=-1,icicle=-1,snow=1,wind=1,
    snowdrift=2,snowfall=2,snowslide=2,icechips=2,icewind=2,rain=2,storm=2,runoff=2,meltwater=2,lightning=3}
local function setDepth(row, class)
    local level=depth[class] or 0
    if row.level~=level and row.texture.SetDrawLayer then
        row.texture:SetDrawLayer("ARTWORK",level)
        row.level=level
    end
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
    setDepth(flight,layer.class)
    applyTint(flight,layer.tint)
    flight.texture:ClearAllPoints()
    if book then
        -- Each cell already contains the translated and rotated fragment.
        flight.texture:SetPoint(layer.point, frame, layer.relativePoint,
            (layer.x + book.offsetX) * sx, (layer.y + book.offsetY) * sy)
        flight.texture:SetSize(book.width * sx, book.height * sy)
        setGrid(flight.move,book)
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

function A.newProfilePlayback(key)
    return setmetatable({pool={}, classes={},gustSalt=targetSalt(key or "")}, Playback)
end

-- Only continuous surface frost competes with the banks. Leave glass,
-- icicles and split poses intact. Pigment changes only at a snow stage.
local function blanket(self,mass)
    if not self.underSnow or mass==self.blanket then return end
    self.blanket=mass
    for _,row in ipairs(self.underSnow) do
        local opacity=1-row.attenuation*mass
        row.underlay=opacity
        if row.shown and (row.opacity or 1)~=opacity then
            row.texture:SetAlpha(opacity)
            row.opacity=opacity
        end
    end
end

function Playback:hide()
    blanket(self,0)
    for _, row in ipairs(self.pool) do stopFlight(row.flight); hide(row) end
end

function Playback:clearClass(class)
    if class=="snow" then blanket(self,0) end
    local layers = self.classes[class]
    if layers then
        for _, row in ipairs(layers) do stopFlight(row.flight); hide(row) end
    end
end

-- A short contact uses the same box, clock and texture as the long one.
-- Swap the prevalidated phase lists only on a native layout change.
function Playback:setClassMode(class,mode)
    for _,row in ipairs(self.classes[class]) do
        if row.compact then
            local bank=mode=="compact" and row.compact or row.regular
            row.phases,row.thaw=bank.phases,bank.thaw
        end
    end
end

local function overlayAlpha(host)
    -- Caps and XP inherit opacity through their containers. The detached
    -- panel already inherits UIParent's contribution, so apply it only once.
    if host:GetParent()~=UIParent and host.GetEffectiveAlpha and UIParent.GetEffectiveAlpha then
        local root=UIParent:GetEffectiveAlpha()
        local inherited=host:GetEffectiveAlpha()
        if positive(root) and A.finite(inherited) then return math.min(1,inherited/root) end
    end
    return host:GetAlpha()
end

function Playback:syncBarAlpha()
    local ok,alpha=pcall(overlayAlpha,self.frameParent)
    if ok and A.finite(alpha) and self.frame:GetAlpha()~=alpha then self.frame:SetAlpha(alpha) end
end

-- A Blizzard action bar is a ResizeLayoutFrame. Its layout enumerates all
-- children, even ones marked ignoreInLayout. Keep our panel out of that
-- hierarchy and copy the host's rendering context only on layout changes.
function Playback:syncBarFrame()
    local frame,parent=self.frame,self.frameParent
    local scale,base=parent:GetEffectiveScale(),UIParent:GetEffectiveScale()
    if positive(scale) and positive(base) and scale~=frame:GetEffectiveScale() then frame:SetScale(scale/base) end
    -- Native tabs live on MEDIUM or in the LOW dock above level zero.
    -- The weather is a mouse-transparent sibling, never a tab child.
    local strata=self.chatHeader and "LOW" or parent:GetFrameStrata()
    if readable(strata) and type(strata)=="string" and strata~=frame:GetFrameStrata() then frame:SetFrameStrata(strata) end
    local level=parent:GetFrameLevel()
    if A.finite(level) then
        -- The button container and its buttons sit above the stock rim.
        level=self.chatHeader and 0 or level+(self.buttonFaces and 4 or self.atContainerLevel and 0 or 1)
        if level~=frame:GetFrameLevel() then frame:SetFrameLevel(level) end
    end
    self:syncBarAlpha()
end

local function bindFrame(self, parent, anchor, width, height, side, profile)
    local frame = self.frame
    local detached=(A.nativeBarHosts and A.nativeBarHosts[parent]) or (profile.chatExterior and profile.detached)
    local owner=detached and UIParent or parent
    if not frame then
        frame = CreateFrame("Frame", nil, owner)
        if not detached then frame.ignoreInLayout = true end
        frame:EnableMouse(false)
        frame:EnableMouseWheel(false)
        if A.ownedFrames then A.ownedFrames[frame] = true end
        frame:SetScript("OnHide", function()
            self.hidden=true
            for _, row in ipairs(self.pool) do
                stopFlight(row.flight)
                if row.loop and row.repeatMode=="NONE" then hide(row)
                elseif row.loop then stopRepeat(row) end
            end
        end)
        frame:SetScript("OnShow", function()
            self.hidden=false
            for _, row in ipairs(self.pool) do
                if row.loop and row.shown then startRepeat(row) end
            end
        end)
        self.frame = frame
    elseif self.owner ~= owner then
        frame:SetParent(owner)
        if self.detached and not detached then
            frame:SetScale(1)
            frame:SetAlpha(1)
            frame:SetFrameStrata("PARENT")
            frame.ignoreInLayout=true
        end
    end
    self.owner,self.detached=owner,detached
    self.frameParent=parent
    self.chatHeader=profile.chatHeader
    self.buttonFaces=profile.buttonFaces
    if detached then
        self.atContainerLevel=profile.atContainerLevel
        self:syncBarFrame()
    end
    local visible=frame:IsVisible()
    self.hidden=not readable(visible) or not visible
    if self.frameAnchor ~= anchor or self.side ~= side then
        frame:ClearAllPoints()
        if side then frame:SetPoint(side, anchor, side, 0, 0)
        else frame:SetAllPoints(anchor) end
    end
    if side and (self.side ~= side or self.width ~= width or self.height ~= height) then
        frame:SetSize(width, height)
    end
    self.side = side
    self.frameAnchor = anchor
end

-- One scale read per layout, never during playback. Global UI scaling is
-- common to every anchor and cancels out.
function A.profileSnowScale(parent)
    if parent and parent.GetEffectiveScale and UIParent and UIParent.GetEffectiveScale then
        local scale,base=parent:GetEffectiveScale(),UIParent:GetEffectiveScale()
        if positive(scale) and positive(base) then return scale/base end
    end
    return 1
end

-- Atlas measurements are already resolved into the parent's layout units by the adapter.
function Playback:bind(parent, anchor, profile, width, height, side, tier, variant, blocked, scale)
    if not readable(profile) then profile = nil end
    tier = tier or 3
    if self.profile and (not scale or self.snowScale==scale) and self.tier==tier and self.variant==(variant or 0) and self.profile == profile and self.frameParent == parent and self.frameAnchor == anchor
        and self.width == width and self.height == height and self.side == side and self.blocked==blocked then return true end
    if self.profile then
        for i = 1, self.used do
            local row = self.pool[i]
            stopFlight(row.flight)
            hide(row)
            if row.loop and (row.loop.gust or row.loop.water) then
                row.repeatGroup:SetScript("OnLoop",nil)
                row.gustSeed,row.gustIndex,row.gustDraw=nil,nil,nil
                row.waterSeed,row.waterDraw,row.waterRate,row.rest=nil,nil,nil,nil
            end
            row.phases, row.thaw, row.compact, row.regular = nil, nil, nil, nil
        end
        self.classes, self.profile, self.blocked = {}, nil, nil
        self.underSnow,self.blanket=nil,nil
    end
    if not parent or not anchor or type(profile) ~= "table"
        or not positive(profile.width) or not positive(profile.height) or not positive(width) or not positive(height)
        or (side ~= nil and side ~= "LEFT" and side ~= "RIGHT")
        or (InCombatLockdown and InCombatLockdown()) then return false end

    if variant==nil then variant=A.profileVariant(profile, "", 1) end
    if variant==nil then return false end
    self.tier,self.variant,self.blocked=tier,variant,blocked
    self.snowScale=nil
    local sx, sy = width / profile.width, height / profile.height
    local snowCovers,staticSnow={},{}
    self.snowCovers,self.activeCover=nil,nil
    self.coverSeed=nil
    local used = 0
    local function prepare(layers)
        for _, layer in ipairs(layers) do
            if validLayer(layer) and tier >= (layer.minEffect or 1) and insideFreeHalf(layer, profile.width, side, layer.fall) then
                if used == 0 then bindFrame(self, parent, anchor, width, height, side, profile) end
                used = used + 1
                local row = self.pool[used]
                if not row then
                    local texture = self.frame:CreateTexture(nil, "ARTWORK")
                    texture:Hide()
                    row = {texture=texture}
                    self.pool[used] = row
                end
                local texture = row.texture
                setDepth(row,layer.class)
                applyTint(row,layer.tint)
                local crop=self.detached and layer.crop
                if crop then
                    texture:SetTexCoord(crop[1],crop[2],crop[3],crop[4])
                elseif row.cropped then
                    texture:SetTexCoord(0,1,0,1)
                end
                row.cropped=not not crop
                texture:ClearAllPoints()
                texture:SetPoint(layer.point, self.frame, layer.relativePoint, layer.x * sx, layer.y * sy)
                texture:SetSize(layer.width * sx, layer.height * sy)
                -- A profile without separate thaw art recedes through the same painted phases.
                row.phases, row.thaw = layer.phases, layer.phases
                if not readable(layer.thaw) then row.thaw = nil
                elseif layer.thaw ~= nil then row.thaw = validSequence(layer.thaw) and layer.thaw end
                local compact=layer.compact
                if readable(compact) and type(compact)=="table" and layer.class=="icefringe"
                    and validSequence(compact.phases) and validSequence(compact.thaw)
                    and #compact.phases==#row.phases and #compact.thaw==#row.phases then
                    row.compact,row.regular=compact,layer
                    if blocked and blocked[layer.class]=="compact" then
                        row.phases,row.thaw=compact.phases,compact.thaw
                    end
                end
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
                row.underlay,row.attenuation=nil,nil
                if not flight and not layer.glass and (layer.class=="ice" or layer.class=="glaze") then
                    row.attenuation=layer.class=="ice" and .68 or .56
                    self.underSnow=self.underSnow or {}
                    self.underSnow[#self.underSnow+1]=row
                end
                row.canFall=flight~=nil
                if flight then prepareFlight(self.frame,row,layer,sx,sy,flight) end
                -- Older palette packages mark these alternatives with snowCycle.
                if layer.snowCover or layer.snowCycle then
                    local primary=snowCovers[#snowCovers]
                    if layer.extendCover and primary then
                        -- Both ledges of a stepped grid share one motif draw.
                        primary.single[#primary.single+1]=row
                        row.single=nil
                    else
                        snowCovers[#snowCovers+1]=row
                        row.single={row}
                    end
                elseif layer.class=="snow" then
                    staticSnow[#staticSnow+1]=row
                end
                row.loop=layer.loop
                if row.loop then
                    row.owner=self
                    if row.loop.gust then row.gustSalt=A.hash(self.gustSalt,used) end
                    if row.loop.water then row.waterSalt=A.hash(self.gustSalt,used) end
                    if row.loop.once and row.opacity and row.opacity~=1 then
                        row.texture:SetAlpha(1)
                        row.opacity=1
                    end
                    if row.loop.fallHeight and not self.snowScale then
                        self.snowScale=scale or A.profileSnowScale(parent)
                    end
                    prepareRepeat(row,layer,layer.height*sy,self.snowScale)
                end
                row.frameSeconds = layer.frameSeconds
                if not row.ready then row.path = nil end
                local subscribers = self.classes[layer.class]
                if not subscribers then subscribers = {}; self.classes[layer.class] = subscribers end
                if layer.class=="rainfilm" and row.loop then subscribers.flow=true end
                subscribers[#subscribers + 1] = row
            end
        end
    end
    if profile.layers then prepare(profile.layers) end
    if variant>0 then prepare(profile.variants[variant]) end
    if tier==3 and array(profile.immersive) then prepare(profile.immersive) end
    if used == 0 then return false end
    -- Unit resources are on ContentMain, one level above the container.
    -- Restore the original depth when this pooled panel leaves Immersive.
    if not self.detached and (profile.atContainerLevel or profile.unitFace or self.atContainerLevel or self.unitFace) then
        local level=parent:GetFrameLevel()
        self.unitFace=tier==3 and profile.unitFace
        if A.finite(level) then self.frame:SetFrameLevel(level+(self.unitFace and 2 or profile.atContainerLevel and 0 or 1)) end
        self.atContainerLevel=profile.atContainerLevel
    end
    if #snowCovers>0 then
        self.snowCovers,self.staticSnow=snowCovers,staticSnow
    end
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
local function paintRows(self, layers, amount, motionClock, isThaw, triggered, fade, tickSeconds, broken, breakAmount, repair)
    if layers[1] and layers[1].loop and layers[1].loop.once then
        for _,row in ipairs(layers) do
            if amount<=0 then hide(row)
            elseif triggered and not self.hidden and flightRate>0 and not row.shown then
                paintPhase(row,row.phases[1])
            end
        end
        if amount<=0 then return false,-math.huge,0 end
        return false,0,1
    end
    if triggered and not self.hidden and flightRate>0 then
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
    if fade or layers.flow then
        local index=math.ceil(amount*32)
        opacity=index/32
        lower,upper=(index-1)/32,opacity
    end
    for _, row in ipairs(layers) do
        -- Native water loops recede by opacity. Flat ledges in the same
        -- class already dry through their painted phases.
        local alpha=row.underlay or ((fade or row.loop) and opacity or 1)
        if alpha~=(row.opacity or 1) then
            if not row.rest then row.texture:SetAlpha(alpha) end
            row.opacity=alpha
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
            if not broken then row.selectedSplit,row.restoreSplit = nil,true end
        end
        local selected = row.stageSplits and row.selectedSplit
        if broken and selected then paths = selected.after
        elseif broken and row.split and not row.stageSplits then paths = row.split.after
        elseif isThaw then paths = row.thaw end
        if broken and repair and (selected or not row.stageSplits) and row.split and row.split.rebuild and row.split.rebuild[repair] then
            basePose(row,row.split.rebuild[repair])
        elseif not paths then
            basePose(row,nil)
        elseif row.loop and row.loop.gust then
            if not row.shown then paintPhase(row,nextGust(row)) end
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
            -- A density bank uses the same fixed grid and duration for
            -- every path. Swap the sheet at a threshold, never the clock.
            local count = #paths
            local index = math.ceil(amount * count)
            lower = math.max(lower, (index - 1) / count)
            upper = math.min(upper, index / count)
            basePose(row, paths[index])
        end
    end
    return moving, lower, upper
end

local function hideCover(cover)
    for _,row in ipairs(cover.single) do
        stopFlight(row.flight)
        hide(row)
    end
end

-- The deposit owns its motif until the weather clears the last snow.
local function activeSnowCover(self, seed)
    if self.coverSeed~=seed then
        local previous=self.activeCover
        if previous then hideCover(previous) end
        local covers=self.snowCovers
        -- Related surfaces may share a separate stream. Merely adding to
        -- salt 703 correlates the motif with the live release roll (706).
        local salt=self.profile.snowCoverSalt
        local draw=readable(salt) and integer(salt) and A.hash(seed,salt) or seed
        local row=covers[1+math.floor(#covers*A.unit(draw,703))]
        self.activeCover,self.coverSeed=row,seed
        self.coverCanRelease=A.unit(seed,706)<.5
        row.selectedSplit,row.restoreSplit=nil,row.stageSplits~=nil
    end
    return self.activeCover
end

function Playback:setClass(class, amount, clock, thaw, fracture, fade, tick, broken, breakAmount, state, repair)
    local layers=self.classes[class]
    if not layers then return false,-math.huge,1 end
    if class=="snowdrift" then self.gustSeed=state and state.seed or 1 end
    if class=="runoff" or class=="rain" or class=="rainfilm" or class=="storm" then
        self.waterSeed=state and state.seed or 1
    end
    if class=="snow" and self.underSnow then
        local paths=layers[1].phases
        if thaw then paths=layers[1].thaw end
        local phases=paths and #paths or 0
        blanket(self,phases>0 and positive(amount) and math.ceil(math.min(1,amount)*phases)/phases or 0)
    end
    if not self.snowCovers or class~="snow" then
        return paintRows(self,layers,amount,clock,thaw,fracture,fade,tick,broken,breakAmount,repair)
    end
    local moving,lower,upper=paintRows(self,self.staticSnow,amount,clock,thaw,fracture,fade,tick,broken,breakAmount)
    if not positive(amount) then
        if self.activeCover then
            hideCover(self.activeCover)
            self.activeCover,self.coverSeed=nil,nil
        end
        return moving,lower,upper
    end
    local seed=state and (state.coverSeed or state.seed) or 1
    local row=activeSnowCover(self,seed)
    local eligible=broken and row.stageSplits and breakAmount
        and (self.coverCanRelease or A.runtime and A.runtime.mode=="test")
    -- On a warm turn, keep the exact visible landing pose until mass crosses
    -- the first threshold. Partial covers must not jump to a different mask.
    if thaw and row.shown and row.thaw and #row.thaw==#row.phases
        and row.path==row.phases[math.ceil(amount*#row.phases)] then thaw=false end
    local rowMoving,lo,hi=paintRows(self,row.single,amount,clock,thaw,
        fracture and eligible,fade,tick,eligible,breakAmount,repair)
    return moving or rowMoving,math.max(lower,lo),math.min(upper,hi)
end
