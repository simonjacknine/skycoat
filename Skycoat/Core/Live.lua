local _, A = ...
local names={Clear="clear", Rain="rain", Snow="snow", Sandstorm="sand", Miscellaneous="misc"}

local function readable(v) return not issecretvalue or not issecretvalue(v) end
function A.readIndoors(previous)
    if type(IsIndoors)=="function" then
        local ok,value=pcall(IsIndoors)
        if ok and readable(value) and type(value)=="boolean" then return value end
    end
    return previous
end

local infinity=math.huge
function A.finite(v)
    return (not issecretvalue or not issecretvalue(v)) and type(v)=="number" and v>-infinity and v<infinity
end

-- Existing per-type references can also describe descending raw scales.
function A.validCalibration(ref)
    if type(ref)~="table" or not (A.finite(ref[1]) and A.finite(ref[2]) and A.finite(ref[3])) then return false end
    return (ref[1]<ref[2] and ref[2]<ref[3]) or (ref[1]>ref[2] and ref[2]>ref[3])
end

-- Display bands only. Keep the normalized reading for the simulation.
-- Forever has no documented severity cutoffs. The 40/70 split is ours.
function A.precipitationLevel(power)
    if power==0 then return nil end
    return power<.40 and 1 or power<.70 and 2 or 3
end

function A.weatherLevel(kind, raw, calibration)
    if kind=="clear" or kind=="unknown" then return nil end
    if kind=="misc" then return 1 end
    local ref=type(calibration)=="table" and calibration[kind]
    if not A.finite(raw) then return 1,"fallback" end
    -- Forever exposes a number but does not document endpoints. Accept
    -- normalized readings immediately. Never learn a range from
    -- a single storm or reinterpret an outlier as maximum precipitation.
    if not A.validCalibration(ref) or ref.auto then
        if raw<0 or raw>1 then return 1,"fallback" end
        if kind=="rain" or kind=="snow" then return A.precipitationLevel(raw),"native" end
        if raw==0 then return nil,"native" end
        return math.ceil(3*raw),"native"
    end
    local direction=ref[3]>ref[1] and 1 or -1
    local low,mid,high=ref[1]*direction,ref[2]*direction,ref[3]*direction
    if raw*direction>=mid*.5+high*.5 then return 3,"manual" end
    if raw*direction>=low*.5+mid*.5 then return 2,"manual" end
    return 1,"manual"
end

-- A saved calibration gives three measured anchors, in either direction.
-- Preserve their exact preset powers and interpolate between them so a
-- changing shower does not snap back to just three strengths.
function A.weatherPower(kind,level,raw,source,calibration)
    if not source then return 0 end
    if source=="native" then return raw end
    if source~="manual" or (kind~="rain" and kind~="snow") then return A.levelPower(level) end
    local ref=calibration[kind]
    local rising=ref[3]>ref[1]
    local i=(raw<ref[2])==rising and 1 or 2
    local t=(raw-ref[i])/(ref[i+1]-ref[i])
    if not A.finite(t) then return A.levelPower(level) end
    if t<=0 then return A.levelPower(i) end
    if t>=1 then return A.levelPower(i+1) end
    return A.levelPower(i)*(1-t)+A.levelPower(i+1)*t
end

function A.measure(calibration, kind, level, raw)
    if not A.finite(raw) or kind=="clear" or kind=="unknown" or kind=="misc" then return false end
    local ref=calibration[kind]
    if type(ref)~="table" then ref={} end
    for i=1,3 do if i~=level and ref[i]==raw then return false end end
    local low,mid,high=ref[1],ref[2],ref[3]
    if level==1 then low=raw elseif level==2 then mid=raw else high=raw end
    if A.finite(low) and A.finite(mid) and A.finite(high)
        and not ((low<mid and mid<high) or (low>mid and mid>high)) then return false end
    ref[level],ref.auto=raw,nil
    calibration[kind]=ref
    return true
end

local function fields()
    local info=C_Weather.GetCurrentWeather()
    if not readable(info) or type(info)~="table" then return end
    local id,raw=info.type,info.intensity
    return A.finite(id) and id or nil, A.finite(raw) and raw or nil
end

function A.readWeather(calibration)
    if not C_Weather or type(C_Weather.GetCurrentWeather)~="function" then return "unknown" end
    local ok,id,raw=pcall(fields)
    if not ok then return "unknown" end
    if id and Enum and Enum.WeatherType then
        for key,kind in pairs(names) do
            if Enum.WeatherType[key]==id then
                local level,source=A.weatherLevel(kind,raw,calibration)
                return kind,level,id,raw,source
            end
        end
    end
    return "unknown",nil,id,raw
end

function A.readTime()
    local minute,day
    if type(GetGameTime)=="function" then
        local ok,h,m=pcall(GetGameTime)
        if ok and A.finite(h) and A.finite(m) and h==math.floor(h) and m==math.floor(m)
            and h>=0 and h<24 and m>=0 and m<60 then minute=60*h+m end
    end
    if C_DateAndTime and type(C_DateAndTime.IsDayTime)=="function" then
        local ok,v=pcall(C_DateAndTime.IsDayTime)
        if ok and readable(v) and type(v)=="boolean" then day=v end
    end
    return minute,day
end
