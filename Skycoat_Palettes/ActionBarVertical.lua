-- Forever's default right-hand columns. The head owns both corners.
-- All three strips share the same material amount and transition thresholds.
local addonName, palette = ...
local data = palette.actionVertical
local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\ActionBarVertical\\"

local function strip(id, layer, depth, book)
    local row = palette.winterLayer(media,id..layer.id,{
        stages=layer.stages, thaw=layer.thaw and id..layer.thaw, loop=book,
    })
    return {depth=depth,phases=row.phases,thaw=row.thaw,loop=row.loop}
end

for _,bar in ipairs(data.bars) do
    local rows = {}
    for _,layer in ipairs(data.layers) do
        rows[#rows+1] = {
            class=layer.class, minEffect=layer.minEffect,
            top=strip(bar.id.."Head",layer,layer.height,layer.headBook),
            left=strip(bar.id.."Left",layer,bar.left,layer.sideBook),
            right=strip(bar.id.."Right",layer,bar.right,layer.sideBook),
        }
    end
    palette.addActionFlanks(rows,media,bar)
    SkycoatWeatherProfiles.RegisterActionBarPalette(data.layout,rows,bar.key)
end
