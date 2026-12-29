-- Raw readings on either side of a threshold can have the same UI label.
local indoors=false
function IsIndoors() return indoors end
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257)
local l,s=A.runtime.live,A.runtime.real
local place="Elwynn Forest"
A.readZoneClimate=function()
    return 32,place,"name",assert(A.climateCatalog.ambientByName[place])
end
local function weather(id,raw)
    C.weather={type=id,intensity=raw}
    C.event("WEATHER_CHANGED")
    C.run(9)
end
local function visible(prefix)
    for _,frame in ipairs(C.frames) do
        for _,t in ipairs(frame.textures or {}) do
            if t.shown and t.path and t.path:find(prefix,1,true)==1 then return true end
        end
    end
    return false
end
for id=1,2 do
    local high=id==1 and 1 or .62
    for _,row in ipairs({{.4999,0},{.5,.32},{.7999,.32},{.8,high},{1,high},{0,0}}) do
        weather(id,row[1])
        assert(l.power==row[1] and s.airWind==row[2],id.." at "..row[1])
        assert(visible("Rain/PlayerW01")==(row[2]>0))
        assert(s.charge==0 and not visible("Rain/PlayerW02"))
    end
end

for _,power in ipairs({.1,.4999,.5,.7999,.8,1,0}) do
    weather(3,power)
    assert(s.airWind==0 and s.blow==power and not visible("Rain/PlayerW01"))
    assert(visible("Sand/PlayerD01")==(power>0))
end

-- A dry desert supplies light D01 and P1 without W01, fog or a storm.
C.command("test day clear")
C.command("climate Gadgetzan")
C.run(10)
local sim=A.runtime.sim
assert(sim.dust>0 and sim.dust<1/8 and sim.airWind==0 and sim.blow==.2)
assert(sim.kind=="clear" and sim.wind==0 and sim.charge==0 and sim.mist==0)
assert(not visible("Rain/PlayerW01") and visible("Sand/PlayerD02P1") and visible("Sand/PlayerD01Light"))
assert(not visible("Sand/PlayerD01Spill"))
A.setProfileClassEnabled("wind",false)
C.run(.5)
assert(visible("Sand/PlayerD01Light") and visible("Sand/PlayerD02P1"))
A.setProfileClassEnabled("wind",true)
A.setProfileClassEnabled("sandstorm",false)
C.run(.5)
assert(not visible("Rain/PlayerW01") and not visible("Sand/PlayerD01") and visible("Sand/PlayerD02P1"))
A.setProfileClassEnabled("sandstorm",true)
C.command("test day wind moderate")
C.run(8)
assert(visible("Rain/PlayerW01") and not visible("Sand/PlayerD01"))
C.command("test day sandstorm moderate")
C.run(.25)
assert(not visible("Rain/PlayerW01") and visible("Sand/PlayerD01"))
C.command("live")
for _,name in ipairs({"Tanaris","Gadgetzan","Silithus"}) do
    place=name
    for id=0,3 do
        weather(id,0)
        assert(s.airWind==0 and s.blow==.2 and s.charge==0)
    end
end
weather(3,.8)
assert(s.airWind==0 and s.blow==.8 and s.dust>1/8)
weather(0,0)
assert(s.airWind==0 and s.blow==.2)
indoors=true
C.event("ZONE_CHANGED_INDOORS")
C.run(10)
assert(s.airWind==0 and s.blow==0 and l.kind=="indoors")
indoors=false
place="Elwynn Forest"
weather(0,0)
assert(s.airWind==0 and s.blow==0)

local desert=A.climateCatalog.ambientByName.Gadgetzan
local previous=0
for _,power in ipairs({0,.12,.13,.2,.4,.5,.8,1}) do
    local a=A.newWeatherState(1)
    A.advanceWeather(a,720,"sand",nil,1,10,true,33,desert,power)
    assert(a.dust>=previous,"more airborne sand slowed the initial buildup")
    previous=a.dust
end
for _,kind in ipairs({"clear","rain","snow","sand","indoors","unknown","misc"}) do
    local a=A.newWeatherState(1)
    A.advanceWeather(a,720,kind,nil,1,3600,true,33,desert,0)
    local calm=kind~="indoors" and kind~="unknown" and kind~="misc"
    assert(a.dust==(calm and 1/8 or 0) and a.airWind==0)
    assert(a.blow==(calm and .2 or 0) and not A.sandSlideReady(a))
end
for _,kind in ipairs({"rain","snow"}) do
    local a=A.newWeatherState(1)
    A.advanceWeather(a,720,kind,1,1,60,true,32,desert,.49)
    assert(a.airWind==0 and a.dust==0 and a.blow==0)
end
print("Live wind thresholds, calm deserts, class gating, indoor shelter and zone transitions passed.")
