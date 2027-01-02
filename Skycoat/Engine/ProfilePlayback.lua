local _, A = ...
local textures=A.profileTextures
local motion=A.profileMotion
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

-- Only explicit presets are saved. Zero in Settings means inheritance,
-- including on a bar whose group currently follows the global preset.
local function preset(value)
    if value==1 or value==2 or value==3 then return value end
end

function A.surfaceProfile(key)
    local overrides=type(SkycoatDB)=="table" and SkycoatDB.surfaceProfiles
    return type(overrides)=="table" and preset(overrides[key]) or 0
end

function A.actionBarProfile()
    return type(SkycoatDB)=="table" and preset(SkycoatDB.actionBarProfile) or 0
end

function A.profileEffectTier(key)
    if key then
        local level=A.surfaceProfile(key)
        if level>0 then return level,"frame" end
        if A.moduleSettingKey(key)=="actionbar" then
            level=A.actionBarProfile()
            if level>0 then return level,"action bars" end
        end
    end
    return type(SkycoatDB)=="table" and preset(SkycoatDB.effekt) or 2,"global"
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
        local settings=SkycoatDB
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

local function normalized(value)
    return A.finite(value) and value>=0 and value<=1
end

local function validTint(tint)
    return readable(tint) and (tint==nil or type(tint)=="table"
        and normalized(tint[1]) and normalized(tint[2]) and normalized(tint[3]))
end

local function applyTint(row,tint)
    if tint then row.texture:SetVertexColor(tint[1],tint[2],tint[3])
    elseif row.tinted then row.texture:SetVertexColor(1,1,1) end
    row.tinted=tint~=nil
end

