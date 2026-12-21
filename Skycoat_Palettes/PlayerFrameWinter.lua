local addonName, palette = ...
local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\PlayerFrame\\Winter\\"
local layers, winter = palette.playerSnow, palette.winter

-- All five S02 silhouettes share the same contact surfaces and safe zones.
for _,cover in ipairs(layers) do cover.tint=winter.snowTint end
palette.attachSurface(layers)
for _,id in ipairs({"I01","I03","S03","S01","W01","R04"}) do
    layers[#layers+1] = palette.winterLayer(media,id,winter[id])
end

for _,id in ipairs({"S04Arc","S04Rail","I04Chips"}) do
    layers[#layers+1] = palette.emitter(id)
end

palette.addWinds(layers,"Player")
palette.addSand(layers,"Player")
palette.addFog(layers,"Player")
palette.addRain(layers,"Player")
-- The attached remnant and falling fragment always inherit the same socket.
local variants = {}
for i,socket in ipairs(winter.sockets) do
    variants[i] = {palette.winterTip(socket),palette.portraitFrost.player[i]}
end
SkycoatWeatherProfiles.RegisterProfile("player", "UI-HUD-UnitFrame-Player-PortraitOn", {
    width=198, height=71, layers=layers, variants=variants,
    immersive=palette.interior("player"), unitFace=true, snowContinuity=true,
})
