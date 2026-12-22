local _,A=...
local M={}
A.profileMotion=M

-- The key is stable across UI scale, tier and unrelated inserted layers.
-- Do not put mutable state on a loop spec: mirrored edges often share it.
local function salt(n,text)
    for i=1,#text do n=(n*31+text:byte(i))%2147483647 end
    return n
end

function M.bind(view,layer,duplicates)
    local loop,id=layer.loop,layer.class
    -- Triggered clips have no repeat boundary.
    if id=="lightning" or loop and loop.once then return end
    if not loop and not layer.frameSeconds then return end
    local key=salt(salt(view.motionSalt,id),layer.phases[1])
    local ordinal=(duplicates[key] or 0)+1
    duplicates[key]=ordinal
    local m={salt=A.hash(key,ordinal),gain=1,rate=1}
    if not loop then return m end
    -- Preserve only stream positions across a layout rebuild. New callbacks
    -- must own a new motion object even if the native group was pooled.
    local old=view.motionHistory and view.motionHistory[m.salt]
    if old then
        m.seed,m.draw,m.motif=old.seed,old.draw,old.motif
        m.index,m.previous,m.lastRate=old.index,old.previous,old.lastRate
    end
    m.snowfall=id=="snowfall"
    m.support=id=="snowslide" and "snow" or loop.support
    m.burst=m.support or loop.gust or id=="wind"
    m.spread=m.burst and .24 or id=="runoff" and .29 or id=="rainfilm" and .19 or .12
    return m
end

function M.retire(view,row)
    local m=row.motion
    if row.loop and m and m.seed then
        view.motionHistory=view.motionHistory or {}
        m.paths=nil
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
    end
    return m
end

-- Full-period Park–Miller stream. Each nonzero state has a unique successor.
-- Rehashing an event with a salt derived from itself can enter a short cycle.
local function nextDraw(n)
    return (n*48271)%2147483647
end

-- Sheet prefetch has its own stream. Disk latency cannot advance the
-- timing stream, and the next gust never chooses the preceding motif.
function M.gust(row,retry)
    local m=seedStream(row)
    m.motif=nextDraw(m.motif)
    -- Exclude the last *published* motif. The staged sheet can be
    -- discarded on a lull, or fail to load for two consecutive passes.
    local a,b=m.index,retry and m.pending
    if b and a and b<a then a,b=b,a end
    local index=1+m.motif%(#row.phases-(a and 1 or 0)-(b and 1 or 0))
    if a and index>=a then index=index+1 end
    if b and index>=b then index=index+1 end
    if row.mix or m.leading then m.pending=index else m.index=index end
    return row.phases[index]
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

-- One draw per event. Vary duration even on continuous, nontransparent
-- books. Only intermittent lanes can omit a pass. Never edit material mass.
function M.advance(row,first)
    local m=seedStream(row)
    local draw=nextDraw(m.draw)
    m.draw=draw
    local u=A.unit(draw,8731)
    local strength=m.strength
    local rate=1+m.spread*(2*u-1)
    local gain=1
    if m.snowfall then
        -- S01 keeps its authored mean fall speed, count and trajectory.
        -- Jitter the boundary by at most 2% of one pass, never accumulating
        -- drift, including long runs with multiple differently sized rails.
        local offset=first and 0 or .04*(u-.5)
        rate=1/(1+offset-(m.offset or 0))
        m.offset=offset
    elseif m.burst then
        local skip=draw%10000<(.56-.42*strength)*10000
        if first and (m.requireBank or not m.support and skip) then
            -- Releases wait for a bank. A front may reach several exposed
            -- ledges at once, but some catch the wind a little later.
            gain=0
            rate=row.loop.seconds/(.45+1.35*u)
        elseif not hasBank(row) or not first and not m.quiet and skip then
            gain=0
            rate=.82+u*.88
        else
            gain=.58+.42*(math.floor(draw/10000)%10000)/10000
            rate=rate*(.88+.20*strength)
            if m.support and m.cap and m.cap>1 then
                local previous=m.previous
                local choices=m.cap-(previous and previous<=m.cap and 1 or 0)
                local band=1+A.hash(draw,draw%1031)%choices
                if previous and band>=previous then band=band+1 end
                m.band,m.previous=band,band
            end
        end
    elseif row.loop.pulse and not m.quiet and draw%100<32 then
        gain,rate=0,.95+1.4*u
    end
    if not m.snowfall and m.lastRate and math.abs(rate-m.lastRate)<.025 then
        rate=rate+(rate<1 and .06 or -.06)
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

function M.sample(row,alpha)
    local m,view=row.motion,row.owner
    m.strength=alpha
    if m.support then
        local allowed
        if m.support=="sand" then allowed=view.sandSource else allowed=view.snowSource end
        m.requireBank=allowed~=nil
        m.blocked=m.requireBank and (not allowed or not view.classes[m.support]
            or view.blocked and view.blocked[m.support]=="hide")
        if m.blocked then return 0 end
    end
    if not m.active then
        m.band=m.cap
        m.active=true
        M.advance(row,true)
    end
    return alpha*m.gain
end

local function boundary(key,k)
    if k==0 then return 0 end
    local n=A.hash(key,k)
    return (A.unit(n,(n%65521)^2)-.5)*.24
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
        m.from=boundary(key,cycle)
        m.to=boundary(key,cycle+1)
    end
    return math.floor(time+count*m.from+(time-cycle*count)*(m.to-m.from))
end
