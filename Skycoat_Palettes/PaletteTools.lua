-- Last in the TOC. Capture just the presets used across packages so the
-- provider does not keep every native exporter table alive until logout.
local addon,palette=...
local presets={
    sharedMedia="Interface\\AddOns\\"..addon.."\\Media\\",
    winterLayer=palette.winterLayer, snowCovers=palette.snowCovers,
    rainLayers=palette.rainLayers, playerRain=palette.rainData.Player,
    shortFlank=palette.shortFlank, rails=palette.trackerRails,
    release=palette.targetWinter.release, playerInterior=palette.immersiveHUD.player,
    minimap=palette.mapProfiles, portraitArc=palette.portraitArc,
}
for _,bar in ipairs(palette.actionWinter) do
    if bar.id=="Grid" then presets.gridFlanks=bar.flanks; break end
end
-- Copy these larger banks only for adapters that actually need them.
local buttons,veil=palette.buttonWeather,palette.chatVeil
local unitSnowfall,targetRain=palette.unitSnowfall,palette.rainData.Target
local playerSeams,targetSeams=palette.winter.S03,palette.targetWinter.layers.S03
local targetInterior=palette.immersiveHUD.target
local vertical=palette.verticalStrips
local function plate(folder,spec)
    local prefix=presets.sharedMedia..folder
    local layer=palette.icePlate(function(id) return prefix..id..".tga" end,spec)
    palette.configureRows({layer})
    return layer
end
local playerPlate=plate("PlayerFrame\\Surface\\",palette.surface.plate)
local targetPlate=plate("Target\\PortraitOnC60\\",palette.targetWinter.plate)
local configure,emitter=palette.configureRows,palette.emitter
SkycoatWeatherProfiles.RegisterPaletteProvider(1,function(copy)
    local tools=copy(presets)
    tools.configureRows=function(rows) configure(rows,copy) end
    tools.verticalStrips=function() return copy(vertical) end
    tools.unitPlate=function(player) return copy(player and playerPlate or targetPlate) end
    tools.buttonWeather=function() return copy(buttons) end
    tools.chatVeil=function() return copy(veil) end
    tools.unitSnowfall=function() return copy(unitSnowfall) end
    tools.unitSnow=function(player)
        local root=presets.sharedMedia
        local folder=player and "PlayerFrame\\Winter\\" or "Target\\PortraitOnC60\\"
        for _,spec in ipairs(player and presets.playerInterior or targetInterior) do
            if spec.class=="snow" then
                return presets.winterLayer(root.."Immersive\\HUD\\",spec.id,spec),
                    presets.winterLayer(root..folder,"S03",player and playerSeams or targetSeams)
            end
        end
    end
    tools.targetRain=function() return copy(targetRain) end
    tools.emitter=function(id) return copy(emitter(id)) end
    return tools
end,palette.genericPreset)
