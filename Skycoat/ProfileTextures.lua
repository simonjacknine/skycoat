local _,A=...
local T={}
A.profileTextures=T

-- SetTexture accepts a file before its pixels are resident. Keep all weather
-- assignments here so new layers use the same accounting and loading policy.
function T.supported(texture)
    return type(texture.IsObjectLoaded)=="function" and C_Timer and type(C_Timer.After)=="function"
end

function T.assign(texture,path)
    if A.countBenchmark then A.countBenchmark("Profile texture assignments",1) end
    return texture:SetTexture(path)~=false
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
local scheduled=false

function T.cancel(slot)
    waiting[slot],slot.loadChecks=nil,nil
end

local function poll()
    for slot,handler in pairs(waiting) do
        if handler.ready(slot) then
            T.cancel(slot)
            handler.publish(slot)
        elseif slot.loadChecks>=limit then
            T.cancel(slot)
            handler.expired(slot)
        else
            slot.loadChecks=slot.loadChecks+1
        end
    end
    scheduled=next(waiting)~=nil
    if scheduled then C_Timer.After(interval,poll) end
end

-- Return false for the warm path so the caller can publish synchronously.
function T.wait(slot,handler)
    if handler.ready(slot) then return false end
    waiting[slot],slot.loadChecks=handler,1
    if not scheduled then
        scheduled=true
        C_Timer.After(interval,poll)
    end
    return true
end