local function validBanks(layer)
    local banks=layer.motionVariants
    if not readable(banks) then return false end
    if banks==nil or banks==false then return true end
    local loop=layer.loop
    if not loop or loop.once or loop.gust or layer.class=="lightning" or type(banks)~="table" then return false end
    local count
    local function check(paths)
        if not paths then return true end
        for _,asset in ipairs(paths) do
            local bank=banks[asset]
            if not validSequence(bank) or bank[1]~=asset or #bank<3 or count and #bank~=count then return false end
            count=#bank
            for i=2,count do
                for j=1,i-1 do if bank[i]==bank[j] then return false end end
            end
        end
        return true
    end
    return check(layer.phases) and check(layer.thaw)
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
            and readable(layer.loop.support) and readable(layer.loop.gust)
            and (layer.loop.support==nil or layer.loop.support=="sand" and layer.class=="sandstorm"
                and (layer.loop.byAmount==true or layer.loop.gust==true))
            and readable(layer.loop.fallHeight) and (layer.loop.fallHeight==nil
                or layer.class=="snowfall" and positive(layer.loop.fallHeight))
            and readable(layer.loop.once) and (layer.loop.once==nil or layer.loop.once==true and layer.loop.byAmount==nil)
            and readable(layer.loop.water) and (layer.loop.water==nil or layer.loop.water==true
                and (layer.class=="runoff" or layer.class=="rainfilm" or layer.class=="rain" or layer.class=="storm")
                and layer.loop.once==nil)
            and readable(layer.loop.pulse) and (layer.loop.pulse==nil or layer.loop.pulse==true
                and layer.loop.water and layer.class=="runoff" and layer.loop.byAmount==nil)
            and (layer.loop.gust==true and (layer.class=="snowdrift" or layer.loop.support=="sand"
                    or readable(layer.motion) and type(layer.motion)=="table" and readable(layer.motion.mode)
                    and layer.motion.mode=="intermittent")
                    and #layer.phases>=3
                    and layer.loop.once==nil and layer.loop.byAmount==nil
                or layer.loop.gust==nil and (layer.loop.byAmount==true or layer.loop.byAmount==nil and #layer.phases==1))
            and layer.frameSeconds==nil
            -- Gravity-bound side lanes and detached grains always fall down.
            and readable(layer.loop.reverseWest) and (layer.loop.reverseWest==nil
                or layer.loop.reverseWest==true and layer.class=="sandstorm" and layer.loop.byAmount==true
                    and layer.loop.support==nil and layer.loop.frames>1)
            and layer.fall==nil and readable(layer.fracture) and layer.fracture==nil
            -- A sand gust can use an alternate density bank on bare rims.
            -- Both sets share the exact same native grid and playback clock.
            and readable(layer.thaw) and (layer.thaw==nil or layer.class=="sandstorm"
                and layer.loop.byAmount==true and validSequence(layer.thaw) and #layer.thaw==#layer.phases))
        and motion.valid(layer) and validBanks(layer)
end
A.validWeatherLayer = validLayer

-- Native repeats never subscribe to the Lua frame clock. Only visible
-- animations take part in rate changes. A paused first paint shows cell 1.
local flights, repeats = {}, {}
local flightRate = 1
local paintPhase,advanceLoop

local function setGrid(animation, book)
    animation:SetFlipBookRows(book.rows)
    animation:SetFlipBookColumns(book.columns)
    animation:SetFlipBookFrames(book.frames)
end

local function stopEnvelope(row)
    if row.fading then
        row.fading=nil
        row.envelope:Stop()
        row.texture:SetAlpha(row.opacity or 1)
    end
end

local function prepareRepeat(row, layer, height, scale)
    local loop=layer.loop
    -- Multi-sheet books sample the same native clock on both regions.
    -- Density changes must preserve phase, water jitter and gust cadence.
    if row.mix then
        local mix=row.mix
        if not mix.clock then
            mix.clock=(row.clip or mix.owner.frame):CreateAnimationGroup()
            mix.clock:SetLooping("REPEAT")
            mix.books={}
            for i,texture in ipairs({row.texture,mix.texture}) do
                local book=mix.clock:CreateAnimation("FlipBook")
                book:SetTarget(texture)
                book:SetOrder(1)
                mix.books[i]=book
            end
        end
        mix.savedGroup,mix.savedBook,mix.savedMode=row.repeatGroup,row.book,row.repeatMode
        row.repeatGroup,row.book,row.repeatMode=mix.clock,mix.books[1],"REPEAT"
    elseif not row.repeatGroup then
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
                if not repeats[row] then return end
                repeats[row]=nil
                row.texture:Hide()
                row.shown=false
                row.missedPulse=not row.loop.once
            end)
        elseif row.repeatMode then
            row.repeatGroup:SetScript("OnFinished",nil)
        end
        row.repeatMode=mode
    end
    row.reverse=nil
    if row.motion then
        local binding=row.motion
        row.repeatGroup:SetScript("OnLoop",function()
            if binding==row.motion and repeats[row] and row.shown and flightRate>0 then
                -- The initial reverse offset crosses a seam after cell zero.
                -- That single cell must not consume a ProfileMotion draw.
                if row.leadWrap then row.leadWrap=nil; return end
                advanceLoop(row)
            end
        end)
        -- Single-sheet gusts need only an alpha animation. The paired
        -- density books already own one through the residency buffer.
        if row.motion.burst and not row.mix and row.guarded and not row.envelope then
            local envelope=(row.clip or row.owner.frame):CreateAnimationGroup()
            local fade=envelope:CreateAnimation("Alpha")
            fade:SetTarget(row.texture)
            fade:SetOrder(1)
            row.envelope,row.fade=envelope,fade
            envelope:SetScript("OnFinished",function()
                if row.fading then
                    row.fading=nil
                    row.texture:SetAlpha(row.opacity or 1)
                end
            end)
        end
    end
    setGrid(row.book,loop)
    local duration=loop.seconds
    if loop.fallHeight then duration=duration*height*scale/loop.fallHeight end
    row.book:SetDuration(duration)
    if row.mix then
        local back=row.mix.books[2]
        setGrid(back,loop)
        back:SetDuration(duration)
    end
end

-- A paused first paint has no running FlipBook to crop either target.
local function setBookWindow(row,right,bottom)
    row.texture:SetTexCoord(0,right,0,bottom)
    if row.mix then row.mix.texture:SetTexCoord(0,right,0,bottom) end
end

local function playBook(row,rate)
    local group=row.repeatGroup
    if row.reverse then
        -- West[i] = East[-i mod N]. Enter just inside cell 0, then wrap
        -- to N-1. Set the offset at unit speed even on a reused clock.
        local loop=row.loop
        group:SetAnimationSpeedMultiplier(1)
        row.leadWrap=true
        -- Leave a tiny margin inside the cell for native float rounding.
        group:Play(true,loop.seconds*(1-.99999/loop.frames))
        group:SetAnimationSpeedMultiplier(rate)
    else
        group:SetAnimationSpeedMultiplier(rate)
        group:Play()
    end
end

local function setDirection(row,reverse)
    if row.reverse==reverse then return end
    row.reverse=reverse
    if repeats[row] and flightRate>0 then
        -- As in Blizzard's spellbook, turn the running group in place.
        -- Never reseek on a turn or restart the independent alpha blend.
        row.leadWrap=nil
        row.repeatGroup:Play(reverse)
    end
end

local function repeatRate(row,rate)
    return rate*(row.motion and row.motion.rate or 1)*(row.flakePace or 1)
end

local function startRepeat(row)
    if repeats[row] then return end
    repeats[row]=true
    if flightRate==0 then
        setBookWindow(row,1/row.loop.columns,1/row.loop.rows)
        row.firstCell=true
    else
        playBook(row,repeatRate(row,flightRate))
    end
end

local function stopRepeat(row)
    if not repeats[row] then return end
    repeats[row]=nil
    if not row.firstCell then row.repeatGroup:Stop() end
    stopEnvelope(row)
    row.firstCell,row.leadWrap=nil,nil
    setBookWindow(row,1,1)
end

-- A pending pose can be one sheet, a dry/wet pair, or a fracture
-- with its detached fragment. Publish only a complete pose.
local blending = {}
local presentMaterial, releaseFlight, commitSand
local materialLoad={}

function materialLoad.ready(row)
    if row.dune then
        local nextPose=row.dune
        return nextPose.texture:IsObjectLoaded()
            and (not nextPose.wet or nextPose.wash.texture:IsObjectLoaded())
    end
    return row.mix.texture:IsObjectLoaded()
        and (not row.flight or not row.flight.pending or row.flight.texture:IsObjectLoaded())
end

local function discardLoad(row)
    textures.cancel(row)
    if row.dune then
        local nextPose=row.dune
        nextPose.texture:Hide()
        nextPose.wash.texture:Hide()
        nextPose.path,nextPose.wet=nil,nil
        return
    end
    row.mix.texture:Hide()
    row.mix.staged,row.mix.event=nil,nil
    if not row.shown then row.mix.target=nil end
    if row.flight and row.flight.pending then
        -- A failed split must not publish the rest alone or retry it via follow.
        row.holding,row.follow,row.selectedSplit=false,nil,nil
        releaseFlight(row.flight)
    end
end

materialLoad.expired=discardLoad
function materialLoad.publish(row)
    if row.dune then commitSand(row) else presentMaterial(row) end
end

-- Gusts have transparent first/last cells. Prepare one sheet ahead but
-- publish only on a native loop boundary. A late sheet costs one gust.
local function stageGust(row,retry)
    local mix=row.mix
    local asset=motion.gust(row,retry)
    mix.retry=nil
    mix.staged=textures.stage(mix.texture,asset) and asset or nil
end

function materialLoad.failedPath(row)
    if row.dune then
        local d=row.dune
        return d.texture:IsObjectLoaded() and d.wet or d.path
    end
    if row.flight and row.flight.pending and not row.flight.texture:IsObjectLoaded() then
        return row.flight.path
    end
    return row.mix.staged
end

-- A first gust has no running loop to choose an alternative at the seam.
function materialLoad.retry(row)
    if row.flight and row.flight.pending then return false end
    if row.shown or not row.mix or not row.loop or not row.loop.gust then return true end
    stageGust(row,true)
    row.mix.target=row.mix.staged
    return row.mix.staged~=nil
end

local function finishMaterial(row)
    local mix=row.mix
    blending[row]=nil
    mix.texture:Hide()
    mix.overlap=nil
    mix.alpha=mix.finish
    row.texture:SetAlpha(mix.alpha)
    if mix.alpha==0 and not row.loop then
        row.texture:Hide()
        row.shown=false
    end
    -- Coalesce rapid simulation steps, including a change of direction.
    -- There is never a backlog of obsolete poses to play.
    if mix.target~=(row.shown and row.path or nil) or row.shown and mix.alpha~=(row.opacity or 1) then
        presentMaterial(row)
    elseif row.shown and row.loop and row.loop.gust and not row.motion.leading then
        motion.publish(row.motion)
        stageGust(row)
    end
end

local function cancelMaterial(row)
    local mix=row.mix
    textures.cancel(row)
    if blending[row] then
        blending[row]=nil
        mix.group:Stop()
    end
    mix.texture:Hide()
    mix.overlap,mix.target,mix.staged,mix.event=nil,nil,nil,nil
    mix.alpha=row.opacity or 1
    row.texture:SetAlpha(mix.alpha)
end

local function ramp(anim,from,to,curve,seconds)
    anim:SetFromAlpha(from)
    anim:SetToAlpha(to)
    anim:SetSmoothing(curve)
    anim:SetDuration(seconds)
end

presentMaterial=function(row)
    if blending[row] then return end
    local mix=row.mix
    local asset,event=mix.target,mix.event
    local split=row.flight and row.flight.pending
    local replace=asset and (split or not row.shown or asset~=row.path)
    local start=row.shown and mix.alpha or 0
    local finish=asset and (row.opacity or 1) or 0
    if not replace then
        if row.loadChecks then discardLoad(row) end
        if asset then motion.present(row.motion,asset) end
        if start==finish then mix.event=nil; return end
        -- Only slow mist eases between opacity samples. Other moving layers
        -- change strength immediately and reserve fades for sheet switches.
        if row.loop and not event and not mix.opacitySeconds then
            mix.alpha=finish
            row.texture:SetAlpha(finish)
            return
        end
    else
        if asset~=mix.staged then
            textures.cancel(row)
            mix.staged=nil
            if not textures.stage(mix.texture,asset) then return discardLoad(row) end
            mix.staged=asset
            if textures.wait(row,materialLoad) then return end
        elseif row.loadChecks then return end
        -- Swap roles, not files. The ready pixels stay on their own region.
        row.texture,mix.texture=mix.texture,row.texture
        mix.front,mix.back=mix.back,mix.front
        row.path,row.ready,row.shown,mix.staged=asset,true,true,nil
        motion.present(row.motion,asset)
        if row.loop and not mix.owner.hidden then startRepeat(row) end
    end
    mix.finish,mix.event=finish,nil
    if split then
        -- The zero-offset fragment and the rest replace the intact layer
        -- together. Fading either half would reveal a hole at the break.
        local flight=row.flight
        flight.pending=nil
        finishMaterial(row)
        if flightRate==0 or mix.owner.hidden then return releaseFlight(flight) end
        flight.texture:SetAlpha(1)
        flight.group:SetAnimationSpeedMultiplier(flightRate)
        flight.group:Play()
        return
    elseif mix.seconds==0 or flightRate==0 or mix.owner.hidden or (row.loop and start==0 and not event) then
        finishMaterial(row)
        return
    end
    -- Two half-transparent copies of opaque snow leave a 25% hole at
    -- mid-fade. Bring in the new crest early and release the old one late.
    -- Thin translucent films need a linear mix instead.
    local overlap=replace and start>0
    local dense=overlap and mix.dense
    local seconds=not replace and not event and mix.opacitySeconds or mix.seconds
    ramp(mix.front,replace and 0 or start,finish,dense and "OUT" or overlap and "NONE" or "IN_OUT",seconds)
    ramp(mix.back,overlap and start or 0,0,dense and "IN" or "NONE",seconds)
    mix.overlap=overlap
    blending[row]=true
    -- This is a short display transition, not the particle clock. Even a
    -- 1% motion setting must not hold back the simulated mass for 52 s.
    mix.group:Play()
end

local function requestMaterial(row,asset,event)
    -- An authored cell can outlast the Lua frame that requested it.
    -- Let that cell finish loading, then sample the clock again next tick.
    if asset and row.frameSeconds and row.loadChecks then return end
    local mix=row.mix
    -- Keep event fades through asynchronous loads and queued transitions.
    mix.event=event or (asset==mix.target and mix.event)
    mix.target=asset
    presentMaterial(row)
end

local function advanceGust(row)
    local mix=row.mix
    if mix.staged and mix.texture:IsObjectLoaded() then
        requestMaterial(row,mix.staged)
        return true
    elseif mix.staged and not mix.retry then
        mix.retry=true
    else
        stageGust(row,true)
    end
end

-- No per-frame random draws. A single native wrap advances this lane,
-- regardless of how often the weather driver samples or updates opacity.
advanceLoop=function(row)
    local m=row.motion
    local leading=m.leading
    local old=row.opacity or 1
    motion.advance(row)
    row.repeatGroup:SetAnimationSpeedMultiplier(repeatRate(row,flightRate))
    if m.rateOnly then return end
    row.opacity=m.strength*m.gain
    if row.loop.gust then
        -- Gusts and spills have transparent end cells and a prefetched next motif.
        if leading and m.rest then
            -- The supporting bank may still be loading. Keep the first
            -- motif reserved until its first actually visible pass.
            m.leading=true
        elseif leading then
            -- The initial sheet has not had a visible pass yet.
            motion.publish(m)
            if row.mix then stageGust(row) end
        elseif not m.rest then
            if not row.mix then
                paintPhase(row,motion.gust(row))
            elseif not advanceGust(row) then
                -- Keep the previous sheet resident but never replay the same
                -- visible gust. Do not reroll the event when the file loads.
                m.gain,m.rest,row.opacity=0,true,0
            end
        end
        if row.mix then row.mix.alpha=row.opacity end
        row.texture:SetAlpha(row.opacity)
    elseif m.variants and row.mix then
        local path=motion.asset(m,m.paths and m.paths[m.band] or m.bank[1])
        if not m.rest and not row.loadChecks and not blending[row] then
            path=motion.nextVariant(m)
        end
        requestMaterial(row,path,true)
    elseif m.support and row.mix then
        requestMaterial(row,m.paths and m.paths[m.band] or row.path,true)
    elseif row.mix and row.opacity~=old then
        -- A single authored book can still have a native opacity envelope.
        requestMaterial(row,row.mix.target or row.path,true)
    elseif row.opacity~=old then
        if row.envelope and m.burst then
            stopEnvelope(row)
            ramp(row.fade,old,row.opacity,"IN_OUT",.22)
            row.fading=true
            row.envelope:Play()
        else
            row.texture:SetAlpha(row.opacity)
        end
    end
    if m.support and m.paths and not row.mix then paintPhase(row,m.paths[m.band]) end
end

local function hide(row)
    if row.motion then
        row.motion.active=nil
        row.motion.pending=nil
    end
    if row.wash and row.wash.shown then hide(row.wash) end
    if row.mix and (row.shown or row.loadChecks) then
        cancelMaterial(row)
    elseif row.loadChecks then
        if row.dune then discardLoad(row)
        else textures.cancel(row); row.texture:Hide() end
    end
    row.loopPaths,row.missedPulse=nil,nil
    if row.shown then
        if row.loop then stopRepeat(row) end
        row.texture:Hide()
        row.shown = false
    end
end

-- A single sheet has no predecessor and needs no spare region. Only start
-- the native clock when cell one can be displayed. Time-bound flashes and
-- one-shot gusts skip a missed trigger instead of playing it late.
local singleLoad={}
function singleLoad.retry() return true end
function singleLoad.ready(row)
    return row.texture:IsObjectLoaded()
end
function singleLoad.expired(row)
    row.texture:Hide()
    row.path,row.ready=nil,nil
end
function singleLoad.publish(row)
    row.texture:SetAlpha(row.opacity or 1)
    row.texture:Show()
    row.shown=true
    if row.loop and not row.owner.hidden then startRepeat(row) end
end

local function assignPhase(row,path)
    if path~=row.path then
        row.ready=textures.assign(row.texture,path)
        row.path=path
    end
    return row.ready
end

-- Trigger windows can be shorter than a cold load. Ask for the sheet
-- during the quiet lead-in, with no timer or animation until the event.
function Playback:primeImpulse(class)
    for _,row in ipairs(self.classes[class]) do
        if not row.slotHidden and row.guarded and row.loop and row.repeatMode=="NONE" and not row.shown then
            assignPhase(row,row.phases[1])
        end
    end
end

paintPhase=function(row, path, event)
    if not assignPhase(row,path) then
        hide(row)
        return false
    end
    if not row.shown then
        if row.guarded then
            if row.loadChecks then return true end
            if event or row.loop and row.repeatMode=="NONE" then
                if row.missedPulse then return false end
                if not singleLoad.ready(row) then
                    if not event and not row.loop.once then row.missedPulse=true end
                    return false
                end
            elseif textures.wait(row,singleLoad) then
                row.texture:SetAlpha(0)
                row.texture:Show()
                return true
            end
        end
        singleLoad.publish(row)
    end
    return true
end

local function stopFlight(flight)
    if flight and flights[flight] then
        flight.group:Stop()
        releaseFlight(flight)
    end
end

-- Keep painting the latest model pose into the cache while the attached
-- rest is visible. The native completion callback publishes that pose once.
local function basePose(row, asset)
    if row.holding then
        -- A paused fragment can resume until the material moves on. After
        -- that it has no completion callback to release the old rest.
        local changed=row.follow~=asset
        row.follow=asset
        if changed and flightRate==0 then stopFlight(row.flight) end
    elseif not asset and row.loop then hide(row)
    elseif row.mix then requestMaterial(row,asset)
    elseif asset then return paintPhase(row,asset)
    else hide(row) end
end

releaseFlight=function(flight)
    flights[flight] = nil
    hide(flight)
    local row=flight.row
    if flight.pending then
        flight.pending=nil
        if not blending[row] then cancelMaterial(row) end
    end
    if row and row.holding then
        row.holding=false
        basePose(row,row.follow)
        row.follow=nil
    end
end

function A.stopProfileFlights()
    for flight in pairs(flights) do stopFlight(flight) end
end

local function applyRate(group,rate,reverse)
    if rate==0 then
        group:Pause()
    else
        group:SetAnimationSpeedMultiplier(rate)
        if flightRate==0 then
            if reverse~=nil then group:Play(reverse) else group:Play() end
        end
    end
end

function A.setProfileFlightRate(rate)
    if rate==flightRate then return end
    for flight in pairs(flights) do
        local row=flight.row
        if rate==0 and row.holding and not row.follow then
            stopFlight(flight)
        elseif not flight.pending then applyRate(flight.group,rate) end
    end
    for row in pairs(repeats) do
        if rate==0 then stopEnvelope(row) end
        local speed=repeatRate(row,rate)
        if row.firstCell then
            row.firstCell=nil
            setBookWindow(row,1,1)
            playBook(row,speed)
        else
            if row.leadWrap and not row.reverse then row.leadWrap=nil end
            applyRate(row.repeatGroup,speed,row.reverse)
        end
    end
    flightRate=rate
    if rate==0 then
        for row in pairs(blending) do
            row.mix.group:Stop()
            finishMaterial(row)
        end
    end
end

-- Class order is independent of pack registration and pool reuse. A
-- released fragment keeps its parent sublevel for an exact first cell.
local depth={rainfilm=-5,sand=-4,ice=-3,glaze=-2,icefringe=-1,icicle=-1,snow=0,freshSand=1,wind=1,
    snowdrift=2,snowfall=2,snowslide=2,icechips=2,icewind=2,sandstorm=2,rain=2,storm=2,runoff=2,meltwater=2,lightning=3}
-- Keep gusts in front of the complete unit, including its snowfall and
-- metal. Reserve the top three sublevels for both sides of any swap.
local unitGust={wind=7,icewind=6,snowdrift=5}
local function setDepth(row, class, unit)
    local overlay=unit and unitGust[class]
    local level=overlay or depth[class] or 0
    if row.level~=level and row.texture.SetDrawLayer then
        row.texture:SetDrawLayer(overlay and "OVERLAY" or "ARTWORK",level)
        row.level=level
    end
end
-- D02 and D03 are cumulative coverage masks. Crossfading two full masks
-- would briefly thin even the grains that did not change. Publish the entire
-- dry/wet pair in one callback, with both files resident on their own regions.
local function sandOpacity(row,alpha)
    if row.opacity~=alpha then
        row.texture:SetAlpha(alpha)
        row.opacity=alpha
    end
end

local function swapSand(row,spare,path)
    row.texture:Hide()
    row.texture,spare.texture=spare.texture,row.texture
    row.shown,row.path,row.ready,row.opacity=path~=nil,path,path~=nil,nil
end

commitSand=function(row)
    local nextPose=row.dune
    local wash=row.wash
    if nextPose.path then
        swapSand(row,nextPose,nextPose.path)
        -- Keep the two regions in creation order even across a dry phase.
        swapSand(wash,nextPose.wash,nextPose.wet)
        nextPose.path,nextPose.wet=nil,nil
    end
    sandOpacity(row,nextPose.alpha)
    if wash.shown then sandOpacity(wash,nextPose.top) end
end

local function requestSand(row,index,finish,opacity)
    local nextPose=row.dune
    local level=finish>=16 and "freshSand" or "sand"
    setDepth(row,level)
    setDepth(row.wash,level)
    setDepth(nextPose,level)
    setDepth(nextPose.wash,level)
    local mix=row.thaw~=row.phases and (finish%16)/8 or 0
    local path=(mix==1 and row.thaw or row.phases)[index]
    local wet=mix>0 and mix<1 and row.thaw[index] or nil
    nextPose.top=mix*opacity
    nextPose.alpha=wet and opacity*(1-mix)/(1-.75*nextPose.top) or opacity
    if row.loadChecks then
        if nextPose.path==path and nextPose.wet==wet then return end
        discardLoad(row)
    end
    if not row.shown or row.path~=path or (row.wash.shown and row.wash.path or nil)~=wet then
        nextPose.path,nextPose.wet=path,wet
        if not textures.stage(nextPose.texture,path) or (wet and not textures.stage(nextPose.wash.texture,wet)) then
            return discardLoad(row)
        end
        if textures.wait(row,materialLoad) then return end
    end
    commitSand(row)
end

local function prepareSand(self,row,layer,crop)
    if not row.guarded then return end
    local spare=row.duneBuffer
    if not spare then
        local function plane(original)
            local texture=(row.clip or self.frame):CreateTexture(nil,"ARTWORK")
            texture:Hide()
            texture:SetAllPoints(original)
            return {texture=texture,original=original}
        end
        spare=plane(row.texture)
        spare.wash=plane(row.wash.texture)
        row.duneBuffer=spare
    end
    row.dune=spare
    for _,plane in ipairs({spare,spare.wash}) do
        applyTint(plane,layer.tint)
        if crop then plane.texture:SetTexCoord(crop[1],crop[2],crop[3],crop[4])
        else plane.texture:SetTexCoord(0,1,0,1) end
    end
end

local function resetSand(row)
    local spare=row.dune
    if row.texture~=spare.original then row.texture,spare.texture=spare.texture,row.texture end
    if row.wash.texture~=spare.wash.original then
        row.wash.texture,spare.wash.texture=spare.wash.texture,row.wash.texture
    end
    row.texture:SetAlpha(1)
    row.dune,row.path,row.ready,row.opacity=nil,nil,nil,nil
    row.wash.path,row.wash.ready,row.wash.opacity=nil,nil,nil
end

-- Both regions keep the same crop, anchor and draw level.
local materialSeconds={snow=.52,snowlip=.52,ice=.42,glaze=.42,iceplate=.42,
    icefringe=.46,icicle=.4,rainfilm=.32}
local function prepareMaterial(self,row,layer,crop)
    if not row.guarded or row.dune then return end
    -- The shape of a layer selects buffering. Class names only tune the
    -- transition, so a new class cannot accidentally bypass residency.
    local loop=layer.loop
    local seconds=not loop and not layer.frameSeconds and materialSeconds[layer.class]
    if layer.motionVariants then seconds=.2 end
    if loop and loop.byAmount then seconds=.28 end
    if layer.motion and layer.motion.blendSeconds~=nil then seconds=layer.motion.blendSeconds end
    if not seconds and #layer.phases==1 and row.thaw==row.phases and not row.split
        and not row.compact and not (readable(layer.byCover) and type(layer.byCover)=="table") then return end
    local mix=row.buffer
    if not mix then
        local spare=(row.clip or self.frame):CreateTexture(nil,"ARTWORK")
        spare:Hide()
        spare:SetAllPoints(row.texture)
        mix={owner=self,original=row.texture,texture=spare}
        row.buffer=mix
    end
    if seconds and not mix.group then
        local group=(row.clip or self.frame):CreateAnimationGroup()
        local front,back=group:CreateAnimation("Alpha"),group:CreateAnimation("Alpha")
        front:SetTarget(row.texture)
        back:SetTarget(mix.texture)
        front:SetOrder(1)
        back:SetOrder(1)
        mix.group,mix.front,mix.back=group,front,back
        group:SetScript("OnFinished",function()
            if blending[row] then finishMaterial(row) end
        end)
    end
    row.mix=mix
    mix.dense=layer.class=="snow" or layer.class=="snowlip" or layer.class=="icicle" or layer.class=="icefringe"
    mix.seconds=seconds or 0
    mix.opacitySeconds=layer.class=="fog" and .18 or nil
    mix.alpha=0
    setDepth(mix,layer.class,self.unitWinds)
    applyTint(mix,layer.tint)
    if crop then mix.texture:SetTexCoord(crop[1],crop[2],crop[3],crop[4])
    elseif mix.cropped then mix.texture:SetTexCoord(0,1,0,1) end
    mix.cropped=not not crop
end

-- Repeat animations in a reused pool slot always target the original region.
local function resetMaterial(row)
    local mix=row.mix
    if row.loop then
        row.repeatGroup,row.book,row.repeatMode=mix.savedGroup,mix.savedBook,mix.savedMode
        mix.texture:SetTexCoord(0,1,0,1)
        row.texture:SetTexCoord(0,1,0,1)
    end
    if row.texture~=mix.original then
        row.texture,mix.texture=mix.texture,row.texture
        mix.front,mix.back=mix.back,mix.front
    end
    mix.target,mix.staged,mix.retry,mix.event=nil,nil,nil,nil
    row.texture:SetAlpha(1)
    row.mix,row.path,row.ready,row.opacity=nil,nil,nil,nil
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
    flight.guarded=row.guarded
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
    return setmetatable({pool={}, classes={},motionSalt=targetSalt(key or ""),
        unitWinds=key=="player" or key=="target"}, Playback)
end

-- Read the native clock state without advancing the seeded motion stream.
function A.playbackState(row)
    if row.loadChecks then return "LOADING" end
    if row.flight and row.flight.shown and not row.flight.pending then return "IN FLIGHT" end
    if not row.shown then return end
    if not row.loop then return "VISIBLE" end
    if not repeats[row] or flightRate==0 then return "PAUSED" end
    if row.motion and row.motion.rest then return "REST" end
    return "PLAYING"
end

function Playback:resetMotion()
    self.motionSeed,self.motionHistory=nil,nil
    for i=1,self.used or 0 do
        local m=self.pool[i].motion
        if m then m.seed,m.active,m.paths,m.cap=nil,nil,nil,nil end
    end
end

-- Only continuous surface frost competes with the banks. Leave glass,
-- icicles and split poses intact. Pigment changes only at a snow stage.
local function blanket(self,mass)
    if not self.underSnow or mass==self.blanket then return end
    self.blanket=mass
    for _,row in ipairs(self.underSnow) do
        row.underlay=1-row.attenuation*mass
        local opacity=row.underlay*(row.coverage or 1)
        if (row.shown or row.loadChecks) and (row.opacity or 1)~=opacity then
            row.opacity=opacity
            if row.mix then presentMaterial(row) else row.texture:SetAlpha(opacity) end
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
        return 0
    end
    return host:GetAlpha()
end

function Playback:syncBarAlpha()
    local ok,alpha=pcall(overlayAlpha,self.frameParent)
    if not ok or not A.finite(alpha) then alpha=0 end
    if self.frame:GetAlpha()~=alpha then self.frame:SetAlpha(alpha) end
    return alpha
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

-- The pool survives an adapter. Clear both the Lua references and the
-- native parent/anchor links, deferring only the latter during lockdown.
local pendingRelease = {}
local weakPoses = {__mode="kv"}
local function parkPanel(self)
    local frame=self.frame
    frame:Hide()
    frame:ClearAllPoints()
    frame:SetParent(UIParent)
    self.parked=true
end
function A.releaseIntegrationPanels()
    if InCombatLockdown and InCombatLockdown() then return end
    for view in pairs(pendingRelease) do
        pendingRelease[view]=nil
        parkPanel(view)
    end
end
local function releaseSurface(self)
    self.surface,self.frameParent,self.frameAnchor,self.owner,self.side=nil,nil,nil,nil,nil
    -- Preserve the contact history when the same live profile is rebound,
    -- without pinning a retired fitted profile and its foreign regions.
    if self.snowPoses then setmetatable(self.snowPoses,weakPoses) end
    if InCombatLockdown and InCombatLockdown() then pendingRelease[self]=true
    else parkPanel(self) end
end

local function bindFrame(self, parent, anchor, width, height, side, profile, surface)
    local frame = self.frame
    pendingRelease[self]=nil
    local detached=(A.nativeBarHosts and A.nativeBarHosts[parent]) or profile.detached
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
                if blending[row] then
                    row.mix.group:Stop()
                    finishMaterial(row)
                end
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
        if self.detached and not detached then
            -- Undo the native bar's explicit depth before reparenting so
            -- the panel inherits the new host's strata and frame level.
            frame:SetFixedFrameStrata(false)
            frame:SetFixedFrameLevel(false)
            frame:SetScale(1)
            frame:SetAlpha(1)
            frame.ignoreInLayout=true
        end
        frame:SetParent(owner)
    end
    self.owner,self.detached=owner,detached
    local previousSurface=self.surface
    self.surface=surface
    self.frameParent=parent
    self.chatHeader=profile.chatHeader
    self.buttonFaces=profile.buttonFaces
    if detached then
        self.atContainerLevel=profile.atContainerLevel
        self:syncBarFrame()
    end
    local inset=surface and surface.anchors
    -- The centered target canvas survives the 194×68 ↔ 192×67 rim
    -- change without stretching the ornament or reanchoring in combat.
    local centered=profile.targetCanvas==true
    if self.frameAnchor ~= anchor or self.side ~= side or previousSurface ~= surface or self.centered~=centered then
        frame:ClearAllPoints()
        if inset then frame:SetPoint("TOPLEFT",anchor,"TOPLEFT",inset.left,-inset.top)
        elseif centered then frame:SetPoint("CENTER",anchor,"CENTER",0,0)
        elseif side then frame:SetPoint(side, anchor, side, 0, 0)
        else frame:SetAllPoints(anchor) end
    end
    -- The resolver already deducted the four insets in host units.
    if inset or centered or side and (self.side ~= side or self.width ~= width or self.height ~= height) then
        frame:SetSize(width, height)
    end
    if self.parked then self.parked=nil; frame:Show() end
    local visible=frame:IsVisible()
    self.hidden=not readable(visible) or not visible
    self.side,self.centered=side,centered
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

-- A static contact can have a different silhouette for a particular bank.
-- Validate both directions together at bind time. All alternatives share
-- one texture, one anchor and the same mass thresholds.
local function contactBanks(layer, count)
    if not readable(layer.byCover) or type(layer.byCover)~="table" then return end
    local banks={}
    for i=1,count do
        local bank=layer.byCover[i]
        if readable(bank) and type(bank)=="table" and validSequence(bank.phases)
            and validSequence(bank.thaw) and #bank.phases==#layer.phases and #bank.thaw==#layer.phases then
            banks[i]=bank
        end
    end
    return banks
end

-- Atlas playback and fractured pieces own their UVs. These shared corners
-- only apply to passive artwork, including the wet and back buffers.
local mirrorX,mirrorY,mirrorXY={1,0,0,1},{0,1,1,0},{1,0,1,0}
A.supportsSourceUV=true
local function passiveUV(layer)
    -- Fitted ledges can share a single native sheet. Only accept a
    -- nonempty rectangle within it, including on the wet and mix buffers.
    local uv=layer.sourceUV
    if readable(uv) and type(uv)=="table" and normalized(uv[1]) and normalized(uv[2])
        and normalized(uv[3]) and normalized(uv[4]) and uv[1]<uv[2] and uv[3]<uv[4] then
        return uv
    end
    local x=readable(layer.mirrorX) and layer.mirrorX==true
    if readable(layer.mirrorY) and layer.mirrorY==true then return x and mirrorXY or mirrorY end
    if x then return mirrorX end
end

-- A classification change can replace the outline without moving the
-- anchor. Only static materials can share these prevalidated phase lists.
local function prepareContours(self,row,layer)
    local banks,wet={},false
    for name,bank in pairs(layer.contours) do
        if readable(name) and type(name)=="string" and readable(bank) and type(bank)=="table"
            and validSequence(bank.phases) and #bank.phases==#row.phases and readable(bank.thaw)
            and (bank.thaw==nil or validSequence(bank.thaw) and #bank.thaw==#row.phases) then
            banks[name]=bank
            if bank.thaw and bank.thaw~=bank.phases then wet=true end
        end
    end
    local groups=self.contourClasses or {}
    self.contourClasses=groups
    local rows=groups[layer.class] or {}
    groups[layer.class]=rows
    rows[row]=banks
    return wet
end

function Playback:setContour(name)
    local groups=self.contourClasses
    if not groups then return true end
    -- Check the entire replacement before retiring any material. A partial
    -- bank must not leave the old snow on a different ice silhouette.
    for _,rows in pairs(groups) do
        for _,banks in pairs(rows) do if not banks[name] then return false end end
    end
    for _,rows in pairs(groups) do
        for row,banks in pairs(rows) do
            local bank=banks[name]
            if row.phases~=bank.phases or row.thaw~=(bank.thaw or bank.phases) then
                self:hideSlotRow(row)
                row.phases,row.thaw=bank.phases,bank.thaw or bank.phases
            end
        end
    end
    -- A different footprint needs its own pre-anchored row, for both
    -- FlipBooks and passive contacts such as BBF's self-target dragon.
    for row,allowed in pairs(self.contourRows or {}) do
        if not allowed[name] and not row.slotHidden then self:hideSlotRow(row) end
        row.slotHidden=not allowed[name]
    end
    return true
end

function Playback:hideSlotRow(row)
    stopFlight(row.flight)
    hide(row)
end

-- Filter before allocating regions or subscribing to classes. Keep the
-- authored rain lanes together and thin independent emitters per class.
local function emitterCounts(caps)
    if not caps or not caps.densityScale or caps.densityScale==1 then return end
    local counts={snowfall=0}
    for _,def in ipairs(A.profileClasses) do
        if def.particle then counts[def.id]=0 end
    end
    return counts
end
local function supportedLayer(layer,caps,counts)
    local id=layer.class
    if caps.snowCap==false and (id=="snow" or id=="snowlip" or id=="snowslide" or id=="snowdrift") then return false end
    if caps.icicles==false and (id=="icicle" or id=="icefringe" or id=="icechips") then return false end
    if caps.portraitFrost==false and layer.glass then return false end
    if caps.rainDrips==false and id=="runoff" then return false end
    if caps.allowSlides==false and (id=="snowslide" or layer.loop and layer.loop.support=="sand") then return false end
    local n=counts and counts[id]
    if n then
        counts[id]=n+1
        return math.ceil((n+1)*caps.densityScale)>math.ceil(n*caps.densityScale)
    end
    return true
end

-- Settings enumerate all authored choices, including alternate covers and
-- higher detail tiers. Apply the same structural and capability gates as bind.
-- Native palettes share immutable layer lists across frames. Cache only
-- their class sets, allowing replaced palettes to be garbage collected.
local effectSets=setmetatable({},{__mode="k"})
local function collectLayers(result,layers,caps)
    if not readable(layers) or type(layers)~="table" then return end
    local cached=not caps and effectSets[layers]
    if cached and cached.generation==#A.profileClasses then
        for id in pairs(cached.classes) do result[id]=true end
        return
    end
    if not array(layers,true) then return end
    local classes=caps and result or {}
    local counts=emitterCounts(caps)
    for _,layer in ipairs(layers) do
        if readable(layer) and type(layer)=="table" and readable(layer.class) then
            local def=A.profileClassDefinition(layer.class)
            local split=def and def.splitControl
            if def and (not classes[def.id] or split and not classes[split])
                and validLayer(layer) and (not caps or supportedLayer(layer,caps,counts)) then
                classes[def.id]=true
                if split and A.profileFracture(layer) then classes[split]=true end
            end
        end
    end
    if not caps then
        effectSets[layers]={generation=#A.profileClasses,classes=classes}
        for id in pairs(classes) do result[id]=true end
    end
end

function A.collectProfileEffects(result,profile,caps)
    if not readable(profile) or type(profile)~="table" then return end
    collectLayers(result,profile.layers,caps)
    collectLayers(result,profile.immersive,caps)
    if array(profile.variants) then
        for _,family in ipairs(profile.variants) do collectLayers(result,family,caps) end
    end
    if readable(profile.slotGrid) and type(profile.slotGrid)=="table" then
        collectLayers(result,profile.slotGrid.layers,caps)
    end
end

local function releaseRows(self,count)
    if self.activeClip or self.activeAir then A.releaseGenericClip(self) end
    if self.slotLayout then A.releaseSlotMasks(self.slotLayout); self.slotLayout=nil end
    for i = 1, count do
        local row = self.pool[i]
        stopFlight(row.flight)
        hide(row)
        if row.dune then resetSand(row) end
        if row.loop and row.motion and row.repeatGroup then row.repeatGroup:SetScript("OnLoop",nil) end
        motion.retire(self,row)
        if row.mix then resetMaterial(row) end
        row.phases, row.thaw, row.compact, row.regular = nil, nil, nil, nil
        row.contact,row.byCover=nil,nil
        row.slotLayer,row.slotHidden=nil,nil
    end
    self.classes, self.profile, self.blocked = {}, nil, nil
    self.contourClasses,self.contourRows=nil,nil
    self.underSnow,self.blanket=nil,nil
    if self.surface then releaseSurface(self) end
end

-- A failed preparation may have populated the pool before committing
-- self.profile. Discard all rows in that panel before selecting again.
function Playback:abortBinding()
    if self.surface then releaseRows(self,#self.pool) end
end

-- Atlas measurements are already resolved into the parent's layout units by the adapter.
function Playback:bind(parent, anchor, profile, width, height, side, tier, variant, blocked, scale, grid, surface)
    if not readable(profile) then profile = nil end
    tier = tier or 3
    if self.profile and self.surface==surface and (not scale or self.snowScale==scale) and self.tier==tier and self.variant==(variant or 0) and self.profile == profile and self.frameParent == parent and self.frameAnchor == anchor
        and self.width == width and self.height == height and self.side == side and self.blocked==blocked then return true end
    if self.profile then releaseRows(self,self.used) end
    if not parent or not anchor or type(profile) ~= "table"
        or not positive(profile.width) or not positive(profile.height) or not positive(width) or not positive(height)
        or (side ~= nil and side ~= "LEFT" and side ~= "RIGHT")
        or (InCombatLockdown and InCombatLockdown()) then return false end

    if variant==nil then variant=A.profileVariant(profile, "", 1) end
    if variant==nil then return false end
    self.tier,self.variant,self.blocked=tier,variant,blocked
    self.snowScale=nil
    local generic=surface and surface.rig
    local sx,sy=1,1
    if not generic then
        sx,sy=width/profile.width,height/profile.height
    elseif profile.uniform and math.abs(width-profile.width)>=.01 then
        -- Scale positions and extents together once, including fracture sockets.
        sx=width/profile.width
        sy=sx
    end
    local snowCovers,staticSnow={},{}
    local continuity=readable(profile.snowContinuity) and profile.snowContinuity==true
    self.snowCovers,self.activeCover=nil,nil
    self.coverSeed=nil
    local used,duplicates = 0,{}
    local caps=surface and surface.capabilities
    local counts=emitterCounts(caps)
    local function prepare(layers)
        local firstRain
        for _, layer in ipairs(layers) do
            if validLayer(layer) and tier >= (layer.minEffect or 1) and insideFreeHalf(layer, profile.width, side, layer.fall)
                and (not caps or supportedLayer(layer,caps,counts)) then
                if used == 0 then
                    bindFrame(self, parent, anchor, width, height, side, profile, surface)
                    if generic and profile.clip then A.bindGenericClip(self,profile.clip) end
                    if generic and profile.air then A.bindGenericAir(self,profile,width,height) end
                end
                used = used + 1
                -- A texture and its animation targets stay on the frame that
                -- created them. Filters can move a center layer to a cap slot.
                local clip=generic and layer.center and self.activeClip.frame or nil
                local panel=clip or self.frame
                local row = self.pool[used]
                if not row or row.clip~=clip then
                    local previous=row
                    row=previous and previous.alternate
                    if not row then
                        local texture=panel:CreateTexture(nil,"ARTWORK")
                        texture:Hide()
                        row={texture=texture,clip=clip,alternate=previous}
                        if previous then previous.alternate=row end
                    end
                    self.pool[used]=row
                end
                local texture = row.texture
                if grid or profile.xpSlots then row.slotLayer=layer end
                if profile.contour and readable(layer.onlyContours)
                    and type(layer.onlyContours)=="table" then
                    self.contourRows=self.contourRows or {}
                    self.contourRows[row]=layer.onlyContours
                    row.slotHidden=not layer.onlyContours[profile.contour]
                    self.contourClasses=self.contourClasses or {}
                    self.contourClasses[layer.class]=self.contourClasses[layer.class] or {}
                end
                setDepth(row,layer.class,self.unitWinds)
                applyTint(row,layer.tint)
                local crop=self.detached and layer.crop
                local passive=not self.detached and not layer.loop and not layer.frameSeconds and not layer.fall
                    and readable(layer.fracture) and not layer.fracture
                if passive then crop=passiveUV(layer) end
                if crop then
                    texture:SetTexCoord(crop[1],crop[2],crop[3],crop[4])
                elseif row.cropped then
                    texture:SetTexCoord(0,1,0,1)
                end
                row.cropped=not not crop
                local air=generic and not clip and (layer.band=="atmosphere" or layer.trail) and self.activeAir
                local x,y=layer.x*sx,layer.y*sy
                local drawWidth=generic and layer.spanExtra and width+layer.spanExtra or layer.width*sx
                local drawHeight=layer.height*sy
                if air then
                    x,drawWidth,drawHeight=A.fitGenericAir(air,layer,x,y,drawWidth,drawHeight)
                end
                texture:ClearAllPoints()
                texture:SetPoint(layer.point,panel,layer.relativePoint,x,y)
                texture:SetSize(drawWidth,drawHeight)
                row.guarded=textures.supported(texture)
                -- A profile without separate thaw art recedes through the same painted phases.
                row.phases, row.thaw = layer.phases, layer.phases
                if not readable(layer.thaw) then row.thaw = nil
                elseif layer.thaw ~= nil then row.thaw = validSequence(layer.thaw) and layer.thaw end
                local wet=passive and readable(layer.contours) and type(layer.contours)=="table"
                    and readable(layer.compact) and not layer.compact and readable(layer.byCover) and not layer.byCover
                    and prepareContours(self,row,layer)
                -- Reserve one reusable overlay at bind time. Neither changing
                -- wetness nor entering combat may allocate a new region.
                if layer.class=="sand" and (wet or row.thaw and row.thaw~=row.phases and #row.thaw==#row.phases) then
                    if not row.wash then
                        row.wash={texture=panel:CreateTexture(nil,"ARTWORK")}
                        row.wash.texture:Hide()
                    end
                    local extra=row.wash.texture
                    extra:ClearAllPoints()
                    extra:SetPoint(layer.point,panel,layer.relativePoint,x,y)
                    extra:SetSize(drawWidth,drawHeight)
                    if crop then extra:SetTexCoord(crop[1],crop[2],crop[3],crop[4])
                    else extra:SetTexCoord(0,1,0,1) end
                    applyTint(row.wash,layer.tint)
                    if not layer.frameSeconds and not layer.loop and not layer.fall then
                        prepareSand(self,row,layer,crop)
                    end
                end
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
                prepareMaterial(self,row,layer,crop)
                local flight=split or layer.fall
                row.underlay,row.attenuation,row.coverage=nil,nil,nil
                if not flight and not layer.glass and (layer.class=="ice" or layer.class=="glaze") then
                    row.attenuation=layer.class=="ice" and .68 or .56
                    self.underSnow=self.underSnow or {}
                    self.underSnow[#self.underSnow+1]=row
                end
                row.canFall=flight~=nil
                if flight then prepareFlight(panel,row,layer,sx,sy,flight) end
                if air then
                    A.maskGenericRow(air,row,layer)
                elseif generic and self.activeClip and self.activeClip.masked
                    and (clip or layer.shoulder or layer.waitForShoulders) then
                    A.maskGenericRow(self.activeClip,row,layer)
                end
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
                row.owner=self
                row.motion=motion.bind(self,layer,duplicates)
                if row.loop then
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
                if continuity and layer.class=="snow" and row.thaw and #row.thaw==#row.phases
                    and not row.loop and not row.frameSeconds then row.contact=layer end
                if not row.ready then row.path = nil end
                local subscribers = self.classes[layer.class]
                if not subscribers then subscribers = {}; self.classes[layer.class] = subscribers end
                row.response,row.flakePace,row.rainLane=motion.precipitation(layer),nil,nil
                if row.response then subscribers.precipitation=layer.class end
                if layer.class=="rain" and layer.loop and layer.loop.byAmount and #row.phases==3 then
                    -- Match the paired R01 books once, never during playback.
                    row.rainLane=0
                    if firstRain and firstRain.copy==layer.copy and firstRain.x==layer.x and firstRain.y==layer.y
                        and firstRain.width==layer.width and firstRain.height==layer.height
                        and firstRain.point==layer.point and firstRain.relativePoint==layer.relativePoint then
                        subscribers[#subscribers].rainLane,row.rainLane=1,2
                        firstRain=nil
                    else
                        firstRain=layer
                    end
                elseif layer.class=="rain" then firstRain=nil end
                if layer.class=="rainfilm" and row.loop then subscribers.flow=true end
                subscribers[#subscribers + 1] = row
            end
        end
    end
    if profile.layers then prepare(grid and not profile.coveredOnly and grid.layers or profile.layers) end
    if variant>0 then prepare(profile.variants[variant]) end
    if tier==3 and array(profile.immersive) then prepare(profile.immersive) end
    if used == 0 then return false end
    -- Unit resources are on ContentMain, one level above the container.
    -- Unit wind shares the panel with deposits. Clear the resource bars
    -- at every tier with gusts, keeping the host's own frame strata.
    if not self.detached and (profile.atContainerLevel or profile.unitFace or self.atContainerLevel or self.unitFace) then
        local level=parent:GetFrameLevel()
        local gust=self.unitWinds and (self.classes.wind or self.classes.icewind or self.classes.snowdrift)
        self.unitFace=(tier==3 or gust) and profile.unitFace
        if A.finite(level) then self.frame:SetFrameLevel(level+(self.unitFace and 2 or profile.atContainerLevel and 0 or 1)) end
        self.atContainerLevel=profile.atContainerLevel
    end
    if #snowCovers>0 then
        self.snowCovers,self.staticSnow=snowCovers,staticSnow
    end
    if self.snowCovers and continuity then
        -- Keep the last shape through a layout/tier rebind. Layer identity
        -- survives pool reordering and prevents cross-profile reuse.
        if not self.snowPoses or self.snowPoses.profile~=profile then
            self.snowPoses={profile=profile}
        end
        for _,row in ipairs(staticSnow) do
            if row.contact and not row.split then row.byCover=contactBanks(row.contact,#snowCovers) end
        end
    else
        self.snowPoses=nil
    end
    self.motionHistory=nil
    self.used, self.profile, self.width, self.height = used, profile, width, height
    if grid then self.slotLayout=A.prepareSlotMasks(self,grid,sx,sy) end
    if profile.xpSlots then self.slotLayout=A.prepareXPWeather(self,profile.xpSlots,sx,sy) end
    return true
end

local function loopFrame(row, paths, clock, tickSeconds)
    local count = #paths
    local step = motion.step(row,clock,count)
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
local function paintRows(self, layers, amount, motionClock, isThaw, triggered, fade, tickSeconds, broken, breakAmount, repair, tail, finish, west, state)
    if layers[1] and layers[1].loop and layers[1].loop.once then
        for _,row in ipairs(layers) do
            if amount<=0 or row.slotHidden then hide(row)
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
                -- A refrozen thaw pose may have no matching fragment.
                -- Restore that exact decision on a later layout rebind.
                if self.snowPoses and row==self.activeCover and row.shown then
                    self.snowPoses.releasedFrom=row.path
                end
            elseif split and (row.path == split.intact or row.path == split.cracked) then
                selected = split
            end
            if row.canFall and row.shown and (not split or selected) then
                local flight=row.flight
                stopFlight(flight)
                if row.loadChecks then cancelMaterial(row) end
                local asset=selected and selected.texture or flight.asset
                local paired=selected and row.mix
                local accepted
                if paired then
                    accepted=textures.stage(flight.texture,asset)
                    flight.shown,flight.path,flight.ready=accepted,asset,accepted
                else
                    accepted=paintPhase(flight,asset,true)
                end
                if accepted and (not selected or paired or paintPhase(row,selected.rest)) then
                    row.holding = selected ~= nil
                    row.selectedSplit = selected
                    flights[flight]=true
                    if paired then
                        flight.pending=true
                        row.follow=row.path
                        requestMaterial(row,selected.rest)
                    else
                        flight.texture:SetAlpha(1)
                        flight.group:SetAnimationSpeedMultiplier(flightRate)
                        flight.group:Play()
                    end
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
        for _,row in ipairs(layers) do
            basePose(row,nil)
            -- A fresh fracture can consume the whole deposit. An older
            -- flight, especially a paused one, must not pin its last pose.
            if not triggered or flightRate==0 then stopFlight(row.flight) end
        end
        return false, -math.huge, 0
    end
    amount = math.min(amount, 1)
    -- All amounts in (lower, upper] produce the current pose for these rows.
    local moving, lower, upper = false, 0, 1
    local opacity,percent = 1
    if layers.precipitation then
        -- Nearest percent, with a separate dry pose. Keep the driver's
        -- (lower, upper] cache in input space, even with nonlinear alpha.
        percent=math.floor(amount*100)
        if amount>(percent+.5)/100 then percent=percent+1 end
        percent=math.max(1,percent)
        lower=percent==1 and 0 or (percent-.5)/100
        upper=percent==100 and 1 or (percent+.5)/100
        opacity=percent/100
    elseif finish then
        local count=#layers[1].phases
        if amount<=1/count then
            -- The final grains can take minutes to disappear. Only update
            -- alpha when crossing one of the 32 cached coverage thresholds.
            local index=math.ceil(math.sqrt(amount*count)*32)
            opacity=index/32
            lower,upper=(index-1)^2/(1024*count),index^2/(1024*count)
        end
    elseif fade or layers.flow then
        local index=math.ceil(amount*32)
        opacity=index/32
        lower,upper=(index-1)/32,opacity
    end
    -- The smallest painted cell still contains opaque pixels. Fade those
    -- out in cached bands, using the existing native transitions between
    -- bands. Intersect the interval with the water loop and artwork stages.
    local coverage=1
    if tail then
        local step=math.min(16,math.ceil(amount*16/tail))
        coverage=step/16
        lower=math.max(lower,(step-1)*tail/16)
        if step<16 then upper=math.min(upper,coverage*tail) end
    end
    for _, row in ipairs(layers) do
        if not row.slotHidden then
            local alpha=(fade or row.loop) and opacity or coverage
            if row.response then
                alpha=row.response[percent]
                if layers.precipitation=="snowfall" then
                    local pace=motion.snowPace(percent)
                    if row.flakePace~=pace then
                        row.flakePace=pace
                        if repeats[row] and flightRate>0 then
                            row.repeatGroup:SetAnimationSpeedMultiplier(repeatRate(row,flightRate))
                        end
                    end
                end
            end
            local useThaw=isThaw
            if finish and not row.dune then
                local depthKey=finish>=16 and "freshSand" or "sand"
                setDepth(row,depthKey)
                alpha=opacity
                local mix=(finish%16)/8
                if row.wash and mix>0 and mix<1 and row.thaw and row.thaw~=row.phases and #row.thaw==#row.phases then
                    local wash=row.wash
                    setDepth(wash,depthKey)
                    local top=mix*opacity
                    if wash.opacity~=top then wash.texture:SetAlpha(top); wash.opacity=top end
                    if paintPhase(wash,row.thaw[math.ceil(amount*#row.thaw)]) then
                        -- Compensate for coverage of the lower layer so the dune
                        -- does not become translucent halfway through wetting.
                        alpha=opacity*(1-mix)/(1-.75*top)
                        useThaw=false
                    end
                elseif row.wash then hide(row.wash) end
            elseif row.attenuation then
                row.coverage=coverage
                alpha=coverage*(row.underlay or 1)
            end
            if row.loop and row.motion then alpha=motion.sample(row,alpha,state) end
            if not row.dune and alpha~=(row.opacity or 1) then
                if not row.mix and not row.loadChecks and not row.fading then row.texture:SetAlpha(alpha) end
                row.opacity=alpha
            end
            local paths = row.phases
            if row.stageSplits then
                if row.restoreSplit then
                    if broken and A.finite(breakAmount) and breakAmount > 0 then
                        local index=math.ceil(math.min(breakAmount,1)*#row.phases)
                        local source=row.phases[index]
                        local poses=self.snowPoses
                        if poses and row==self.activeCover and row.contact then
                            -- Motion may have been paused when the gust arrived.
                            -- Only reuse a held surface from the actual break bin.
                            if poses[row.contact]==row.thaw[index] then source=poses[row.contact] end
                            source=poses.releasedFrom or source
                            poses.releasedFrom=source
                        end
                        row.selectedSplit = row.stageSplits[source]
                    end
                    row.restoreSplit = false
                end
                if not broken then row.selectedSplit,row.restoreSplit = nil,true end
            end
            local selected = row.stageSplits and row.selectedSplit
            if row.contact and self.snowPoses and broken and (selected or row.split and not row.stageSplits) then
                self.snowPoses[row.contact]=nil
            end
            if broken and selected then paths = selected.after
            elseif broken and row.split and not row.stageSplits then paths = row.split.after
            elseif useThaw then paths = row.thaw end
            if row.loop and row.loop.reverseWest then setDirection(row,not not west) end
            local rebuild=broken and repair and (selected or not row.stageSplits) and row.split
                and row.split.rebuild and row.split.rebuild[repair]
            if rebuild and row.contact and row.phases then
                -- Player shares the repair clock with nine-stage covers. Its
                -- first repair requires phase 12, which excludes exactly 11/12.
                local start=(#row.phases-1)/#row.phases
                if amount<=start then rebuild=nil else lower=math.max(lower,start) end
            end
            if rebuild then
                basePose(row,rebuild)
            elseif not paths or row.motion and row.motion.blocked then
                basePose(row,nil)
            elseif row.loop and row.loop.gust then
                if row.mix then requestMaterial(row,row.mix.target or motion.gust(row))
                elseif not row.shown then paintPhase(row,motion.gust(row)) end
            elseif row.frameSeconds and #paths > 1 then
                local clock = A.finite(motionClock) and motionClock or 0
                local index = loopFrame(row, paths, clock, tickSeconds)
                if row.mix then
                    requestMaterial(row,paths[index])
                    moving=true
                elseif paintPhase(row, paths[index]) then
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
                local index
                if row.rainLane then
                    index=motion.rainSheet(percent,row.rainLane)
                else
                    index=math.ceil(amount*count)
                    lower=math.max(lower,(index-1)/count)
                    upper=math.min(upper,index/count)
                end
                local asset=row.motion and row.motion.support and motion.sheet(row.motion,paths,index) or paths[index]
                if row.mix and row.motion and row.motion.variants then asset=motion.asset(row.motion,asset) end
                if row.contact and self.snowPoses and row.phases and row.thaw and (paths==row.phases or paths==row.thaw) then
                    -- A temperature turn (or a neighbour crossing its threshold)
                    -- cannot change this row's silhouette within the same bin.
                    local previous=self.snowPoses[row.contact]
                    if previous==row.phases[index] or previous==row.thaw[index] then
                        asset=previous
                    else
                        self.snowPoses[row.contact]=asset
                    end
                end
                if row.dune then requestSand(row,index,finish,opacity)
                else basePose(row,asset) end
            end
        end
    end
    return moving, lower, upper
end

local function hideCover(cover,recede)
    for _,row in ipairs(cover.single) do
        stopFlight(row.flight)
        if recede then basePose(row,nil) else hide(row) end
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
        local index=1+math.floor(#covers*A.unit(draw,703))
        local row=covers[index]
        if self.snowPoses then
            if self.snowPoses.seed~=seed then self.snowPoses={profile=self.profile,seed=seed} end
            for _,contact in ipairs(self.staticSnow) do
                if contact.byCover then
                    local bank=contact.byCover[index] or contact.contact
                    contact.phases,contact.thaw=bank.phases,bank.thaw or bank.phases
                end
            end
        end
        self.activeCover,self.coverSeed=row,seed
        self.coverCanRelease=A.unit(seed,706)<.5
        row.selectedSplit,row.restoreSplit=nil,row.stageSplits~=nil
    end
    return self.activeCover
end

function Playback:setClass(class, amount, clock, thaw, fracture, fade, tick, broken, breakAmount, state, repair)
    local layers=self.classes[class]
    if not layers then return false,-math.huge,1 end
    -- R03 can already be thin while the last trickle still feeds it.
    -- Switching its artwork to dry must not cause a jump in opacity.
    local tail=class=="rainfilm" and .25 or thaw and materialSeconds[class] and .125
    if state then self.motionSeed=state.seed or 1 end
    if class=="snow" and self.underSnow then
        local paths=layers[1].phases
        if thaw then paths=layers[1].thaw end
        local phases=paths and #paths or 0
        blanket(self,phases>0 and positive(amount) and math.ceil(math.min(1,amount)*phases)/phases or 0)
    end
    if not self.snowCovers or class~="snow" then
        local finish=class=="sand" and (state and A.sandFinish(state) or (thaw and 8 or 0))
        local west=class=="sandstorm" and state and state.sandWest
        return paintRows(self,layers,amount,clock,thaw,fracture,fade,tick,broken,breakAmount,repair,tail,finish,west,state)
    end
    if not positive(amount) then
        if self.activeCover then
            hideCover(self.activeCover,true)
            self.activeCover,self.coverSeed=nil,nil
        end
        if self.snowPoses then self.snowPoses.seed=nil end
        return paintRows(self,self.staticSnow,amount,clock,thaw,fracture,fade,tick,broken,breakAmount)
    end
    local seed=state and (state.coverSeed or state.seed) or 1
    local row=activeSnowCover(self,seed)
    local moving,lower,upper=paintRows(self,self.staticSnow,amount,clock,thaw,fracture,fade,tick,broken,breakAmount,nil,tail)
    local eligible=broken and row.stageSplits and breakAmount
        and (self.coverCanRelease or A.runtime and A.runtime.mode=="test")
    -- On a warm turn, keep the exact visible landing pose until mass crosses
    -- the first threshold. Partial covers must not jump to a different mask.
    if not row.contact and thaw and row.shown and row.thaw and row.phases and #row.thaw==#row.phases
        and row.path==row.phases[math.ceil(amount*#row.phases)] then thaw=false end
    local rowMoving,lo,hi=paintRows(self,row.single,amount,clock,thaw,
        fracture and eligible,fade,tick,eligible,breakAmount,repair,tail)
    return moving or rowMoving,math.max(lower,lo),math.min(upper,hi)
end
