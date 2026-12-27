local _,A=...
local T={}
A.profileTextures=T

-- SetTexture accepts a file before its pixels are resident. Keep all weather
-- assignments here so new layers use the same loading policy.
function T.supported(texture)
    return type(texture.IsObjectLoaded)=="function" and C_Timer and type(C_Timer.After)=="function"
end

function T.assign(texture,path,...)
    if texture:SetTexture(path,...)~=false then return true end
    T.lastFailure=path
    return false
end

function T.stage(texture,path)
    texture:SetAlpha(0)
    if not T.assign(texture,path) then return false end
    texture:Show()
    return true
end

-- One short-lived timer for the entire UI. Handlers are shared, stable
-- tables. No closures or timer objects are allocated per file or sample.
local waiting={}
local interval,limit=.025,80
local elapsed=1
local scheduled=false

function T.cancel(slot)
    waiting[slot],slot.loadChecks,slot.loadDelay=nil,nil,nil
end

local function poll()
    -- All slots share a timer. Slow retries must neither expire faster when
    -- a new texture joins nor force the whole queue to stay at 40 Hz.
    local delay=4
    for slot,handler in pairs(waiting) do
        local count=slot.loadChecks
        slot.loadDelay=(slot.loadDelay or 1)-elapsed
        if slot.loadDelay>0 then
            delay=math.min(delay,slot.loadDelay)
        elseif handler.ready(slot) then
            T.cancel(slot)
            handler.publish(slot)
        elseif count>=limit*2 or count==limit and
            not (handler.retry and handler.retry(slot)) then
            local path=handler.failedPath and handler.failedPath(slot) or slot.path
            if path then T.lastFailure=path end
            T.cancel(slot)
            handler.expired(slot)
        else
            slot.loadChecks=count+1
            slot.loadDelay=count<limit and 1 or count<120 and 2 or 4
            delay=math.min(delay,slot.loadDelay)
        end
    end
    scheduled=next(waiting)~=nil
    elapsed=delay
    if scheduled then C_Timer.After(interval*delay,poll) end
end

-- Return false for the warm path so the caller can publish synchronously.
function T.wait(slot,handler)
    if handler.ready(slot) then return false end
    waiting[slot],slot.loadChecks,slot.loadDelay=handler,1,nil
    if not scheduled then
        scheduled=true
        elapsed=1
        C_Timer.After(interval,poll)
    end
    return true
end
