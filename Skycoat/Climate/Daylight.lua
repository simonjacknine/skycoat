local _, A = ...
local smooth=A.smooth

-- Realm minutes drive the artistic twilight stops. The native daylight flag
-- gently biases the mixing weights and can carry the palette on its own.
function A.light(minute, isDay)
    if not minute then
        return 0, isDay == true and 1 or 0, 0, isDay == false and 1 or 0
    end
    local m, dawn, day, dusk, moon = minute%1440, 0, 0, 0, 0
    if m<270 or m>=1350 then moon=1
    elseif m<390 then dawn=smooth((m-270)/120); moon=1-dawn
    elseif m<540 then day=smooth((m-390)/150); dawn=1-day
    elseif m<990 then day=1
    elseif m<1170 then dusk=smooth((m-990)/180); day=1-dusk
    else moon=smooth((m-1170)/180); dusk=1-moon end
    if isDay~=nil then
        local native = .12
        dawn,day,dusk,moon = dawn*(1-native),day*(1-native),dusk*(1-native),moon*(1-native)
        if isDay then day=day+native else moon=moon+native end
    end
    return dawn, day, dusk, moon
end

function A.sun(minute, isDay)
    local dawn, day, dusk = A.light(minute, isDay)
    return .33*dawn + day + .17*dusk
end
