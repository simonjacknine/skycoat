local C,A,groups=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true)
local function bind(key,scale)
    local parent,anchor,profile,w,h=A.resolveWeatherProfile(key)
    local view=A.newProfilePlayback()
    assert(view:bind(parent,anchor,profile,w*scale,h*scale,nil,3))
    assert(#view.snowCovers==4,"four matching ring and header silhouettes required")
    return view
end
local ring,header=bind("minimap",1),bind("minimapHeader",1)
local function pose(view,s,broken,event)
    view:setClass("snow",s.snow,0,s.melt>0,event,false,.1,broken,s.snowlipBreakAmount,s)
    local row=view.activeCover
    for _,other in ipairs(view.snowCovers) do
        assert((other.shown==true)==(row==other),"double snow cover")
    end
    return row
end
-- The live branch must be reachable (and avoidable) for every motif.
A.runtime.mode="live"
local drops,holds={},{}
for seed=1,300 do
    local s=A.newWeatherState(seed)
    A.advanceWeather(s,0,"snow",3,1,200,false,-12)
    local row=pose(ring,s,false)
    local bar=pose(header,s,false)
    local i
    for index,cover in ipairs(ring.snowCovers) do if cover==row then i=index end end
    assert(bar==header.snowCovers[i] and not bar.split)
    local suffix=i==1 and "" or ("V%02d"):format(i)
    assert(row.path:find("S02Full"..suffix..".tga",1,true))
    assert(bar.path:find("HeaderS02Full"..suffix..".tga",1,true))
    s.snowlipBreakAmount=1
    pose(ring,s,true,true)
    if row.flight.shown then drops[i]=seed else holds[i]=seed end
    s.snow=0
    pose(ring,s,false)
    assert(not row.flight.shown)
end
for i=1,4 do assert(drops[i] and holds[i],"biased release for variant "..i) end
for _,scale in ipairs({.75,1}) do
    ring=bind("minimap",scale)
    for i=1,4 do
        for phase=7,9 do
            local s=A.newWeatherState(drops[i])
            A.advanceWeather(s,0,"snow",3,1,200,false,-12)
            s.snow=(phase-.15)/9
            local row=pose(ring,s,false)
            local split=row.split
            local stage=split.stages[phase-6]
            assert(row.path==row.phases[phase] and stage.phase==phase)
            local book=split.flipbook
            assert(row.flight.texture.x==row.texture.x+scale*book.offsetX)
            assert(row.flight.texture.y==row.texture.y+scale*book.offsetY)
            assert(row.flight.texture.w==book.width*scale and row.flight.texture.h==book.height*scale)
            s.snowlipBreakAmount=s.snow
            pose(ring,s,true,true)
            assert(row.path==stage.rest and row.flight.path==stage.texture and row.flight.shown)
            row.flight.group.scripts.OnFinished()
            assert(row.path==stage.rest and not row.flight.shown)
            for step=phase-1,1,-1 do
                s.snow,s.melt=step/9,.5
                assert(pose(ring,s,true).path==stage.after[step])
            end
            s.snow=0
            pose(ring,s,false)
        end
    end
end

-- Real event sampling, pause, independent switches, rebinding and regrowth.
A.runtime.mode="test"
local driver=A.profileRenderer
if not driver:isBound("minimap") then assert(driver:bind("minimap",true)) end
local s=A.newWeatherState(6257)
A.advanceWeather(s,0,"snow",3,1,200,false,-12)
local now=GetTime()+10
local function step(kind,mass,heat)
    s.kind,s.wind,s.snow=kind,kind=="wind" and 1 or 0,mass
    s.surfaceC,s.melt=heat and 12 or -12,heat and .7 or 0
    A.advanceProfileEvents(s,0)
    now=now+.25
    driver:update(s,now,now,true,1)
    assert(driver.nextDue==math.huge)
end
local driverPanel
local function visible(name)
    for _,tex in ipairs(driverPanel.textures) do
        if tex.shown and tex.path:find(name,1,true) then return tex end
    end
end
step("snow",1)
step("wind",1)
local flight
for _,g in ipairs(groups) do
    if g.texture.owner.parent==MinimapBackdrop and g.texture.shown and g.texture.path:find("S04",1,true) then
        flight,driverPanel=g,g.texture.owner
    end
end
assert(flight and flight.playing and visible("Rest9"))
A.setProfileFlightRate(0)
assert(not flight.playing and flight.texture.shown)
A.setProfileFlightRate(1)
assert(flight.playing)
flight.scripts.OnFinished()
local rest=visible("Rest9").path
for n=1,100 do step("clear",1) end
assert(visible("Rest9").path==rest)
step("indoors",.34,true)
assert(visible("Rest4"))
s=A.restoreWeatherState(A.saveWeatherState(s),6257)
driver:unbind("minimap")
assert(driver:bind("minimap",true))
step("clear",.34)
assert(visible("Rest4") and not flight.texture.shown)
for i,mass in ipairs({.92,.95,.98}) do
    step("snow",mass)
    assert(visible("Repair"..i),"missing snow repair "..i)
end
step("snow",1)
assert(visible("S02Full"))
local n=s.snowlipBreaks
step("wind",1)
assert(s.snowlipBreaks==n and visible("S02Full"))
step("indoors",0,true)
assert(not visible("S04"))
step("snow",1)
step("wind",1)
assert(visible("Rest9"))
A.setProfileClassEnabled("snowlip",false)
step("wind",1)
assert(not visible("S04") and visible("S02Full"))
A.setProfileClassEnabled("snowlip",true)
step("wind",1)
assert(visible("Rest9") and not visible("Motion.tga"))
step("indoors",0,true)
step("snow",.765)
SkycoatDB.fractures=false
step("wind",.765)
assert(visible("S02Grow7") and not visible("S04"))
SkycoatDB.fractures=true
step("clear",.765)
assert(visible("S02Grow7") and not visible("S04"),"a disabled release left a hole on re-enable")
step("clear",.55)
step("wind",.55)
assert(not visible("S04"),"a thinned bank released below the mature threshold")

-- A real manual weather switch must carry the same bank across both clocks.
C,A,groups=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true)
C.command("effect immersive")
C.command("seed 6257")
C.command("test night snow heavy")
C.command("temperature cold")
C.run(95,30)
for _,g in ipairs(groups) do
    if g.texture.owner.parent==MinimapBackdrop then driverPanel=g.texture.owner end
