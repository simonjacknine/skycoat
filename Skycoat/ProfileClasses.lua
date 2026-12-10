local _,A=...
local min,max=math.min,math.max
local byID={}
A.profileClasses={}

function A.registerProfileClass(def)
    assert(type(def)=="table" and type(def.id)=="string" and def.id:match("^[%a][%w_]*$")
        and not byID[def.id],"duplicate or invalid profile class id")
    assert(type(def.label)=="string" and def.label~="" and type(def.category)=="string"
        and def.category~="" and type(def.sample)=="function","invalid profile class definition")
    byID[def.id]=def
    A.profileClasses[#A.profileClasses+1]=def
    if A.addProfileClassOption then A.addProfileClassOption(def) end
    if A.profileClassChanged then A.profileClassChanged(def.id,A.profileClassEnabled(def.id)) end
end

function A.profileClassEnabled(id)
    local saved=type(SkycoatDB)=="table" and SkycoatDB.profileClasses
    return type(saved)~="table" or saved[id]~=false
end

function A.setProfileClassEnabled(id,enabled)
    assert(byID[id] and type(enabled)=="boolean","invalid profile class setting")
    if A.profileClassEnabled(id)==enabled then return end
    if type(SkycoatDB)~="table" then SkycoatDB={} end
    if type(SkycoatDB.profileClasses)~="table" then SkycoatDB.profileClasses={} end
    SkycoatDB.profileClasses[id]=enabled
    if A.profileClassChanged then A.profileClassChanged(id,enabled) end
    if A.refreshOptions then A.refreshOptions() end
end

local function channel(key)
    return function(s) return min(1,max(0,s[key] or 0)),false end
end
local function frozen(s,mass)
    -- Meltwater drains for a while after the surface freezes again.
    local thaw=mass>0 and (s.melt or 0)>0
    if thaw then
        if s.surfaceC then
            thaw=s.surfaceC>0
        else
            thaw=(s.cold or 0)<.42
        end
    end
    return min(1,max(0,mass)),thaw
end
local function add(id,label,category,sample)
    A.registerProfileClass({id=id,label=label,category=category,sample=sample})
end

-- Wet film can also come from humidity. Only falling rain and actual melt
-- supply the two water classes. Settled deposits survive changes of weather.
add("rain","Rain","fast",channel("rain"))
add("snow","Settled snow","material",function(s) return frozen(s,s.snow or 0) end)
add("snowfall","Falling snow","fast",channel("fall"))
add("ice","Ice and frost","material",function(s) return frozen(s,max(s.frost or 0,s.ice or 0)) end)
add("meltwater","Meltwater","material",channel("melt"))
add("storm","Storm","fast",channel("charge"))
add("sand","Settled sand","material",function(s) return min(1,max(0,s.dust or 0,s.drift or 0)),false end)
add("sandstorm","Sandstorm","fast",channel("blow"))
add("fog","Fog","gentle",channel("mist"))
add("lightning","Lightning","flash",function(s)
    if s.kind=="storm" and SkycoatDB and SkycoatDB.blitz and not SkycoatDB.reduced then
        return min(1,max(0,s.charge or 0)),false
    end
    return 0,false
end)
