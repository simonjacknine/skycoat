local C,A,groups=dofile("tests/player_winter_fixture.lua")(6257)
local parent,anchor,profile,w,h=A.resolveWeatherProfile("player")
local driver=A.profileRenderer
assert(driver:isBound("player") or driver:bind("player",true))
local canvas=groups[1].texture.owner
local function visible(name)
    local path=name=="R03" and "Rain/PlayerR03" or "Surface/"..name
    for _,t in ipairs(canvas.textures) do
        if t.shown and t.path and t.path:find(path,1,true) then return t end
    end
end
local world=A.newWeatherState(6257)
local clock=GetTime()+5
local function draw(rate)
    clock=clock+.25
    driver:update(world,clock,clock,true,rate or 1)
    assert(driver.nextDue==math.huge)
end
local function weather(kind,temp,time)
    for _=1,time*4 do
        A.advanceWeather(world,0,kind,3,1,.25,false,temp)
        draw()
    end
end

weather("clear",-12,120)
assert(not visible("I02") and not visible("I05") and not visible("R03"),"dry frost formed a plate")
weather("rain",8,180)
assert(visible("R03") and not visible("I02"),"rain left no film")
weather("rain",-18,60)
assert(visible("I02V01Full") and visible("I05V01Intact") and world.iceplateStage=="armed")
local armed=A.saveWeatherState(world)
weather("clear",18,6)
local tile=assert(visible("I05V01Motion"))
local rest=assert(visible("I05V01Rest"))
local flight
for _,g in ipairs(groups) do if g.texture==tile then flight=g end end
assert(flight.plays==1 and flight.FlipBook.frames==24 and flight.playing)
assert(tile.x==rest.x and tile.y==rest.y and rest.w==tile.w and rest.h==tile.h)
local broken=A.saveWeatherState(world)
draw(0)
assert(not flight.playing and tile.shown)
draw(1)
flight.scripts.OnFinished()
local plays=flight.plays
assert(not tile.shown and visible("I05V01Rest"))
weather("indoors",22,13)
assert(visible("I05V01Rest") and not visible("I05V01RestFull"))
assert(visible("R03") and world.thawFilm>0)
weather("indoors",22,210)
assert(not visible("I05") and not visible("I02") and not visible("R03"))
assert(world.iceplateStage==nil)

-- Exercise both paths from the identical released rest, including rebind.
world=A.restoreWeatherState(broken,123)
draw()
assert(visible("I05V01RestFull") and not tile.shown)
local function setMass(mass,temp)
    world.ice,world.snow,world.surfaceC=mass,0,temp
    world.melt=temp>0 and .3 or 0
    A.advanceProfileEvents(world,0)
    draw()
end
setMass(.42,8)
local small=assert(visible("I05V01Rest")).path
setMass(.42,-10)
assert(visible("I05V01Rest").path==small)
setMass(.65,-10)
assert(visible("I05V01RestFull"))
setMass(.83,-10)
local repair=assert(visible("I05V01Repair")).path
world=A.restoreWeatherState(A.saveWeatherState(world),123)
draw()
assert(visible("I05V01Repair").path==repair)
setMass(1,-10)
assert(visible("I05V01Intact"))
setMass(.94,9)
assert(flight.plays==plays and not tile.shown,"released twice from the same material")
for _,control in ipairs({"iceplate","fractures"}) do
    world=A.restoreWeatherState(armed,123)
    draw()
    if control=="iceplate" then A.setProfileClassEnabled(control,false) else SkycoatDB.fractures=false end
    draw()
    assert(visible("I05V01Intact"))
    setMass(.54,18)
    assert(visible("I02V01Thaw") and visible("I05V01Thaw") and not tile.shown)
    if control=="iceplate" then A.setProfileClassEnabled(control,true) else SkycoatDB.fractures=true end
    draw()
    assert(flight.plays==plays and not tile.shown and visible("I05V01Thaw"))
end

