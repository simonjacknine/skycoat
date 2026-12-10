local C=dofile("tests/client.lua")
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
assert(layer.class=="snow" and #layer.phases==4 and #layer.thaw==4)
assert(layer.phases[4]==layer.thaw[4],"full snow must meet the first thaw frame")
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
