local addonName, palette = ...
local register=palette.RegisterProfile
local media="Interface\\AddOns\\"..addonName.."\\Media\\"
local rails=palette.trackerRails

SkycoatWeatherProfiles.WhenAddonLoaded("QuestTargets",function()
    -- QuestTargets exposes only the verified metal edge below the quest text.
    local window=rails("NextWindow",256,100,0,256,94,94,.55)
    window.detached=true
    register("next","QuestTargets-Window-Metal-Bottom",window)

    -- The 23-unit buttons begin 4 units below the rule. Stop at x=230,
    -- clear of the oversized close glyph beginning at x=237.5.
    local picker={width=268,height=31,detached=true,layers=palette.fitSill(6,224)}
    register("nextpicker","QuestTargets-Picker-Header-268x31",picker)

    -- The bare compasses have gaps. Keep their deposits on the circular faces,
    -- and reserve the continuous strips for an actual backing plate.
    local face={width=60,height=60,layers={}}
    palette.addWinds(face.layers,"Compass")
    face.layers[#face.layers+1]=palette.flurry("Compass")
    local filmIndex=#face.layers+1
    for _,id in ipairs({"I01","I03","S02","R04"}) do
        local row=palette.winterLayer(media.."Minimap\\StandardRing\\",id,palette.minimapWinter.layers[id])
        local s=60/242
        row.x,row.y=(row.x-5.5)*s,(row.y+5.5)*s
        row.width,row.height=row.width*s,row.height*s
        face.layers[#face.layers+1]=row
    end
    palette.addRain(face.layers,"Compass",filmIndex)
    palette.addFog(face.layers,"Compass")
    register("nextbar","QuestTargets-Compass",face)
    local horizontal=rails("NextH",270,60,24,222,1,59,.86)
    local vertical={width=60,height=270,layers={}}
    palette.addUprightRail(vertical.layers,"NextV")
    horizontal.compass,vertical.compass=face,face
    register("nextbar","QuestTargets-Wind-H",horizontal)
    register("nextbar","QuestTargets-Wind-V",vertical)
end)
