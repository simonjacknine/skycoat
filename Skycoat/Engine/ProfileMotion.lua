local _,A=...
local M={}
A.profileMotion=M

-- R01 and S01 have quite different exposure. R01 already adds streaks
-- when the density sheet changes. S01 has three depth planes in one
-- sheet, with an additional foreground pass on immersive surfaces.
-- Sample the art direction at 10% intervals once, outside the draw loop.
local function response(points)
    local values={}
    for i=1,100 do
        local j=math.floor((i-1)/10)+1
        values[i]=points[j]+(points[j+1]-points[j])*(i-10*(j-1))/10
    end
    return values
end
local snow=response({0,.17,.28,.36,.42,.48,.55,.63,.72,.84,1})
-- A thinned set of paths needs brighter individual flakes in light snow.
local sparse=response({0,.30,.42,.49,.54,.59,.65,.71,.78,.87,1})
local foreground=response({0,.02,.05,.10,.16,.23,.32,.43,.55,.69,.84})
local rain=response({0,.13,.26,.38,.45,.51,.57,.64,.73,.85,1})
-- Vary flake arrivals without fragmenting trajectories or changing the
-- authored full-speed loop. All scales and depth planes share this pace.
local flakePace=response({.68,.70,.73,.76,.80,.84,.88,.92,.95,.98,1})

function M.precipitation(layer)
    if not layer.loop then return end
    if layer.class=="snowfall" then
        if layer.minEffect==3 then return foreground end
        return layer.loop.byAmount and sparse or snow
    end
    if layer.class=="rain" then return rain end
end

function M.snowPace(percent)
    return flakePace[percent]
end

-- Each pair of R01 lanes shares a contact. Stagger its two sheet
-- transitions around 40% and 70% so neither jump replaces all the rain.
function M.rainSheet(percent,lane)
    local offset=lane==1 and -5 or lane==2 and 5 or 0
    return percent<40+offset and 1 or percent<70+offset and 2 or 3
end

-- Optional per-layer motion. Previously shipped palettes still work without it.
local common={speedMin=true,speedMax=true,opacityMin=true,opacityMax=true,
    avoidRepeats=true,blendSeconds=true}
local burst={pauseMin=true,pauseMax=true,pauseChance=true,weakPauseChance=true,weakDelay=true,
    leadMin=true,leadMax=true,support=true,contacts=true}
local function accepts(mode,key)
    if key=="mode" then return true end
    if mode=="strip" or mode=="calibrated" then return key=="jitter" end
    if mode=="material" then return key=="blendSeconds" end
    if mode=="intermittent" then return burst[key] or common[key] end
    return mode=="continuous" and common[key]
end

local function interval(lo,hi,min,max)
    return A.finite(lo) and A.finite(hi) and lo>=min and hi>=lo and hi<=max
end

