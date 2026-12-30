-- Reuse the outer column on rotated bars. The neighbouring stock column
-- keeps its mirrored inner clearance. The head owns both corners.
-- All three strips share the same material amount and transition thresholds.
local addonName, palette = ...
local data = palette.actionVertical
local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\ActionBarVertical\\"

local function strip(id, layer, depth, book)
    local row = palette.winterLayer(media,id..layer.id,{
        stages=layer.stages, thaw=layer.thaw and id..layer.thaw, loop=book,
    },nil,"ActionBarVertical")
    return {depth=depth,phases=row.phases,thaw=row.thaw,loop=row.loop,
        motion=layer.motion,motionKey=row.motionKey,motionVariants=layer.motionVariants}
end

for _,bar in ipairs(data.bars) do
    local rows = {}
    for _,layer in ipairs(data.layers) do
        if layer.class=="snowfall" then
            layer.headBook.fallHeight=layer.height
            layer.sideBook.fallHeight=562
        end
        rows[#rows+1] = {
            class=layer.class, minEffect=layer.minEffect,
            top=strip(bar.id.."Head",layer,layer.height,layer.headBook),
            left=strip(bar.id.."Left",layer,bar.left,layer.sideBook),
            right=strip(bar.id.."Right",layer,bar.right,layer.sideBook),
        }
    end
    local gustIndex=#rows+1
    palette.addActionFlanks(rows,media,bar,"ActionBarVertical")
    palette.addBarWind(rows,"Head",bar,gustIndex)
    palette.addBarRain(rows,"Head",bar)
    palette.addBarSand(rows,"Head",bar)
    palette.addBarFog(rows,"Head",bar)
    local register=palette.RegisterActionBarPalette
    if bar.key=="actionbar4" then
        register(data.layout,rows,nil,true,palette.buttonWeather)
        -- Shared contacts for a single free-standing column without slot masks.
        palette.verticalStrips=rows
        register("UI-HUD-ActionBar-Frame-Vertical",rows,"actionbar",true,palette.buttonWeather)
    else
        register(data.layout,rows,bar.key,true,palette.buttonWeather)
    end
end
