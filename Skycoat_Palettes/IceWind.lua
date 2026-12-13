local addonName,palette=...
local media="Interface\\AddOns\\"..addonName.."\\Media\\IceWind\\"
local function layer(name)
    return palette.winterLayer(media,name,palette.iceWind[name])
end
function palette.addIceWind(layers,name)
    local row=layer(name)
    layers[#layers+1]=row
    return row
end

-- Travel once along each exposed ledge, including partial rows. Existing
-- bar fitting owns padding, safe insets and the height of each column.
function palette.addBarWind(layers,name,bar)
    local function strip(id,depth)
        local row=layer(id)
        return {depth=depth or row.height,inset=not depth and row.height-row.y or nil,
            phases=row.phases,loop=row.loop}
    end
    local row={class="icewind",top=strip(name)}
    if bar then
        row.left=strip("Flank",bar.left)
        row.right=strip("Flank",bar.right)
    end
    layers[#layers+1]=row
end
