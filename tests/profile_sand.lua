local C=dofile("tests/client.lua")
local groups=dofile("tests/native_flight_fixture.lua")()
local A=C.load()
local function strip(id,count)
    local paths={}
    for i=1,count do paths[i]="Interface\\AddOns\\Skycoat\\Media\\"..id..i..".tga" end
    return paths
end
-- Only matching density banks may share a native animation clock.
local paired={class="sandstorm",point="TOP",relativePoint="TOP",x=0,y=0,width=160,height=20,
    phases=strip("Air",3),thaw=strip("Gale",3),loop={columns=2,rows=4,frames=8,seconds=1.5,byAmount=true}}
assert(A.validWeatherLayer(paired))
paired.loop.reverseWest=true
assert(A.validWeatherLayer(paired))
paired.loop.support="sand"
assert(not A.validWeatherLayer(paired),"falling grains must not reverse")
paired.loop.support=nil
paired.loop.reverseWest="true"
assert(not A.validWeatherLayer(paired))
paired.loop.reverseWest=nil
paired.class="wind"
assert(not A.validWeatherLayer(paired))
paired.class,paired.thaw="sandstorm",strip("Gale",2)
assert(not A.validWeatherLayer(paired))

for _,def in ipairs(A.profileClasses) do
    if def.id=="sandstorm" then
        local sample={dust=.5,blow=1}
        local wind,bare=def.sample(sample)
        assert(bare and def.steady(sample,wind,bare))
        sample.dust=.501
        assert(not def.steady(sample,wind,bare) and not select(2,def.sample(sample)))
        sample.blow,sample.dust=2/3,0
        assert(not select(2,def.sample(sample)))
    end
end

-- Isolate the two sand classes so a sample or texture write from any other
-- weather layer can't mask a wakeup while the storm is holding steady.
A.registerWeatherTarget("minimap",function()
    return "sand-test",MinimapBackdrop,MinimapCompassTexture,215,226
end)
A.registerWeatherProfile("minimap","sand-test",{width=215,height=226,layers={
    {class="sand",point="TOP",relativePoint="TOP",x=0,y=0,width=160,height=20,
        phases=strip("Dry",8),thaw=strip("Wet",8)},
    {class="sandstorm",point="TOP",relativePoint="TOP",x=0,y=0,width=215,height=40,
        phases=strip("Air",3),loop={columns=2,rows=4,frames=8,seconds=1.5,byAmount=true}},
}})
C.command("motion reduced")
C.command("sandstorm")
C.run(12)
local s=A.runtime.sim
local book=assert(groups[1])
local air,bank=book.texture,book.texture.owner.textures[1]
assert(s.blow>0 and bank.shown and not air.shown and book.plays==0,"a paused storm exposed its first cell")
C.command("motion normal")
C.run(3)
assert(s.kind=="sand" and air.shown and air.path=="Air1" and air.alpha<.4)
assert(book.playing and book.looping=="REPEAT" and book.scripts.OnLoop and not book.scripts.OnUpdate)
local initialRate,film=book.rate,bank.path
book.scripts.OnLoop(book)
assert(book.rate>0 and book.rate~=initialRate and bank.path==film and book.plays==1)
assert(air.sublevel>bank.sublevel,"the airborne grains must sweep across the deposit")
C.run(10)
assert(air.path=="Air2" and air.alpha>.5 and air.alpha<.7)
C.run(15)
assert(air.path=="Air3" and air.alpha==1 and book.plays==1)
assert(bank.shown and bank.path=="Dry"..math.ceil(s.dust*8))
C.run(22)
assert(s.kind=="clear" and air.shown and air.path=="Air1" and air.alpha<.32 and book.playing and bank.shown)

C.command("test day sandstorm heavy")
C.run(10)
assert(A.runtime.mode=="test" and s.kind=="sand" and air.shown and air.path=="Air3")
C.command("simulation 0")
local deposit=s.dust
C.run(5)
assert(s.dust==deposit and book.playing)
C.command("simulation 100")
C.command("speed 0")
C.run(5)
assert(s.dust>deposit and not book.playing and not air.shown and bank.shown)
C.command("motion reduced")
C.command("speed 200")
C.run(1)
assert(not book.playing and not air.shown and bank.shown)
C.command("motion normal")
C.run(1)
assert(air.shown and book.playing and book.rate>0)
-- D01 is hidden while paused. Measure the newly active gust, then check
-- that speed changes scale it in place instead of rerolling its cadence.
local doubleRate,resumeStarts=book.rate,book.plays
C.command("speed 100")
assert(book.rate*2==doubleRate and book.plays==resumeStarts)
C.command("speed 200")
assert(book.rate==doubleRate and book.plays==resumeStarts)
A.setProfileClassEnabled("sand",false)
assert(not bank.shown and air.shown)
A.setProfileClassEnabled("sand",true)
C.run(1)
A.setProfileClassEnabled("sandstorm",false)
assert(not air.shown and not book.playing and bank.shown)
A.setProfileClassEnabled("sandstorm",true)
C.run(220)
assert(air.shown and book.playing and bank.path=="Dry8")