function M.valid(layer)
    local p,loop=layer.motion,layer.loop
    local key=layer.motionKey
    if not A.readableProfileValue(key) or key~=nil and
        (type(key)~="string" or not key:match("^[%w_][%w_.%-]*$")) then return false end
    if not A.readableProfileValue(p) then return false end
    if p==nil then return true end
    if type(p)~="table" or not A.readableProfileValue(p.mode) then return false end
    for k,v in pairs(p) do
        if not A.readableProfileValue(k) or not accepts(p.mode,k) or not A.readableProfileValue(v)
            or (k~="mode" and k~="support" and not A.finite(v)) then return false end
    end
    if p.blendSeconds and (not interval(0,p.blendSeconds,0,5) or loop and loop.gust) then return false end
    local mode=p.mode
    if not loop then
        if layer.frameSeconds then return mode=="strip" and interval(0,p.jitter or .12,0,.4) end
        return mode=="material"
    end
    if loop.once or layer.class=="lightning" then return mode=="triggered" end
    if mode=="calibrated" then
        return interval(0,p.jitter or .02,0,.2) and not loop.gust and not loop.support
    end
    if not interval(p.speedMin or 1,p.speedMax or 1,.05,5)
        or not interval(p.opacityMin or 1,p.opacityMax or 1,.01,1)
        or not interval(1,p.avoidRepeats or 1,1,16) or (p.avoidRepeats or 1)%1~=0 then return false end
    if p.contacts and (not loop.gust or p.contacts<3 or p.contacts%1~=0
        or #layer.phases%p.contacts~=0 or (p.avoidRepeats or 1)>p.contacts) then return false end
    if mode=="continuous" then return not (loop.support or loop.pulse or loop.gust) end
    if mode~="intermittent" or (p.support and p.support~="sand" and p.support~="snow")
        or loop.support and p.support~=loop.support then return false end
    return interval(p.pauseMin or 1,p.pauseMax or 1,.05,120)
        and interval(0,p.pauseChance or 0,0,1) and interval(0,p.weakPauseChance or 0,0,1)
        and interval(0,p.weakDelay or 0,0,120)
        and (not p.leadMin and not p.leadMax or interval(p.leadMin,p.leadMax,.05,120))
end

-- The key is stable across UI scale, tier and unrelated inserted layers.
-- Do not put mutable state on a loop spec: mirrored edges often share it.
local function salt(n,text)
    for i=1,#text do n=(n*31+text:byte(i))%2147483647 end
    return n
end

-- v1 IDs reproduce the original byte sequence for existing streams. This
-- prefix is frozen seed data, independent of the installed addon or artwork.
-- New IDs are hashed verbatim. Anonymous external lanes use class and ordinal.
local function laneSalt(target,id,key)
    local base=salt(target,id)
    if not key then return base end
    if key:sub(1,3)=="v1." then
        key="Interface\\AddOns\\Skycoat_Palettes\\Media\\"..key:sub(4):gsub("%.","\\")..".tga"
    end
    return salt(base,key)
end

-- Compatibility for old packs and third-party layers that omit motion.
-- The same scheduler handles both these defaults and authored policies.
local steady={mode="continuous",speedMin=.88,speedMax=1.12}
local flakes={mode="calibrated"}
local drops={mode="intermittent",speedMin=.71,speedMax=1.29,pauseChance=.32,pauseMin=.6,pauseMax=1.8}
local function policy(layer)
    if layer.motion then return layer.motion end
    local loop=layer.loop
    if not loop then return end
    if layer.class=="snowfall" then return flakes end
    if loop.pulse then return drops end
    local support=loop.support or layer.class=="snowslide" and "snow"
    if support or loop.gust or layer.class=="wind" then
        local spill=support and loop.gust
        return {mode="intermittent",support=support or nil,speedMin=.76,speedMax=1.24,opacityMin=.58,
            leadMin=.45,leadMax=1.8,pauseMin=1,pauseMax=3.25,pauseChance=spill and 1 or .14,
            weakPauseChance=spill and 1 or .56,weakDelay=spill and 1.6 or 0}
    end
    return steady
end

function M.bind(view,layer,duplicates)
    local loop,id=layer.loop,layer.class
    -- Triggered clips have no repeat boundary.
    if id=="lightning" or loop and loop.once then return end
    if not loop and not layer.frameSeconds then return end
    local key=laneSalt(view.motionSalt,id,layer.motionKey)
    local ordinal=(duplicates[key] or 0)+1
    duplicates[key]=ordinal
    local m={salt=A.hash(key,ordinal),gain=1,rate=1,policy=policy(layer)}
    if not loop then return m end
    -- Preserve only stream positions across a layout rebuild. New callbacks
    -- must own a new motion object even if the native group was pooled.
    local old=view.motionHistory and view.motionHistory[m.salt]
    m.variants=layer.motionVariants
    m.count=m.variants and #m.variants[layer.phases[1]] or loop.gust and #layer.phases
    if old then
        m.seed,m.draw,m.motif=old.seed,old.draw,old.motif
        m.previous,m.lastRate=old.previous,old.lastRate
        -- V01 can be shared by layouts with different numbers of takes.
        if m.count==old.count then m.index=old.index else old=nil end
    end
    local p=m.policy
    -- A single continuous sheet without an opacity envelope only needs a
    -- new native playback rate at wrap. Keep its stream identical to the
    -- full policy, including the minimum difference from the previous rate.
    m.rateOnly=p.mode=="continuous" and not loop.gust and not m.variants and
        not p.opacityMin and not p.opacityMax and not p.support
    m.snowfall=p.mode=="calibrated"
    m.burst=p.mode=="intermittent"
    m.support=p.support
    m.avoid=p.avoidRepeats or 1
    if m.variants or m.support and loop.gust or m.avoid>1 then
        m.memory=math.max(4,m.avoid-1)
        m.recent=old and old.recent or {}
    end
    return m
end

function M.retire(view,row)
    local m=row.motion
    if row.loop and m and m.seed then
        view.motionHistory=view.motionHistory or {}
        m.paths,m.bank,m.variants,m.policy=nil,nil,nil,nil
        view.motionHistory[m.salt]=m
    end
    row.motion=nil
end

local function seedStream(row)
    local m,seed=row.motion,row.owner.motionSeed or 1
    if m.seed~=seed then
        m.seed=seed
        m.draw=A.hash(seed,m.salt)
        m.motif=A.hash(m.draw,139)
        m.index,m.pending,m.previous,m.lastRate,m.quiet,m.offset=nil,nil,nil,nil,nil,nil
        if m.recent then
            for i=1,m.memory do m.recent[i]=nil end
        end
    end
    return m
end

-- Full-period Park–Miller stream. Each nonzero state has a unique successor.
-- Rehashing an event with a salt derived from itself can enter a short cycle.
local function nextDraw(n)
    return (n*48271)%2147483647
end

-- Remember only contacts that were actually presented. A retry or a
-- stationary weather sample must never consume the next motif.
function M.publish(m,index)
    local h=m.recent
    if h then
        for i=m.memory,2,-1 do h[i]=h[i-1] end
        h[1]=m.index
    end
    m.index=index or m.pending
end

-- A silent lead can preload the same file that wins the first visible
-- draw. Publishing it must not depend on a texture swap.
function M.present(m,asset)
    if not m or not m.bank or m.gain<=0 then return end
    if m.pending and m.bank[m.pending]==asset then
        M.publish(m)
        m.pending=nil
    elseif not m.index and m.bank[1]==asset then m.index=1 end
end

-- Selection has its own stream. Do not allocate a choice table per loop.
local function choose(m,count,failed)
    m.motif=nextDraw(m.motif)
    local last,h=m.index,m.recent
    local depth=math.min(m.avoid-1,count-(failed and 3 or 2))
    local contacts=m.policy and m.policy.contacts
    local block
    if h and last and not failed and depth==0 then
        -- Short alternating runs look mechanical even with just three contacts.
        if last==h[2] then block=h[1]
        elseif last==h[3] and h[1]==h[4] then block=h[2] end
    end
    local n=0
    for pass=1,2 do
        local pick=pass==2 and 1+m.motif%n
        for i=1,count do
            local ok=i~=last and i~=failed and i~=block
            -- Avoid the same physical outlet even across different takes.
            if contacts and last and (i-last)%contacts==0 then ok=false end
            if ok then
                for j=1,depth do if i==h[j] then ok=false; break end end
            end
            if ok then
                if pass==1 then n=n+1
                elseif pick==1 then return i
                else pick=pick-1 end
            end
        end
    end
end

function M.gust(row,retry)
    local m=seedStream(row)
    local index=choose(m,#row.phases,retry and m.pending)
    if row.mix or m.leading then m.pending=index else M.publish(m,index) end
    return row.phases[index]
end

-- Each bank is keyed by the exact authored path, including density, facing
-- and wet/dry state. A weather change always keeps the current motif number.
function M.asset(m,path)
    local bank=m.variants and m.variants[path]
    if not bank then return path end
    m.bank=bank
    return bank[m.pending or m.index or 1]
end

function M.nextVariant(m)
    m.pending=choose(m,#m.bank)
    return m.bank[m.pending]
end

local function hasBank(row)
    local m=row.motion
    if not m.requireBank then return true end
    local layers=row.owner.classes[m.support]
    for i=1,#layers do
        if layers[i].shown then return true end
    end
    return false
end

local function drawRate(m,p,u)
    local lo,hi=p.speedMin or 1,p.speedMax or 1
    local rate=lo+(hi-lo)*u
    if m.lastRate and math.abs(rate-m.lastRate)<.025 then
        rate=lo+(hi-lo)*((u+.5)%1)
    end
    return rate
end

-- One draw per event. Vary duration even on continuous, nontransparent
-- books. Only intermittent lanes can omit a pass. Never edit material mass.
function M.advance(row,first)
    local m=seedStream(row)
    local draw=nextDraw(m.draw)
    m.draw=draw
    local u=A.unit(draw,8731)
    local p=m.policy
    if m.rateOnly and not first then
        local rate=drawRate(m,p,u)
        m.lastRate,m.rate,m.leading,m.quiet=rate,rate,nil,false
        return
    end
    local strength=m.strength
    local rate,gain=1,1
    local chance=p.pauseChance or 0
    chance=chance+((p.weakPauseChance or chance)-chance)*(1-strength)
    if m.snowfall then
        local offset=first and 0 or (p.jitter or .02)*(2*u-1)
        rate=1/(1+offset-(m.offset or 0))
        m.offset=offset
    elseif first and p.leadMin and (m.requireBank or draw%10000<chance*10000) then
        gain=0
        rate=row.loop.seconds/(p.leadMin+u*(p.leadMax-p.leadMin))
    elseif m.burst and (not hasBank(row) or not first and not m.quiet and draw%10000<chance*10000) then
        local lo,hi=p.pauseMin or 1,p.pauseMax or 1
        gain=0
        rate=row.loop.seconds/(lo+u*(hi-lo)+(p.weakDelay or 0)*(1-strength))
    else
        rate=drawRate(m,p,u)
        local floor=p.opacityMin or 1
        gain=floor+((p.opacityMax or 1)-floor)*(math.floor(draw/10000)%10000)/10000
    end
    if gain>0 and m.support and m.cap and m.cap>1 then
        local previous=m.previous
        local choices=m.cap-(previous and previous<=m.cap and 1 or 0)
        local band=1+A.hash(draw,draw%1031)%choices
        if previous and band>=previous then band=band+1 end
        m.band,m.previous=band,band
    end
    -- A late texture can silence this pass later, without changing the
    -- next scheduling decision.
    m.lastRate,m.rate,m.gain,m.rest,m.quiet=rate,rate,gain,gain==0,gain==0
    m.leading=first and gain==0
end

-- A new weather band replaces the choice ceiling immediately. Samples
-- inside it must leave the current event untouched.
function M.sheet(m,paths,cap)
    if m.paths~=paths or m.cap~=cap then
        m.paths,m.cap,m.band=paths,cap,cap
        if not m.rest then m.previous=cap end
    end
    return paths[m.band]
end

function M.sample(row,alpha,state)
    local m,view=row.motion,row.owner
    m.strength=alpha
    if m.support then
        local allowed
        if state then
            if m.support=="sand" and (state.dust or state.drift) then allowed=A.sandSlideReady(state,view.effectSettings)
            elseif m.support=="snow" and state.snow then allowed=A.snowSlideReady(state,view.effectSettings) end
        end
        m.requireBank=allowed~=nil
        -- A busy foot can keep the deposit visible but close its outlets.
        -- Airborne loops have no material support and keep their own clock.
        local mode=view.blocked and view.blocked[m.support]
        m.blocked=mode=="still" or m.requireBank and (not allowed or not view.classes[m.support] or mode=="hide")
        if m.blocked then return 0 end
    end
    if not m.active then
        m.band=m.cap
        m.active=true
        M.advance(row,true)
    end
    return alpha*m.gain
end

local function boundary(key,k,jitter)
    if k==0 then return 0 end
    local n=A.hash(key,k)
    return (A.unit(n,(n%65521)^2)-.5)*2*jitter
end

-- Optional external file strips use the existing sample clock. Interpolate
-- between two seeded boundaries to preserve cell order, even after a seek.
function M.step(row,clock,count)
    local time=clock/row.frameSeconds
    local m=row.motion
    if not m or not row.owner.motionSeed then return math.floor(time) end
    local cycle=math.floor(time/count)
    if cycle~=m.cycle or m.seed~=row.owner.motionSeed then
        m.seed,m.cycle=row.owner.motionSeed,cycle
        local key=A.hash(m.seed,m.salt)
        local jitter=m.policy and m.policy.jitter or .12
        m.from=boundary(key,cycle,jitter)
        m.to=boundary(key,cycle+1,jitter)
    end
    return math.floor(time+count*m.from+(time-cycle*count)*(m.to-m.from))
end
