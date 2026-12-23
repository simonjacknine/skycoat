local C=dofile("tests/client.lua")
local groups=dofile("tests/native_flight_fixture.lua")()
local units=dofile("tests/unit_fixture.lua")(C)
local atlas="UI-HUD-UnitFrame-Player-PortraitOn"
local getAtlas=C_Texture.GetAtlasInfo
C_Texture.GetAtlasInfo=function(name)
    if name:lower()==atlas:lower() then return {width=198,height=71} end
    return getAtlas(name)
end
-- Isolate the deposit from changing precipitation and icicle loads.
SkycoatDB={player=true,profileClasses={ice=false,icefringe=false,icicle=false,glaze=false,rainfilm=false,icewind=false,
    snowslide=false,snowdrift=false,snowfall=false,meltwater=false,fog=false}}
local A=C.load()
assert(not A.hasWeatherProfile("player",atlas))
local toc=io.open("Skycoat_Palettes/Skycoat_Palettes.toc")
assert(toc,"PlayerFrame S02 palette add-on is missing")
assert(toc:read("*a"):match("## Dependencies: Skycoat"))
toc:close()
C.loadAddon("Skycoat_Palettes")
local parent,anchor,profile,w,h=A.resolveWeatherProfile("player")
assert(parent==units.player.PlayerFrameContainer and anchor==parent.FrameTexture and w==198 and h==71)
local layer=profile.layers[1]
assert(layer.class=="snow" and #layer.phases==12 and #layer.thaw==12)
assert(layer.phases[12]==layer.thaw[12],"full snow must meet the first thaw frame")
for _,series in ipairs({layer.phases,layer.thaw}) do
    for _,path in ipairs(series) do
        local file=assert(io.open(path:gsub("^Interface\\AddOns\\",""):gsub("\\","/"),"rb"))
        local header={file:read(18):byte(1,18)}
        file:close()
        assert(header[3]==2 and header[13]==0 and header[14]==1 and header[15]==128
            and header[16]==0 and header[17]==32 and header[18]==40,"expected a 256x128 TGA with alpha")
    end
end
C.command("test night snow heavy")
C.run(3,60)
assert(A.profileRenderer:isBound("player"))

local covers={}
for _,variant in ipairs(profile.layers) do
    if variant.snowCover then covers[#covers+1]=variant end
end
assert(#covers==5)
for _,variant in ipairs(covers) do
    assert(variant.snowCover==true)
    assert(#variant.phases==12 and #variant.thaw==12 and variant.phases[12]==variant.thaw[12])
    assert(#assert(A.profileFracture(variant)).stages==4)
end
local split=layer.fracture
assert(A.profileFracture(layer)==split)
for i,stage in ipairs(split.stages) do
    assert(stage.phase==i+8,"only prepared mature stages may break")
    for _,pose in ipairs(layer.phases) do assert(pose~=stage.cracked and pose~=stage.rest) end
end
assert(#split.stages==4)

local group=assert(groups[1],"the native snow break must have a bound animation")
assert(group.FlipBook and group.Alpha and not group.Translation)
assert(group.FlipBook.rows==4 and group.FlipBook.columns==8 and group.FlipBook.frames==32)
-- The detached curl rotates past the old 40-pixel margin at full mass.
assert(group.texture.x==-48*198/256 and group.texture.y==12)
assert(group.texture.w==99 and group.texture.h==99)

C.command("temperature cold")
local driver=A.profileRenderer
local world=A.runtime.sim
local now=GetTime()+1
local function draw(effectRate)
    now=now+.25
    driver:update(world,now,now,true,effectRate or 1)
end
local function leaf(name)
    return name:match("Media\\(.+)%.tga$"):gsub("\\","/")
end
local function shown(path)
    for _,texture in ipairs(group.texture.owner.textures) do
        if texture.shown and texture.path==leaf(path) then return true end
    end
end
-- Select V01 to exercise its authored growth and split phases through the driver.
for seed=1,100 do
    if A.unit(A.hash(seed,1),703)<1/#covers then
        world.coverSeed=A.hash(seed,1)
        break
    end
end
for phase=1,12 do
    world.snow=phase/12-.015
    draw()
    assert(shown(layer.phases[phase]),"no break pose may leak into ordinary growth")
end
assert(group.plays==0)
world.snow=.79
A.advanceProfileEvents(world,0)
draw()
assert(world.snowlipStage=="armed" and shown(layer.phases[10]))
for _,method in ipairs({"SetPoint","SetSize","ClearAllPoints"}) do
    group.texture[method]=function() error("geometry during left playback: "..method) end
end
world.kind,world.wind="wind",.8
A.advanceProfileEvents(world,0)
draw()
local selected=split.stages[2]
assert(group.plays==1 and shown(selected.texture),"the atlas must match growth stage 10")
assert(shown(selected.rest),"the matching attached snow must stay at the anchor")
draw()
assert(group.plays==1)
group.scripts.OnFinished()
assert(not group.texture.shown and shown(selected.rest))
world.snow=.42
draw()
assert(shown(selected.after[6]),"the remnant follows its own thaw sequence")

local saved=A.restoreWeatherState(A.saveWeatherState(world),world.seed)
assert(saved.snowlipBreakAmount==.79)
local rebound=A.newProfilePlayback()
assert(rebound:bind(parent,anchor,profile,w,h))
rebound:setClass("snow",.42,now,true,false,false,.1,true,saved.snowlipBreakAmount,saved)
assert(rebound.pool[1].path==selected.after[6] and not rebound.pool[1].flight.shown,
    "restoration must keep the original branch without replaying flight")

-- One cover follows the actual deposit, including through long cold spells.
local function frameAt(state,player)
    local _,warmth=A.profileWeatherPhase(state)
    player:setClass("snow",state.snow,100,warmth>0,false,false,.1,false,nil,state)
    local path
    for _,row in ipairs(player.pool) do
        if row.shown and row.path:find("S02",1,true) then
            assert(not path,"only one PlayerFrame snow cover may be visible")
            path=row.path
        end
    end
    return path
end
local state=A.newWeatherState(17)
A.advanceWeather(state,0,"snow",3,1,180,false,-10)
local full=assert(frameAt(state,rebound))
assert(full:find("Full",1,true))
local seen={}
for candidate=1,100 do
    local deposit=A.newWeatherState(candidate)
    A.advanceWeather(deposit,0,"snow",3,1,180,false,-10)
    local path=assert(frameAt(deposit,rebound))
    seen[assert(path:match("S02(V%d%d)"))]=true
end
for i=1,5 do assert(seen[("V%02d"):format(i)]) end
for _=1,1200 do
    A.advanceWeather(state,0,"snow",3,1,1,false,-10)
    assert(frameAt(state,rebound)==full,"cold snowfall replaced or thinned the full cover")
end
local partial=A.newWeatherState(17)
A.advanceWeather(partial,0,"snow",1,1,20,false,-10)
local light=assert(frameAt(partial,rebound))
assert(light:find("Grow",1,true))
A.advanceWeather(partial,0,"clear",1,1,600,false,-10)
assert(frameAt(partial,rebound)==light,"a partial deposit must also persist in the cold")
A.advanceWeather(partial,0,"snow",1,1,600,false,-10)
assert(frameAt(partial,rebound)==full,"light snow must finish growing the same cover")
local fresh=A.newProfilePlayback()
assert(fresh:bind(parent,anchor,profile,w,h))
local restore=A.restoreWeatherState(A.saveWeatherState(state),state.seed)
assert(frameAt(restore,fresh)==full and state.coverSeed==restore.coverSeed)
for _,kind in ipairs({"snow","clear"}) do
    A.advanceWeather(restore,0,kind,1,1,600,false,-10)
    assert(frameAt(restore,fresh)==full and restore.melt==0)
end
A.advanceWeather(restore,0,"clear",3,1,5,false,16)
assert(restore.coverSeed==state.coverSeed and restore.melt>0)
assert(frameAt(restore,fresh):find("Thaw",1,true))
A.advanceWeather(restore,0,"clear",3,1,1000,false,16)
assert(restore.snow==0 and not restore.coverSeed and not frameAt(restore,fresh))
A.advanceWeather(restore,0,"snow",3,1,5,false,-10)
assert(restore.coverSeed~=state.coverSeed and frameAt(restore,fresh):find("Grow",1,true))

-- Wind can release a mature live cover only on its seeded branch. Restore
-- a broken rest without replaying the native animation.
A.runtime.mode="live"
local released,retained=false,false
for candidate=1,100 do
    local roll=A.hash(candidate,1)
    local idx=1+math.floor(#covers*A.unit(roll,703))
    local weather={seed=candidate,coverSeed=roll,snow=1}
    fresh:setClass("snow",1,100,false,false,false,.1,false,nil,weather)
    fresh:setClass("snow",1,100,false,true,false,.1,true,1,weather)
    local row=fresh.pool[idx]
    if A.unit(roll,706)<.5 then
        assert(row.flight.shown and row.selectedSplit==row.split.stages[4])
        weather.snow=0
        frameAt(weather,fresh)
        assert(not row.flight.shown,"complete thaw must retire the previous fragment")
        released=true
    else
        assert(not row.flight.shown and row.path==row.phases[12])
        retained=true
    end
    if released and retained then break end
end
assert(released and retained)

-- Carry the last visible motif across the upgrade, and only its own fracture.
local legacy=A.saveWeatherState(world)
local interval=12+8*A.unit(17,701)
legacy.version,legacy.coverSeed,legacy.coverTime=3,17,4.5*interval
legacy.coverBreakTime=legacy.coverTime
local migrated=A.restoreWeatherState(legacy,world.seed)
assert(migrated.coverSeed==A.hash(17,2) and migrated.snow==world.snow)
assert(migrated.snowlipBreakAmount==.79 and not migrated.coverTime and not migrated.coverBreakTime)
legacy.coverBreakTime=1.5*interval
assert(not A.restoreWeatherState(legacy,world.seed).snowlipBreakAmount)
legacy.version=2
legacy.coverBreakTime=legacy.coverTime
assert(not A.restoreWeatherState(legacy,world.seed).snowlipBreakAmount)

-- Exercise renderer cadence and the existing class switch on the native target.
local function drawnCoverCount()
    local count=0
    for _,texture in ipairs(group.texture.owner.textures) do
        if texture.shown and texture.path and texture.path:find("S02",1,true) then count=count+1 end
    end
    return count
end
world.kind,world.snow,world.snowlipStage="snow",1,nil
world.surfaceC=-10
draw()
local updates=0
local countBenchmark=A.countBenchmark
A.countBenchmark=function(name)
    if name=="Profile playback updates" then updates=updates+1 end
end
for _,hz in ipairs({1,60}) do
    A.setProfileCadenceHz("material",hz)
    for _=1,120 do
        A.advanceWeather(world,0,"snow",3,1,.25,false,-10)
        draw()
        assert(drawnCoverCount()==1 and shown(layer.phases[12]))
    end
end
A.countBenchmark=countBenchmark
assert(updates==0,"a settled cover must not schedule recurring playback")
A.setProfileClassEnabled("snow",false)
assert(drawnCoverCount()==0)
local hidden=A.restoreWeatherState(A.saveWeatherState(saved),saved.seed)
A.advanceWeather(hidden,0,"indoors",1,1,600,false,20)
assert(hidden.snow==0 and not hidden.coverSeed and not hidden.snowlipStage and not hidden.snowlipBreakAmount)
A.setProfileClassEnabled("snow",true)
draw()
assert(drawnCoverCount()==1)

-- At 0% effect speed only native motion pauses. A frozen simulation clock
-- keeps the currently painted cover even when the renderer is still sampled.
local before
for _,texture in ipairs(group.texture.owner.textures) do
    if texture.shown and texture.path:find("S02",1,true) then before=texture.path end
    for _,method in ipairs({"SetPoint","SetSize","ClearAllPoints"}) do
        texture[method]=function() error("geometry during snow playback: "..method) end
    end
end
assert(before)
for i=1,20 do
    draw(0)
    assert(drawnCoverCount()==1)
end
local same
for _,texture in ipairs(group.texture.owner.textures) do
    if texture.shown and texture.path==before then same=true end
end
assert(same,"effect speed and cadence must not advance the material clock")