local previous=A.countBenchmark
local writes,plays=0,book.plays
A.countBenchmark=function(key,n)
    if key=="Profile model samples" or key=="Profile texture assignments"
        or key=="Profile playback updates" then writes=writes+n end
end
for _,hz in ipairs({1,60}) do
    A.setProfileCadenceHz("fast",hz)
    A.setProfileCadenceHz("material",hz)
    C.run(3)
end
A.countBenchmark=previous
assert(writes==0 and book.plays==plays,"steady sand kept waking up")

-- A motion switch must apply immediately, even twice within a single
-- fast cadence interval with a steady storm and a stopped model clock.
A.setProfileCadenceHz("fast",1)
C.command("simulation 0")
assert(s.blow==1 and s.dust==1 and book.playing)
for _,pair in ipairs({{"motion reduced","motion normal"},{"speed 0","speed 200"}}) do
    C.command(pair[1])
    assert(not book.playing and not air.shown and bank.shown and bank.path=="Dry8")
    C.command(pair[2])
    plays=plays+1
    assert(book.plays==plays and book.playing and air.shown and air.path=="Air3")
end
C.command("simulation 100")

-- A shower only changes the finish within a mass bin. The residual mud
-- survives a weather change and dries at the remaining mass.
C.command("test day rain heavy")
C.run(1)
assert(bank.path=="Wet8" and s.dust<1)
C.command("speed 0")
assert(not air.shown and bank.shown and bank.path=="Wet8")
C.run(8)
C.command("speed 200")
assert(not air.shown and bank.path=="Wet"..math.ceil(s.dust*8))
local wet=s.dust
C.command("test day clear")
C.run(2)
assert(s.dust<wet and bank.path=="Wet"..math.ceil(s.dust*8))
C.run(35)
assert(s.dust<wet and bank.path=="Dry"..math.ceil(s.dust*8))

local sand
for _,def in ipairs(A.profileClasses) do if def.id=="sand" then sand=def end end
local desert={sand=.96}
local function advance(kind,seconds,level)
    A.advanceWeather(s,720,kind,level,1,seconds,true,30,desert)
end
advance("rain",10,3)
s=A.restoreWeatherState(A.saveWeatherState(s),1)
local mass,mud=sand.sample(s)
assert(mass==s.dust and mud)
advance("sand",1,3)
assert(s.dust>mass and select(2,sand.sample(s)),"incoming sand instantly dried the damp edge")
advance("rain",400,1)
assert(s.dust==0 and not select(2,sand.sample(s)),"light rain replenished washed sand")
advance("clear",3)
assert(s.wet>0 and s.dust==0,"wet ground spawned a fresh dust layer")
advance("clear",600)
assert(s.dust>0 and s.dust<=1/8 and s.blow==.2 and s.airWind==0)
assert(sand.steady(s,s.dust,false))
s.thawFilm=.4
assert(not sand.steady(s,s.dust,false) and select(2,sand.sample(s)),"meltwater left a dry sand bank")
deposit=s.dust
advance("indoors",4)
assert(s.dust>0 and s.dust<deposit)
advance("indoors",300)
assert(s.dust==0,"a sheltered ledge continued collecting outdoor dust")

-- Check the live route as well, including loss and recovery of outdoor
-- supply while the client continues reporting a calibrated sandstorm.
local indoors=false
function IsIndoors() return indoors end
C,A,groups=dofile("tests/player_winter_fixture.lua")(1729)
A.readZoneClimate=function() return 38,"Tanaris","map",desert end
SkycoatDB.calibration.sand={.1,.5,.9}
C.weather={type=3,intensity=.9}
C.event("ZONE_CHANGED_NEW_AREA")
C.run(4)
s=A.runtime.real
local gust
for _,g in ipairs(groups) do
    if g.texture.shown and g.texture.path=="Sand/PlayerD01Gale" then gust=g end
end
assert(gust and gust.playing and gust:IsReverse()==(s.windX<0) and s.dust<.5 and s.blow>2/3)
local starts=gust.plays
C.run(56)
assert(gust.playing and gust.plays==starts and s.dust>.8 and gust.texture.path=="Sand/PlayerD01")
deposit=s.dust
indoors=true
C.event("ZONE_CHANGED_INDOORS")
C.run(10)
assert(s.dust>0 and s.dust<deposit and not gust.playing and not gust.texture.shown)
local sheltered=s.dust
indoors=false
C.event("ZONE_CHANGED_INDOORS")
C.run(10)
assert(gust.playing and gust.texture.shown and s.dust>sheltered)
print("Sandstorm, material and motion controls, idle playback, wash-off, drying and shelter verified.")
