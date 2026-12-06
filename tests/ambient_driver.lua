local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
dofile("tests/action_fixture.lua")(C)
local current=1434
local names={[1434]="Schlingendorntal",[1449]="Krater von Un'Goro",[1446]="Tanaris"}
C_Map={
    GetBestMapForUnit=function(u) assert(u=="player"); return current end,
    GetMapInfo=function(id)
        if names[id] then return {mapID=id,name=names[id],mapType=3} end
    end,
}
function GetRealZoneText() return names[current] end
GetZoneText=GetRealZoneText
C.day=true; C.hour=12
local A=C.load()
local R=A.runtime
local function said(word,from)
    for i=from,#C.messages do if C.messages[i]:find(word,1,true) then return true end end
end
local world=R.real
assert(R.live.ambient and R.live.ambient.humidity>=.9,"a jungle's ambient profile must reach the live driver")
C.run(36)
assert(world.condensation>.05 and world.kind=="clear" and world.rain==0 and world.fall==0)
local start=#C.messages+1
C.command("climate")
assert(said("Humidity 95%",start) and said("model",start))
local retained=world.condensation
current=1446; C.event("ZONE_CHANGED_NEW_AREA")
assert(R.live.ambient.humidity<.3 and R.live.ambient.sand>.7 and world==R.real
    and world.condensation==retained,"a zone event must change the targets and retain material")
C.run(36)
assert(world.drift>.02 and world.condensation<retained*.4 and world.sandImpact==0 and R.live.kind=="clear")
C.weather={type=3}; C.event("WEATHER_CHANGED"); C.run(5)
assert(R.live.level==1 and world.sandImpact>0 and world.kind=="sand")
C.weather={type=861}; C.event("WEATHER_CHANGED"); C.run(10)
assert(R.live.kind=="unknown" and (world.sandImpact or 0)<.004 and world.drift>0)

C.command("climate Stranglethorn")
local individual=R.sim
assert(R.mode=="test" and R.manual.ambient.humidity>=.9 and R.manual.kind=="unknown")
C.command("weather clear"); C.command("time 15:00"); C.command("humidity 37%")
assert(R.sim==individual and R.manual.ambient.humidity==.37 and R.manual.minute==900
    and R.manual.thermal==32 and R.manual.kind=="clear")
C.command("effect subtle"); C.command("weather rain"); C.command("STÄRKE STARK")
assert(R.manual.level==3 and R.manual.ambient.humidity==.37 and R.manual.ambient.sand==0)
C.command("humidity 101"); assert(R.manual.ambient.humidity==.37)
C.command("humidity 0"); assert(R.manual.ambient.humidity==0)
C.command("humidity auto")
assert(R.manual.ambient.humidity==.95 and R.live.ambient.humidity<.3,"humidity overrides must never alter catalog or live data")
C.command("humidity 88"); C.command("climate Tanaris")
assert(R.manual.ambient.humidity<.3 and R.manual.ambient.sand>.7 and R.manual.kind=="rain")
C.command("live"); assert(R.real==world and R.mode=="live" and R.live.kind=="unknown")

C.command("seed 1729"); C.command("climate-tour")
assert(R.mode=="klimawechsel" and A.period.klimawechsel==104,"the repeatable climate study must be available anywhere")
local study=R.sim
for _,t in ipairs({1,32,55,72,81,97}) do
    local m,k,n,_,day,air,place,p=A.ambientScene(t)
    local m2,k2,n2,_,day2,air2,place2,p2=A.ambientScene(t+104)
    assert(m==720 and day and m==m2 and day2 and k==k2 and n==n2 and air==air2 and place==place2 and p==p2)
    if t<48 then assert(k=="clear" and p.humidity>=.9 and n==nil)
    elseif t==72 or t==81 then assert(k=="sand" and n==(t==72 and 1 or 3) and p.sand>.7)
    else assert(k=="clear" and n==nil and p.humidity<.3) end
end
C.run(27); assert(study.condensation>.05 and study.kind=="clear")
C.run(24); assert(study.kind=="clear" and study==R.sim)
C.run(33); assert(study.kind=="sand" and study.sandImpact>.4 and study.drift>.04)
C.run(17); assert(study.kind=="clear" and study.sandImpact<.004 and study.drift>.02)
C.run(5); assert(R.sim==study and study.kind=="clear")
C.command("live"); assert(R.real==world and R.live.kind=="unknown")
print("Live-Zonenfeuchte, Kondenswasser ohne Regen, Wüstensand, echte Sandsturmmeldung und unabhängige Einzeltests geprüft.")
