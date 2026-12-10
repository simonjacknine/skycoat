local C=dofile("tests/client.lua")
local A=C.load()
local old={seed=97,episode=3,kind="snow",surfaceC=-12,sites={snow={},dust={},wet={},frost={}}}
for i=1,10 do
    old.sites.snow[i]={i/10, 123}
    old.sites.wet[i]={.9,123,"edges",.25}
end
local s=A.restoreWeatherState(old,1)
assert(math.abs(s.snow-.55)<.00001 and s.ice==.25 and s.wet==0 and s.sites==nil)
local before=s.snow
A.advanceWeather(s,720,"indoors",nil,1,1,true,23)
assert(s.snow>0 and s.snow<=before)
for i=1,40 do A.advanceWeather(s,720,"indoors",nil,1,.25,true,23) end
assert(s.snow<before and s.melt>0)
local saved=A.saveWeatherState(s)
local restored=A.restoreWeatherState(saved,1)
A.advanceWeather(restored,720,"snow",3,1,.25,true,-12)
A.advanceWeather(s,720,"snow",3,1,.25,true,-12)
for k,v in pairs(s) do assert(restored[k]==v,k) end
local dry=A.newWeatherState(2)
A.advanceWeather(dry,720,"clear",nil,1,120,true,40,{humidity=1})
assert(dry.wet==0 and dry.melt==0 and not dry.sites and not dry.condensation)
print("Compact world state migrates, thaws, restores and stays dry in tropical heat.")
