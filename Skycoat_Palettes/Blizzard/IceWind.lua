local addonName,palette=...
local media="Interface\\AddOns\\"..addonName.."\\Media\\"

local function breeze(name)
    return palette.winterLayer(media.."IceWind\\",name,palette.iceWind[name])
end

local function gust(name)
    local spec=palette.stormGusts[name]
    local paths={}
    for i,id in ipairs(spec.sheets) do paths[i]=media.."Gusts\\"..id..".tga" end
    return {class="snowdrift",minEffect=2,point="TOPLEFT",relativePoint="TOPLEFT",motion=spec.motion,
        x=spec.x,y=spec.y,width=spec.width,height=spec.height,loop=spec.loop,phases=paths,
        motionKey=spec.motionKey or "v1.Gusts."..name.."W02A"}
end

-- Layouts can place wind-blown snow beneath foreground layers. The index
-- refers to the original stack, before adding a leading breeze.
function palette.addWinds(layers,name,first,gustIndex)
    local light,storm=breeze(name),gust(name)
    if gustIndex then table.insert(layers,gustIndex,storm) end
    if first then table.insert(layers,1,light) else layers[#layers+1]=light end
    if not gustIndex then layers[#layers+1]=storm end
    return light,storm
end

function palette.addSillGust(layers,gustIndex)
    local row=gust("Sill")
    table.insert(layers,gustIndex or #layers+1,row)
    return row
end

-- Fit wind and fog to exposed ledges, including partial rows. Existing bar
-- fitting owns padding, safe insets and the height of each column.
function palette.barAirLayer(make,name,bar)
    local function strip(row,depth)
        return {depth=depth or row.height,inset=not depth and row.height-row.y or nil,
            phases=row.phases,loop=row.loop,motion=row.motion,motionKey=row.motionKey,motionVariants=row.motionVariants}
    end
    local top=make(name)
    local row={class=top.class,minEffect=top.minEffect,top=strip(top)}
    if bar then
        local flank=make("Flank")
        row.left=strip(flank,bar.left)
        row.right=strip(flank,bar.right)
    end
    return row
end

function palette.addBarWind(layers,name,bar,gustIndex)
    layers[#layers+1]=palette.barAirLayer(breeze,name,bar)
    table.insert(layers,gustIndex or #layers+1,palette.barAirLayer(gust,name,bar))
end
