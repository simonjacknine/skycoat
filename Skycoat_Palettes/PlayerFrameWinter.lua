local addonName, palette = ...
local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\PlayerFrame\\Winter\\"
local layers, winter = palette.playerSnow, palette.winter

-- All five S02 silhouettes share the same contact surfaces and safe zones.
for _,cover in ipairs(layers) do cover.tint=winter.snowTint end
local filmIndex=#layers+1
palette.attachSurface(layers)
for _,id in ipairs({"I01","I03","S03","S01"}) do
    layers[#layers+1] = palette.winterLayer(media,id,winter[id])
end

local gustIndex=#layers+1
layers[#layers+1]=palette.winterLayer(media,"R04",winter.R04)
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