-- True meltwater persists without a rain event and can freeze at the same spot.
world=A.newWeatherState(6257)
weather("snow",-14,160)
local snow=world.snow
weather("clear",-14,45)
assert(world.snow==snow and world.thawFilm==0 and not visible("R03"))
weather("indoors",21,15)
assert(world.wet==0 and world.thawFilm>0 and visible("S02") and visible("R03"))
local film=world.thawFilm
weather("clear",-15,18)
assert(world.ice>0 and world.thawFilm<film and visible("I02"))
weather("rain",14,160)
assert(visible("R03") and world.snow==0 and not visible("S02") and not visible("I05"))
weather("clear",14,210)
assert(not visible("R03"))
print("PlayerFrame: wet film, glaze, anchored split, melt and refreeze with no repeated release.")

-- Both scales, no gameplay-time geometry calls, no duplicate break on a
-- mid-flight option switch, and no blocked paths when motion is paused.
local layer
local files={}
local function verify(path)
    if not path:find("Surface",1,true) or files[path] then return end
    local f=assert(io.open(path:gsub("^Interface\\AddOns\\",""):gsub("\\","/"),"rb"))
    local b={f:read(18):byte(1,18)}
    local width,height=b[13]+256*b[14],b[15]+256*b[16]
    assert(b[3]==2 and b[17]==32 and b[18]==40 and f:seek("end")==18+4*width*height,path)
    f:close()
    files[path]=true
