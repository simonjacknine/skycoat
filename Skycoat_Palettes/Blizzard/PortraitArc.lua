-- Shared circular contacts for 32/40-unit gamepad groups and fitted rims.
local addon,palette=...
local root="Interface\\AddOns\\"..addon.."\\Media\\PortraitArc\\"
local function stages(name,count)
    local paths={}
    for i=1,count do paths[i]=root..name.."V01P"..i..".tga" end
    return paths
end
local function arc(class,id,count,wet)
    return {class=class,point="TOPLEFT",relativePoint="TOPLEFT",
        x=-128,y=128,width=256,height=256,phases=stages(id,count),thaw=wet and stages(wet,count)}
end
palette.portraitArc={radius=96,arc={
    arc("ice","ArcI01",6),
    arc("sand","ArcD02",8,"ArcD03"),
    arc("snow","ArcS02",10),
}}
palette.configureRows(palette.portraitArc.arc)
