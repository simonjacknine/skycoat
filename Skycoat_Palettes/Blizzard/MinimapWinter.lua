local addonName, palette = ...
local data=palette.minimapWinter
local media="Interface\\AddOns\\" .. addonName .. "\\Media\\Minimap\\StandardRing\\"
-- Both anchors use the same draw for the lifetime of a deposit.
local coverSalt=271
local layers=palette.winterLayers(media,data,nil,"Minimap.StandardRing")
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

local header=palette.winterLayers(media,data,data.headerOrder,"Minimap.StandardRing")
header[#header+1]=palette.flurry("Header")
palette.addWinds(header,"Header")
palette.addSand(header,"Header")
palette.addFog(header,"Header")
palette.addRain(header,"Header",1)
palette.RegisterProfile("minimapHeader","ui-hud-minimap-header-button",{
    width=152,height=23,layers=header,snowCoverSalt=coverSalt,
})

palette.mapProfiles={layers=layers,header=header,interior=interior,coverSalt=coverSalt}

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