end
for _,row in ipairs(profile.layers) do
    for _,path in ipairs(row.phases) do verify(path) end
    for _,path in ipairs(row.thaw or {}) do verify(path) end
    if row.snowCover then
        local split=assert(A.profileFracture(row))
        assert(split.rebuild and #split.rebuild==3,"missing anchored snow repair")
        for _,path in ipairs(split.rebuild) do verify(path) end
        for _,stage in ipairs(split.stages) do
            for _,path in ipairs(stage.after) do verify(path) end
            for _,later in ipairs(split.stages) do
                if later.phase>=stage.phase then
                    assert(stage.after[later.phase]==later.rest,"the shoulder must grow around the same cut")
                end
            end
        end
    elseif row.class=="glaze" and row.fracture then
        layer=row
        local split=assert(A.profileFracture(row))
        verify(split.texture)
        for _,path in ipairs(split.after) do verify(path) end
        for _,path in ipairs(split.rebuild) do verify(path) end
        local keep=split.rebuild
        split.rebuild={keep[1],false}
        assert(not A.profileFracture(row))
        split.rebuild=keep
    end
end
local fileCount=0
for _ in pairs(files) do fileCount=fileCount+1 end
assert(fileCount==165,fileCount) -- Includes three shared S04 repair poses per motif.
for _,scale in ipairs({1,.75}) do
    local p=A.newProfilePlayback()
    assert(p:bind(parent,anchor,profile,w*scale,h*scale,nil,3,1))
    local lip=p.classes.glaze[2]
    local flight=lip.flight
    assert(lip.texture.x==189*scale and lip.texture.y==-10*scale)
    for _,t in ipairs({lip.texture,flight.texture}) do
        assert(t.x==lip.texture.x and t.y==lip.texture.y and t.w==32*scale and t.h==128*scale)
        for _,method in ipairs({"ClearAllPoints","GetRect","GetCenter","GetPoint","SetPoint","SetSize"}) do
            t[method]=function() error("geometry during I05") end
        end
    end
    p:setClass("glaze",.76,0,false)
    p:setClass("glaze",.74,0,true,true,false,.1,true)
    assert(flight.shown and lip.path==layer.fracture.rest and flight.group.plays==1)
    p:setClass("glaze",.33,1,true,false,false,.1,true)
    flight.group.scripts.OnFinished()
    assert(lip.path==layer.fracture.after[2] and not flight.shown)
    -- Same partial landing pose on the first warm frame in all five variants.
    local checked={}
    for seed=1,100 do
        local state={coverSeed=seed}
        p:setClass("snow",.55,0,false,false,false,.1,false,nil,state)
        local cover=p.activeCover
        checked[cover]=true
        p:setClass("snow",.54,0,true,false,false,.1,false,nil,state)
        assert(cover.path==cover.phases[7])
        p:setClass("snow",.45,0,true,false,false,.1,false,nil,state)
        assert(cover.path==cover.thaw[6] and cover.path:find("R05Thaw06"))
    end
    for _,cover in ipairs(p.snowCovers) do assert(checked[cover]) end
    p:hide()
end

-- Rebuild the same surviving bank after a real wind release. A rebind at
-- partial repair must select that state without starting the flight again.
local player=A.newProfilePlayback()
assert(player:bind(parent,anchor,profile,w,h))
local snowState=A.newWeatherState(6257)
snowState.surfaceC,snowState.coverSeed=-10,45
assert(A.unit(snowState.coverSeed,706)<.5)
local sample
for _,def in ipairs(A.profileClasses) do
    if def.id=="snow" then sample=def.sample end
end
local function snowPose(amount)
    snowState.snow=amount
    local old=snowState.snowlipBreaks
    A.advanceProfileEvents(snowState,0)
    local _,thaw,_,broken,breakAt,repair=sample(snowState)
    player:setClass("snow",amount,clock,thaw,snowState.snowlipBreaks~=old,false,.1,broken,breakAt,snowState,repair)
    return player.activeCover
end
local cover=snowPose(.79)
local split=cover.split
snowState.kind,snowState.wind="wind",.9
snowPose(.79)
assert(snowState.snowlipStage=="broken" and cover.flight.shown)
cover.flight.group.scripts.OnFinished()
player:bind(nil)
assert(player:bind(parent,anchor,profile,w,h))
assert(snowPose(.79).path==split.stages[2].rest)
snowState.kind,snowState.surfaceC,snowState.melt="indoors",12,.4
assert(snowPose(.46).path==split.stages[2].after[6])
snowState.kind,snowState.surfaceC,snowState.melt="snow",-10,0
assert(snowPose(.46).path==split.stages[2].after[6])
assert(snowPose(.84).path==split.stages[3].rest)
assert(snowPose(11/12).path==split.stages[3].rest)
assert(snowPose(11/12+1e-6).path==split.rebuild[1])
assert(snowPose(.93).path==split.rebuild[1])
assert(snowPose(.95).path==split.rebuild[2])
player:bind(nil)
assert(player:bind(parent,anchor,profile,w,h))
assert(snowPose(.95).path==split.rebuild[2] and not player.activeCover.flight.shown)
assert(snowPose(.98).path==split.rebuild[3])
assert(snowPose(1).path==cover.phases[12] and snowState.snowlipStage=="healed")
player:hide()

for _,hz in ipairs({1,60}) do
    A.profileRenderer.intervals.material=1/hz
    world=A.restoreWeatherState(armed,123)
    draw()
    clock=clock+1
    setMass(.94,9)
    assert(tile.shown)
    local before=flight.plays
    A.setProfileClassEnabled("iceplate",false)
    draw(0)
    assert(not tile.shown and visible("I05V01Intact"))
    A.setProfileClassEnabled("iceplate",true)
    draw()
    assert(not tile.shown and flight.plays==before)
    A.setProfileClassEnabled("glaze",false)
    assert(not visible("I05") and not visible("I02"))
    A.advanceWeather(world,0,"indoors",1,1,1000,false,20)
    assert(world.thawFilm==0 and not world.iceplateStage)
    A.setProfileClassEnabled("glaze",true)
end

-- Actual slash-command pipeline, including paused simulation and native motion.
C,A,groups=dofile("tests/player_winter_fixture.lua")(6257)
C.command("test night snow heavy")
C.command("temperature cold")
C.run(90,30)
canvas=assert(groups[1]).texture.owner
assert(visible("I05V01Intact"))
C.command("simulation 0")
C.command("weather clear")
C.command("temperature mild")
C.run(4,30)
assert(visible("I05V01Intact") and not visible("I05V01Motion"))
C.command("simulation 100")
for _=1,600 do
    C.advance(1/30)
    if visible("I05V01Motion") then break end
end
assert(visible("I05V01Motion"))
C.command("fractures off")
C.run(.3,30)
assert(not visible("I05V01Motion") and visible("I02"))
C.command("fractures on")
C.run(.3,30)
assert(not visible("I05V01Motion"))
