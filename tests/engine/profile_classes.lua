local function loadClasses()
    return dofile("tests/client.lua").load()
end
local A=loadClasses()
local classes={}
for _,class in ipairs(A.profileClasses) do classes[class.id]=class end
for _,id in ipairs({"rain","snow","snowfall","ice","storm","sand","sandstorm","fog","lightning","meltwater","rainfilm","wind","icicle"}) do
    assert(classes[id] and A.profileClassEnabled(id),id.." should be available on a fresh install")
end

local s=A.newWeatherState(1729)
local function weather(kind,temperature,seconds,ambient)
    for _=1,seconds*4 do A.advanceWeather(s,720,kind,3,1,.25,true,temperature,ambient) end
end
local function sample(id)
    local amount,thaw=classes[id].sample(s)
    assert(type(amount)=="number" and amount>=0 and amount<=1 and type(thaw)=="boolean",id)
    return amount,thaw
end
weather("clear",29,30,{humidity=1})
assert(s.wet==0,"warm ambient humidity must leave the prepared model dry")
for id in pairs(classes) do assert(sample(id)==0,"humid, warm metal activated "..id) end
weather("rain",10,10)
assert(sample("rain")>0 and sample("meltwater")==0 and sample("storm")==0)
assert(sample("rainfilm")>0 and sample("runoff")>0)
weather("wind",10,10)
assert(sample("rain")==0 and sample("wind")>0 and sample("rainfilm")>0,
    "wind-only weather must preserve draining rainwater")
weather("storm",10,10)
SkycoatDB.blitz=true
assert(sample("storm")>0 and sample("lightning")>0)
SkycoatDB.reduced=true
assert(sample("storm")>0 and sample("lightning")==0)
SkycoatDB.reduced,SkycoatDB.blitz=false,false
assert(sample("lightning")==0)
weather("sand",18,16)
assert(sample("sand")>0 and sample("sandstorm")>0)
weather("clear",18,20)
assert(sample("sand")>0 and sample("sandstorm")==0,"settled sand should outlast the storm")
weather("fog",14,10)
assert(sample("fog")>0)
s=A.newWeatherState(29)
weather("clear",40,20)
weather("snow",40,1)
assert(sample("snowfall")>0 and sample("snow")<.001,"airborne snow can cross warm metal before a deposit forms")
s=A.newWeatherState(29)
weather("snow",0,60)
assert(s.snow>.9 and s.ice==0 and s.frost==0)
assert(sample("ice")>0 and sample("ice")<.5 and sample("glaze")==0,
    "snow on unfrozen metal needs a thin rim without a breakable plate")
A.setProfileClassEnabled("snow",false)
assert(sample("ice")==0)
A.setProfileClassEnabled("snow",true)
weather("clear",20,90)
assert(sample("ice")==0 and sample("snow")==0,"contact survived its snow")
s=A.newWeatherState(29)
weather("clear",-12,20)
assert(sample("ice")>0 and sample("snow")==0,"rime can grow without precipitation")
weather("snow",-12,18)
local snow,thaw=sample("snow")
assert(snow>0 and not thaw and sample("meltwater")==0)
weather("clear",12,5)
local remain,thawing=sample("snow")
assert(remain>0 and thawing and sample("meltwater")>0 and sample("rain")==0)
assert(select(2,sample("ice")),"melting bonded ice must use thaw phases")
weather("snow",-20,2)
local refrozen,stillThawing=sample("snow")
assert(s.surfaceC<0 and s.melt>0 and refrozen>0 and not stillThawing,
    "return to cold accumulation even while the last meltwater drains")

-- A loading screen blends the last mapped temperature with the new weather
-- cue. All frozen palettes must follow the material's actual direction.
s=A.newWeatherState(29)
weather("snow",-12,60)
s.icicle=.5
local frozenSnow=s.snow
weather("clear","unlocated",12)
assert(s.surfaceC<0 and s.snow<frozenSnow and s.melt>0)
assert(select(2,sample("snow")) and select(2,sample("ice")) and select(2,sample("icicle")),
    "thawing deposits used growth artwork while the map was unavailable")
assert((classes.icicle.advance(s,.25) or 0)>0 and s.icicle<.5,
    "a pendant grew while the other deposits were thawing")
s=A.newWeatherState(29)
weather("rain",30,60)
weather("snow","unlocated",10)
assert(s.surfaceC>0 and s.ice>0 and s.melt>0)
assert(not select(2,sample("snow")) and not select(2,sample("ice")),
    "a refreezing surface kept thaw artwork from the previous climate")

local changes={}
function A.profileClassChanged(id,enabled)
    assert(A.profileClassEnabled(id)==enabled,"apply the setting before notifying playback")
    changes[#changes+1]=id
end
A.setProfileClassEnabled("rain",false)
A.setProfileClassEnabled("rain",false)
assert(#changes==1 and changes[1]=="rain" and A.profileClassEnabled("storm"))
local custom={id="pollen",label="Pollen",category="gentle",sample=function() return .25,false end}
A.registerProfileClass(custom)
assert(A.profileClasses[#A.profileClasses]==custom and A.profileClassEnabled("pollen"))
assert(#changes==2 and changes[2]=="pollen","waiting profile layers must wake for a newly registered class")
assert(not pcall(A.registerProfileClass,custom),"a repeated class must not add another switch")
assert(not pcall(A.registerProfileClass,{id="badEvent",category="fast",label="Invalid event",
    sample=custom.sample,advance=true}),"a malformed model callback should fail at registration")
A.setProfileClassEnabled("pollen",false)
A=loadClasses()
A.registerProfileClass(custom)
assert(not A.profileClassEnabled("pollen") and not A.profileClassEnabled("rain"),"disabled classes survive reload")
A.setProfileClassEnabled("pollen",true)
assert(A.profileClassEnabled("pollen") and not A.profileClassEnabled("rain"))
print("Profile classes sample weather and thermal deposits independently and persist custom switches.")
