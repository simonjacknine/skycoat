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

assert(#profile.layers==1,"the snow cover must be painted by one continuous texture")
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
rebound:setClass("snow",.42,now,true,false,false,.1,true,saved.snowlipBreakAmount)
assert(rebound.pool[1].path==selected.after[6] and not rebound.pool[1].flight.shown,
    "restoration must keep the original branch without replaying flight")
local snowClass
for _,definition in ipairs(A.profileClasses) do
    if definition.id=="snow" then snowClass=definition end
end
A.runtime.mode="live"
local _,_,serial=snowClass.sample(world)
assert(serial==nil,"the preview event must not choose a live-world fracture")
