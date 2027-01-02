local addonName, palette = ...
local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\PlayerFrame\\Winter\\"
local layers, winter = palette.playerSnow, palette.winter

-- All five S02 silhouettes share the same contact surfaces and safe zones.
for _,cover in ipairs(layers) do cover.tint=winter.snowTint end
local filmIndex=#layers+1
palette.attachSurface(layers)
for _,id in ipairs({"I01","I03","S03"}) do
    layers[#layers+1] = palette.winterLayer(media,id,winter[id])
end
-- Four subsets of the same V02 paths, followed by the full 36-track loop.
local flakes=palette.winterLayer(media,"S01",winter.S01)
flakes.motionKey="v1.PlayerFrame.Winter.S01D1"
flakes.loop.byAmount=true
flakes.phases={media.."S01D1.tga",media.."S01D2.tga",media.."S01D3.tga",media.."S01D4.tga",media.."S01.tga"}
layers[#layers+1]=flakes
palette.unitSnowfall=flakes

local gustIndex=#layers+1
layers[#layers+1]=palette.winterLayer(media,"R04",winter.R04,nil,"PlayerFrame.Winter")
for _,id in ipairs({"S04Arc","S04Rail","I04Chips"}) do
    layers[#layers+1] = palette.emitter(id)
end

palette.addWinds(layers,"Player",false,gustIndex)
palette.addSand(layers,"Player")
palette.addFog(layers,"Player")
palette.addRain(layers,"Player",filmIndex)
-- The attached remnant and falling fragment always inherit the same socket.
local variants = {}
for i,socket in ipairs(winter.sockets) do
    variants[i] = {palette.winterTip(socket),palette.portraitFrost.player[i]}
end
palette.RegisterProfile("player", "UI-HUD-UnitFrame-Player-PortraitOn", {
    width=198, height=71, layers=layers, variants=variants,
    immersive=palette.interior("player"), unitFace=true, snowContinuity=true,
})
