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
local configure,emitter=palette.configureRows,palette.emitter
SkycoatWeatherProfiles.RegisterPaletteProvider(1,function(copy)
    local tools=copy(presets)
    tools.configureRows=function(rows) configure(rows,copy) end
    tools.emitter=function(id) return copy(emitter(id)) end
    return tools
end,palette.genericPreset)
