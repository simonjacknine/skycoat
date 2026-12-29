local addonName, palette = ...
local data=palette.minimapWinter
local media="Interface\\AddOns\\" .. addonName .. "\\Media\\Minimap\\StandardRing\\"
-- Both anchors use the same draw for the lifetime of a deposit.
local coverSalt=271
local layers=palette.winterLayers(media,data)
local interior=palette.interior("minimap")
-- Place blowing snow just below the final meltwater layer.
palette.addWinds(layers,"Ring",false,#layers)
palette.addSand(layers,"Ring")
palette.addFog(layers,"Ring")
palette.addRain(layers,"Ring",1)

-- The rotating pointer and C60 need their own measured artwork.
palette.RegisterProfile("minimap","UI-HUD-Minimap-Frame",{
    width=253,height=253,layers=layers,snowCoverSalt=coverSalt,
    immersive=interior,
})

local header=palette.winterLayers(media,data,data.headerOrder)
header[#header+1]=palette.flurry("Header")
palette.addWinds(header,"Header")
palette.addSand(header,"Header")
palette.addFog(header,"Header")
palette.addRain(header,"Header",1)
palette.RegisterProfile("minimapHeader","ui-hud-minimap-header-button",{
    width=152,height=23,layers=header,snowCoverSalt=coverSalt,
})

-- UI-Minimap-Border (136468), BBF 2.2.6. Keep the original layer units so
-- the renderer scales every fracture and its flight with the same contact.
local function shifted(rows,x,y)
    local result={}
    for i,source in ipairs(rows) do
        local row={}
        for field,value in pairs(source) do row[field]=value end
        row.x,row.y=source.x+x,source.y-y
        result[i]=row
    end
    return result
end
local function registerClassic()
    local classic="BetterBlizzFrames-Minimap-Classic"
    -- Metal circle centered at (104,73) in the 192-square crop, radius 72.
    local k=103.8/72
    local x,y=104*k-126.5,73*k-126.5
    palette.RegisterProfile("minimap",classic,{
        width=192*k,height=192*k,layers=shifted(layers,x,y),snowCoverSalt=coverSalt,
        immersive=shifted(interior,x,y),
    })
    -- The 176x28 title has a 168x22 metal strip starting at (4,2).
    local sx,sy=152/168,23/22
    palette.RegisterProfile("minimapHeader",classic.."-Header",{
        width=176*sx,height=28*sy,layers=shifted(header,4*sx,2*sy),snowCoverSalt=coverSalt,
    })
end
if SkycoatWeatherProfiles.WhenAddonLoaded then
    SkycoatWeatherProfiles.WhenAddonLoaded("BetterBlizzFrames",registerClassic)
end

local controls="Interface\\AddOns\\" .. addonName .. "\\Media\\Minimap\\Controls\\"
local function button(name,suffix,h)
    local function layer(id,class)
        return palette.winterLayer(controls,name..id,{class=class,x=-2,y=7,width=27,height=42,stages=4})
    end
    local rows={layer("I01","ice"),layer("I03","icefringe"),layer("S02","snow"),palette.flurry(name)}
    palette.addWinds(rows,"Button")
    palette.addRain(rows,name)
    palette.RegisterProfile("minimap"..name,"ui-hud-minimap-"..suffix,{width=23,height=h,layers=rows})
end
button("Tracking","tracking-button",23)
button("Calendar","calendar-button",23)
button("Addons","addon-indicator",22)
