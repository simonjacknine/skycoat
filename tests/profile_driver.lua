local C=dofile("tests/client.lua")
SkycoatDB={minimap=false,tracker=false,player=false,target=false,actionbar=false,xp=true,next=false,nextbar=false}
local A=C.load()
local R=A.runtime
assert(A.registerWeatherProfile and A.profileCadenceHz,"prepared profiles must be wired into the live addon")

-- Keep the regular XP driver, skin resolver and renderer. These two test paths
-- stand in for approved artwork, which is tracked separately in #5.
local owner=C.native(UIParent,"Frame",200,80,100,20)
local anchor=C.native(owner,"Texture",200,80,100,20)
local resolutions,legacy=0,0
local resolve=A.resolveEdges
function A.resolveEdges(key,...)
    if key=="xp" then legacy=legacy+1 end
    return resolve(key,...)
end
A.registerWeatherTarget("xp",function()
    resolutions=resolutions+1
    return "test-skin",owner,anchor,anchor.w,anchor.h
end)
local base="Interface\\AddOns\\Skycoat\\Media\\"
local phases={base.."OverBank1.tga",base.."OverBank2.tga"}
local function layer(class,seconds)
    return {class=class,point="TOP",relativePoint="TOP",x=0,y=0,width=50,height=10,
        phases=phases,frameSeconds=seconds}
end
local profile={width=100,height=20,layers={layer("snow"),layer("rain",.09)}}
C.command("test night snow heavy")
C.run(.75,60)
assert(legacy==0 and R.edges==nil,"missing profile must leave the XP bar bare")
local calls={}
local snowAmount=.8
for _,def in ipairs(A.profileClasses) do
    if def.id=="rain" or def.id=="snow" then
        local id=def.id
        def.sample=function()
            calls[id]=(calls[id] or 0)+1
            return id=="snow" and snowAmount or .8,false
        end
    end
end
local playCalls = {}
local newPlayback = A.newProfilePlayback
A.newProfilePlayback = function()
    local player = newPlayback()
    local set = player.setClass
    player.setClass = function(self, id, ...)
        playCalls[id] = (playCalls[id] or 0) + 1
        return set(self, id, ...)
    end
    return player
end
A.registerWeatherProfile("xp","test-skin",profile)
C.run(1,120)
local frame
for _,f in ipairs(C.frames) do
    if f.parent==owner and f.textures and #f.textures==2 then frame=f end
end
assert(frame and frame.textures[1].shown and frame.textures[2].shown,"normal driver must display a registered profile")
local snow,rain=unpack(frame.textures)
local writes={snow=0,rain=0}
for i,row in ipairs({snow,rain}) do
    local id=i==1 and "snow" or "rain"
    local set=row.SetTexture
    row.SetTexture=function(self,path) writes[id]=writes[id]+1; return set(self,path) end
end
local reads=resolutions
local legacyLayout, geometryReads = A.inspectUI, 0
A.inspectUI=function(...)
    geometryReads=geometryReads+1
    return legacyLayout(...)
end
A.setProfileCadenceHz("fast",5)
C.event("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW",1)
local rainCalls, snowCalls = playCalls.rain, playCalls.snow
local counters = {}
A.countBenchmark=function(name,n) counters[name]=(counters[name] or 0)+n end
C.run(2,120)
assert(resolutions==reads and legacy==0,"playback must never resolve an anchor or run the old XP layout")
assert(playCalls.rain-rainCalls==10 and playCalls.snow==snowCalls,"ten rain ticks, zero static snow ticks")
assert(counters["Profile playback updates"]==10 and counters["Profile model samples"]>0)
assert(not counters["Profile resolutions"] and counters["Profile texture assignments"]==writes.rain)
A.countBenchmark=nil
assert(geometryReads==0,"profile-only playback must put the legacy layout poller to sleep")
assert(writes.snow==0 and writes.rain>0 and writes.rain<=10,"5 Hz must bound only the moving family")
local held=playCalls.snow
for step=1,5 do
    snowAmount=.8-step*.04
    C.run(.12,120)
