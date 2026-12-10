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
for i,variant in ipairs(profile.layers) do
    assert(variant.snowSite==math.ceil(i/2) and variant.snowChoice==(i-1)%2+1)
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
local function draw()
    now=now+.25
    driver:update(world,now,now,true,1)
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
    if A.unit(A.hash(seed,1),703)<.5 then
        world.coverSeed=seed
        local first=math.floor(3*A.unit(seed,702))
        world.coverTime=(first+1.50)*(12+8*A.unit(seed,701))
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

-- Sample many generations, including catch-up and restoration at unrelated
-- render rates. Never attach a fourth cover during an overlapping handoff.
local function frameAt(seed,seconds,player)
    local state={coverSeed=seed,coverTime=seconds}
    player:setClass("snow",1,100,false,false,false,.1,false,nil,state)
    local paths,seen={},{}
    local growing,melting=false,false
    for _,row in ipairs(player.pool) do
        if row.shown then
            assert(not seen[row.site],"two covers occupy the same authored site")
            seen[row.site]=true
            paths[#paths+1]=row.path
            growing=growing or row.path:find("Grow",1,true)
            melting=melting or row.path:find("Thaw",1,true)
        end
    end
    assert(#paths<=3)
    return table.concat(paths,";"),#paths,growing and melting
end
local seed=1729
local seen,peak,handoff={},0,false
for t=1,600 do
    local paths,count,overlap=frameAt(seed,t,rebound)
    peak=math.max(count,peak)
    handoff=handoff or overlap
    for variant in paths:gmatch("S02(V%d%d)") do seen[variant]=true end
end
assert(peak==3 and handoff,"a new cover grows as its predecessor thaws")
for i=1,5 do assert(seen[("V%02d"):format(i)]) end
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
-- a broken rest without replaying the native animation. Other sites are younger.
A.runtime.mode="live"
local released,retained=false,false
for candidate=1,100 do
    local site=(3-math.floor(3*A.unit(candidate,702)))%3+1
    local roll=A.hash(candidate,site)
    local choices=site==3 and 1 or 2
    local idx=(site-1)*2+1+math.floor(choices*A.unit(roll,703))
    local interval=12+8*A.unit(candidate,701)
    local weather={seed=candidate,coverSeed=candidate,coverTime=1.5*interval,coverBreakTime=1.5*interval}
    fresh:setClass("snow",1,100,false,false,false,.1,false,nil,weather)
    fresh:setClass("snow",1,100,false,true,false,.1,true,1,weather)
    local row=fresh.pool[idx]
    if A.unit(roll,706)<.5 then
        assert(row.flight.shown and row.selectedSplit==row.split.stages[4])
        row.flight.group.scripts.OnFinished()
        released=true
    else
        assert(not row.flight.shown and row.path==row.phases[12])
        retained=true
    end
    if released and retained then break end
end
assert(released and retained)

for candidate=1,32 do
    local offset=(2+math.floor(3*A.unit(candidate,702)))%3
    frameAt(candidate,(offset+1.6)*(12+8*A.unit(candidate,701)),fresh)
    assert(fresh.pool[5].shown,"a slot with one full cover must never select an absent variant")
end
