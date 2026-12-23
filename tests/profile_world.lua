local C=dofile("tests/client.lua")
local A=C.load()
local old={seed=97,episode=3,kind="snow",surfaceC=-12,sites={snow={},dust={},wet={},frost={}}}
for i=1,10 do
    old.sites.snow[i]={i/10, 123}
    old.sites.wet[i]={.9,123,"edges",.25}
end
local s=A.restoreWeatherState(old,1)
assert(math.abs(s.snow-.55)<.00001 and s.ice==.25 and s.wet==0 and s.sites==nil)
old.kind,old.rain="rain",.9
for i=1,10 do old.sites.wet[i]={.02,123,"edges",.8} end
local frozenRain=A.restoreWeatherState(old,1)
assert(math.abs(frozenRain.wet-.02)<.00001 and math.abs(frozenRain.ice-.8)<.00001
    and frozenRain.rain==.9,"migration turned airborne rain into an extra surface film")
local damaged=A.restoreWeatherState({seed=97,episode=1e307,icicleBreaks=1e307,kind="snow",snow=.42},1)
A.advanceWeather(damaged,720,"clear",nil,1,0,true,-12)
assert(A.finite(damaged.pattern) and A.finite(damaged.windBearing) and damaged.snow==.42
    and damaged.icicleBreaks+1>damaged.icicleBreaks,"unusable saved counters poisoned live weather")
local absent=A.restoreWeatherState({seed=97,kind="snow",snow=.42},1)
assert(absent.snow==.42 and absent.episode==1 and A.finite(absent.pattern),
    "a missing episode discarded otherwise valid saved deposits")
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
-- The live clock can settle a sleeping surface in one long step. A warm
-- metal rim must still melt the flakes landing throughout that interval.
local function warmSnow(step)
    local world=A.newWeatherState(29)
    A.advanceWeather(world,720,"clear",nil,1,300,true,12)
    for _=1,900/step do A.advanceWeather(world,720,"snow",3,1,step,true,12) end
    return world
end
local awake,sleeping=warmSnow(.25),warmSnow(900)
assert(awake.snow<.03 and math.abs(sleeping.snow-awake.snow)<.002
    and sleeping.fall==1 and sleeping.melt>.1 and sleeping.wet==0,
    "catch-up snowfall left a snowbank on a warm surface")
-- Cold snow builds at the precipitation rate, even after the weather
-- lightens below the existing depth. Catch-up must give the same deposit.
local light,heavy=A.newWeatherState(29),A.newWeatherState(29)
A.advanceWeather(light,720,"snow",1,1,20,true,-12)
A.advanceWeather(heavy,720,"snow",3,1,20,true,-12)
assert(light.snow>0 and light.snow<heavy.snow*.8)
assert(math.abs(heavy.snow-(1-math.exp(-.065*20)))<1e-10,"heavy timing changed")
local deep,seed=heavy.snow,heavy.coverSeed
local resumed=A.restoreWeatherState(A.saveWeatherState(heavy),1)
for _=1,80 do A.advanceWeather(heavy,720,"snow",1,1,.25,true,-12) end
A.advanceWeather(resumed,720,"snow",1,1,20,true,-12)
assert(heavy.snow>deep and math.abs(heavy.snow-resumed.snow)<1e-10)
assert(heavy.coverSeed==seed and heavy.melt==0 and heavy.thawFilm==0)
local held=heavy.snow
A.advanceWeather(heavy,720,"snow",1,0,1200,true,-12)
assert(heavy.snow==held and heavy.fall==0,"zero gain changed the frozen deposit")
A.advanceWeather(light,720,"snow",1,1,1200,true,-12)
assert(light.snow==1 and light.melt==0,"sustained light snowfall stopped growing")
A.advanceWeather(light,720,"clear",nil,1,300,true,20)
assert(light.snow==0 and not light.coverSeed and light.melt==0 and light.thawFilm==0)
local desert={sand=.96}
local dune=A.newWeatherState(31)
A.advanceWeather(dune,720,"clear",nil,1,1800,true,36,desert)
assert(dune.dust>0 and dune.dust<=1/8 and dune.blow==.2 and dune.airWind==0,
    "calm desert weather built a full sandstorm deposit")
A.advanceWeather(dune,720,"sand",3,1,90,true,36,desert)
local settled=dune.dust
A.advanceWeather(dune,720,"rain",3,1,10,true,36,desert)
assert(dune.dust>0 and dune.dust<settled,
    "rain in a sandy zone continued building the storm deposit")
A.advanceWeather(dune,720,"rain",3,1,80,true,36,desert)
assert(dune.dust<.001,"heavy rain must wash away the storm deposit")
print("Compact world state migrates, thaws, restores and stays dry in tropical heat.")