end
assert(playCalls.snow==held,"a changing mass inside one static phase must bypass layer playback")
snowAmount=.5
C.run(.2,120)
assert(playCalls.snow==held+1 and snow.path=="OverBank1","crossing the phase boundary must draw exactly once")
snowAmount=.8
C.run(.2,120)
writes.snow=0
A.setProfileClassEnabled("rain",false)
assert(not rain.shown and snow.shown,"class disable must immediately hide only that class")
local samples=calls.rain
C.run(.6,120)
assert(calls.rain==samples and writes.snow==0,"disabled classes must stop sampling")
A.setProfileClassEnabled("rain",true)
C.run(.25,120)
assert(rain.shown and calls.rain>samples)
C.command("speed 0")
local still=writes.rain
C.run(.8,120)
assert(rain.shown and writes.rain==still and A.profileCadenceHz("fast")==5)
C.command("speed 200")
rainCalls=playCalls.rain
C.run(1,120)
assert(playCalls.rain-rainCalls==5,"double playback speed must retain five scheduled updates per second")
assert(writes.rain>still and writes.rain-still<=6 and A.profileCadenceHz("fast")==5)
C.command("off")
assert(not rain.shown and not snow.shown)
C.command("on")
C.run(.25,120)
assert(rain.shown and snow.shown,"turning Skycoat back on must reattach existing profiles")
A.registerWeatherProfile("xp","test-skin",nil)
C.run(.4,60)
assert(not rain.shown and not snow.shown and legacy==0,"unregister must retire the old overlay")
-- An independently loaded addon only has access to the public API. Two new
-- targets share one model sample and acquire a class registered after the art.
local api = assert(SkycoatWeatherProfiles)
local extra = C.native(UIParent,"Frame",300,80,100,20)
local extraArt = C.native(extra,"Texture",300,80,100,20)
local extraProfile = {width=100,height=20,layers={layer("powder")}}
api.RegisterTarget("runeLeft",function() return "one",owner,anchor,100,20 end)
api.RegisterTarget("runeRight",function() return "one",extra,extraArt,100,20 end)
api.RegisterProfile("runeLeft","one",extraProfile)
api.RegisterProfile("runeRight","one",extraProfile)
C.run(.3,120)
local sampled = {}
api.RegisterClass({id="powder",label="Powder",category="material",sample=function()
    assert(not sampled[C.clock],"multiple surfaces must share their class's current model sample")
    sampled[C.clock]=true
    return .8,false
end})
C.run(.5,120)
assert(next(sampled) and playCalls.powder==2,"each stationary target only needs its initial phase")
api.RegisterTarget("runeRight",nil)
local before=playCalls.powder
api.Invalidate("runeLeft")
C.run(.3,120)
assert(playCalls.powder==before,"same binding must preserve the visible phase")
api.RegisterTarget("runeLeft",nil)
-- Binding a second HUD surface between category ticks should draw only its
-- new strip and preserve the deadline shared by the existing subscribers.
local joined={width=100,height=20,layers={layer("rain",.09)}}
A.setProfileCadenceHz("fast",1)
api.RegisterTarget("runeLeft",function() return "one",owner,anchor,100,20 end)
api.RegisterProfile("runeLeft","one",joined)
api.RegisterTarget("runeRight",function() return "one",extra,extraArt,100,20 end)
api.RegisterProfile("runeRight","one",joined)
local driver=A.profileRenderer
assert(driver:bind("runeLeft",true))
local state={seed=123,kind="rain",episode=1,rain=1}
driver:update(state,20,0,true,1)
local beforeJoin=playCalls.rain
assert(driver:bind("runeRight",true))
driver:update(state,20.1,.1,true,1)
assert(playCalls.rain==beforeJoin+1 and driver.nextDue==21,
    "a new subscriber repainted an existing target or postponed its 1 Hz deadline")
print("Prepared profiles use shared model samples, independent clocks and event-driven layouts.")