end
assert(visible("S02FullV02"))
local world=A.runtime.sim
local seed=world.coverSeed
C.command("simulation 0")
C.command("weather wind")
C.run(3,30)
assert(world.snowlipStage=="armed" and visible("S02FullV02"))
C.command("simulation 100")
C.run(.45,30)
local motion=assert(visible("S04V02Motion"))
for _,g in ipairs(groups) do if g.texture==motion then flight=g end end
assert(flight.texture==motion and flight.playing)
C.command("speed 0")
assert(not flight.playing and motion.shown)
C.command("speed 100")
flight.scripts.OnFinished()
assert(visible("S04V02Rest9"))
C.command("weather clear")
C.command("temperature mild")
C.run(20,30)
assert(visible("S04V02Rest4"))
C.command("temperature cold")
C.command("test night snow heavy")
C.run(40,30)
assert(visible("S04V02Repair") and world.coverSeed==seed)
C.run(130,30)
C.command("weather wind")
C.run(2,30)
assert(world.snowlipBreaks==1 and visible("S02FullV02") and not motion.shown)
C.command("weather rain")
C.command("temperature mild")
C.run(250,30)
assert(visible("R03") and not visible("S02") and not world.coverSeed)
C.command("live")
print("Minimap covers: four matched pairs, twelve staged splits, wind, thaw, rebind, rebuild and controls.")
