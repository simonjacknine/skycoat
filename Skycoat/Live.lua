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

-- References are explicitly taken in the live client for this one weather type.
-- The Forever export supplies neither endpoints nor thresholds for intensity.
function A.validCalibration(ref)
    if type(ref)~="table" or not (A.finite(ref[1]) and A.finite(ref[2]) and A.finite(ref[3])) then return false end
    return (ref[1]<ref[2] and ref[2]<ref[3]) or (ref[1]>ref[2] and ref[2]>ref[3])
end
function A.weatherLevel(kind, raw, calibration)
    if kind=="clear" or kind=="unknown" then return nil end
    local ref=type(calibration)=="table" and calibration[kind]
    if not A.finite(raw) or not A.validCalibration(ref) then return 1 end
    local direction=ref[3]>ref[1] and 1 or -1
    local low,mid,high=ref[1]*direction,ref[2]*direction,ref[3]*direction
    if raw*direction>=mid*.5+high*.5 then return 3 end
    if raw*direction>=low*.5+mid*.5 then return 2 end
    return 1
end

function A.measure(calibration, kind, level, raw)
    if not A.finite(raw) or kind=="clear" or kind=="unknown" then return false end
    local ref=calibration[kind]
    if type(ref)~="table" then ref={} end
    for i=1,3 do if i~=level and ref[i]==raw then return false end end
    local low,mid,high=ref[1],ref[2],ref[3]
    if level==1 then low=raw elseif level==2 then mid=raw else high=raw end
    if A.finite(low) and A.finite(mid) and A.finite(high)
        and not ((low<mid and mid<high) or (low>mid and mid>high)) then return false end
    ref[level]=raw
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
            if Enum.WeatherType[key]==id then return kind,A.weatherLevel(kind,raw,calibration),id,raw end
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
