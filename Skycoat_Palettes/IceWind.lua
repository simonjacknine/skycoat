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
        x=spec.x,y=spec.y,width=spec.width,height=spec.height,loop=spec.loop,phases=paths}
end

-- Some of the original winter masters include a full-canvas drift. Replace
-- it in draw order before registration. Never subscribe both storm layers.
local function setGust(rows,row)
    for i,old in ipairs(rows) do
        if old.class=="snowdrift" then rows[i]=row; return end
    end
    rows[#rows+1]=row
end

function palette.addWinds(layers,name,first)
    local light,storm=breeze(name),gust(name)
    if first then table.insert(layers,1,light) else layers[#layers+1]=light end
    setGust(layers,storm)
    return light,storm
end

function palette.addSillGust(layers)
    local row=gust("Sill")
    setGust(layers,row)
    return row
end

-- Fit both winds to exposed ledges, including partial rows. Existing bar
-- fitting owns padding, safe insets and the height of each column.
function palette.addBarWind(layers,name,bar)
    local function strip(row,depth)
        return {depth=depth or row.height,inset=not depth and row.height-row.y or nil,
            phases=row.phases,loop=row.loop,motion=row.motion,motionVariants=row.motionVariants}
    end
    local function wind(make)
        local top=make(name)
        local row={class=top.class,minEffect=top.minEffect,top=strip(top)}
        if bar then
            local flank=make("Flank")
            row.left=strip(flank,bar.left)
            row.right=strip(flank,bar.right)
        end
        return row
    end
    layers[#layers+1]=wind(breeze)
    setGust(layers,wind(gust))
end
