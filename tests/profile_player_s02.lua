local C=dofile("tests/client.lua")
local groups=dofile("tests/native_flight_fixture.lua")()
local units=dofile("tests/unit_fixture.lua")(C)
local atlas="UI-HUD-UnitFrame-Player-PortraitOn"
local getAtlas=C_Texture.GetAtlasInfo
C_Texture.GetAtlasInfo=function(name)
    if name:lower()==atlas:lower() then return {width=198,height=71} end
    return getAtlas(name)
end
SkycoatDB={player=true}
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

assert(#profile.layers==5)
for _,variant in ipairs(profile.layers) do
    assert(variant.snowCycle==true)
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
assert(group.texture.x==-30.9375 and group.texture.y==12)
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
-- Put V01 on its intact plateau so all original growth and split checks
-- exercise its exact authored phases through the production driver.
for seed=1,100 do
    if A.unit(A.hash(seed,1),703)<1/#profile.layers then
        world.coverSeed=seed
        world.coverTime=1.50*(12+8*A.unit(seed,701))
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

-- Sample the five variants through many seeded, non-overlapping cycles.
local function frameAt(seed,seconds,player)
    local state={coverSeed=seed,coverTime=seconds}
    player:setClass("snow",1,100,false,false,false,.1,false,nil,state)
    local path
    for _,row in ipairs(player.pool) do
        if row.shown then
            assert(not path,"only one PlayerFrame snow cover may be visible")
            path=row.path
        end
    end
    return path or ""
end
local seed=1729
local seen={}
for t=1,2400 do
    local path=frameAt(seed,t*.5,rebound)
    local variant=path:match("S02(V%d%d)")
    if variant then seen[variant]=true end
end
for i=1,5 do assert(seen[("V%02d"):format(i)]) end
local interval=12+8*A.unit(seed,701)
assert(frameAt(seed,2.4*interval,rebound):find("Thaw",1,true))
assert(frameAt(seed,3*interval,rebound)=="","a replacement starts from zero")
assert(frameAt(seed,3.15*interval,rebound):find("Grow",1,true))
local fresh=A.newProfilePlayback()
assert(fresh:bind(parent,anchor,profile,w,h))
assert(frameAt(seed,600,rebound)==frameAt(seed,600,fresh))
local changed=false
for t=10,80 do
    if frameAt(10,t,rebound)~=frameAt(11,t,fresh) then changed=true end
end
assert(changed)
local state=A.newWeatherState(17)
A.advanceWeather(state,0,"snow",3,1,90,false,-10)
local savedTime=assert(state.coverTime)
local restore=A.restoreWeatherState(A.saveWeatherState(state),state.seed)
assert(savedTime==restore.coverTime and state.coverSeed==restore.coverSeed)
A.advanceWeather(restore,0,"snow",3,1,0,false,-10)
assert(restore.coverTime==savedTime)
A.advanceWeather(restore,0,"clear",3,1,5,false,16)
assert(restore.coverTime==savedTime,"warming must not start a replacement")
A.advanceWeather(restore,0,"clear",3,1,1000,false,16)
assert(restore.snow==0 and not restore.coverTime)

-- Wind can release a mature live cover only on its seeded branch. Restore
-- a broken rest without replaying the native animation.
A.runtime.mode="live"
local released,retained=false,false
for candidate=1,100 do
    local roll=A.hash(candidate,1)
    local idx=1+math.floor(#profile.layers*A.unit(roll,703))
    local interval=12+8*A.unit(candidate,701)
    local weather={seed=candidate,coverSeed=candidate,coverTime=1.5*interval,coverBreakTime=1.5*interval}
    fresh:setClass("snow",1,100,false,false,false,.1,false,nil,weather)
    fresh:setClass("snow",1,100,false,true,false,.1,true,1,weather)
    local row=fresh.pool[idx]
    if A.unit(roll,706)<.5 then
        assert(row.flight.shown and row.selectedSplit==row.split.stages[4])
        frameAt(candidate,3.2*interval,fresh)
        assert(not row.flight.shown,"a replacement must retire the previous fragment")
        released=true
    else
        assert(not row.flight.shown and row.path==row.phases[12])
        retained=true
    end
    if released and retained then break end
end
assert(released and retained)

-- A legacy overlapping save must not attach an old fracture to the new cover.
local legacy=A.saveWeatherState(world)
legacy.version=2
local migrated=A.restoreWeatherState(legacy,world.seed)
assert(migrated.coverTime==world.coverTime and migrated.snow==world.snow)
assert(migrated.coverBreakTime==nil)

-- Exercise renderer cadence and the existing class switch on the native target.
local function drawnCoverCount()
    local count=0
    for _,texture in ipairs(group.texture.owner.textures) do
        if texture.shown and texture.path and texture.path:find("S02",1,true) then count=count+1 end
    end
    return count
end
world.kind,world.snow,world.snowlipStage="snow",1,nil
for _,hz in ipairs({1,60}) do
    A.setProfileCadenceHz("material",hz)
    for t=1,120 do
        world.coverTime=t
        draw()
        assert(drawnCoverCount()<=1)
    end
end
A.setProfileClassEnabled("snow",false)
assert(drawnCoverCount()==0)
A.setProfileClassEnabled("snow",true)
world.coverTime=interval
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
