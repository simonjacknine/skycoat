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

local lip=profile.layers[2]
assert(lip.class=="snowlip" and A.profileFracture(lip)==lip.fracture)
local split=lip.fracture
assert(lip.phases[6]==split.intact and lip.phases[8]==split.cracked)
assert(lip.x==layer.x and lip.y==layer.y and lip.width==layer.width and lip.height==layer.height)
for _,path in ipairs({split.intact,split.cracked,split.texture,split.rest,unpack(split.after)}) do
    local file=assert(io.open(path:gsub("^Interface\\AddOns\\",""):gsub("\\","/"),"rb"))
    file:close()
end

C.command("temperature cold")
C.run(120,30)
local world=A.runtime.sim
assert(world.snowlipStage=="armed")
local group=assert(groups[1],"the native snow lip must have a bound animation")
local plays=group.plays
local left=profile.layers[3]
assert(left and left.class=="snowlip", "left portrait snow must have its own breakable overlay")
assert(A.profileFracture(left)==left.fracture)
local leftGroup=assert(groups[2],"left snow must have a bound animation")
assert(leftGroup.FlipBook and leftGroup.Alpha and not leftGroup.Translation)
assert(leftGroup.FlipBook.rows==4 and leftGroup.FlipBook.columns==8 and leftGroup.FlipBook.frames==32)
assert(leftGroup.texture.x==-30.9375 and leftGroup.texture.y==12)
assert(leftGroup.texture.w==99 and leftGroup.texture.h==99)
local leftPlays=leftGroup.plays
assert(leftGroup.FlipBook.duration==left.fracture.seconds)
for _,method in ipairs({"SetPoint","SetSize","ClearAllPoints"}) do
    leftGroup.texture[method]=function() error("geometry during left playback: "..method) end
end
C.command("weather wind")
C.run(4,30)
assert(world.snowlipStage=="broken" and group.plays==plays+1,"the snow lip must slide once")
assert(group.texture.shown and group.Translation.x>0 and group.Translation.y<0)
C.run(4,30)
assert(group.plays==plays+1,"wind must not replay the same break")
assert(leftGroup.plays==leftPlays+1 and leftGroup.texture.shown,
    "one wind event must slide the left snow exactly once")
assert(leftGroup.texture.path=="PlayerFrame/PlayerFrameS04V01LeftFlight")
local holding
for _,texture in ipairs(leftGroup.texture.owner.textures) do
    if texture.path=="PlayerFrame/PlayerFrameS04V01LeftRest" then holding=texture end
end
assert(holding and holding.shown,"the left remnant stays on the portrait")
leftGroup.scripts.OnFinished()
assert(not leftGroup.texture.shown,"the moving left fragment is released when the flight ends")
