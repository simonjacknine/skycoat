-- One cold login with all four BBF surfaces already customized. A native
-- fallback on a mirrored frame would look active but use the wrong artwork.
local matrix=dofile("tests/helpers/weather_visibility.lua")
local classic=dofile("tests/fixtures/bbf_minimap_fixture.lua")
local elite=dofile("tests/fixtures/bbf_elite_fixture.lua")
local map,ring,title,header,ornament
local C,A,_,layout=dofile("tests/fixtures/bbf_fixture.lua")(true,{beforeLoad=function(c,apply)
    SkycoatDB.minimap=true
    map,ring,title,header=classic(c)
    MinimapCluster.ZoneTextButton.points[1]={"LEFT",header,"LEFT",10,0}
    apply("sheet")
    BBF.PlayerElite=function() end
    ornament=elite(c)
    ornament("Gold")
end})
local driver=A.profileRenderer
local expected={player="full",target="full",minimap="full",minimapHeader="rim"}
local function check(playerLayout,suffix)
    C.run(.6,60)
    for key in pairs(expected) do
        assert(driver:boundIntegration(key)=="BetterBlizzFrames",key.." lost its BBF owner")
    end
    assert(driver:boundLayout("player")==playerLayout)
    assert(driver:boundLayout("target")=="BetterBlizzFrames-Target-PlayerPortrait"..suffix)
    local id="BetterBlizzFrames-Minimap-Classic"
    assert(driver:matchesAnchor("minimap",id,map,ring))
    assert(driver:matchesAnchor("minimapHeader",id.."-Header",title,header))
    matrix.check(C,A,expected)
end
check("UI-HUD-UnitFrame-Player-PortraitOn","")
header:SetShown(false)
C.run(.4,60)
assert(not matrix.visible(A,"minimapHeader","fog") and matrix.visible(A,"minimap","fog"),
    "hiding the title must leave the ring's weather intact")
header:SetShown(true)
C.run(.4,60)
assert(matrix.visible(A,"minimapHeader","fog"),"reshown Classic title lost its fog")

-- Refit both portraits and the Classic title without restarting the UI.
UIParent.scale=.75
map.scale=UIParent.scale*Minimap:GetWidth()/140
title.scale=map.scale*1.25
MinimapCluster.ZoneTextButton.points[1]={"CENTER",header,"CENTER",0,0}
local rim=PlayerFrame.PlayerFrameContainer.FrameTexture
rim.atlas=nil
function rim:GetTexture()
    return "Interface/AddOns/BetterBlizzFrames/media/foreverTextures/Player-PortraitOn-BigHealthbar-Reduced.png"
end
layout("-BigHealthbar-Reduced")
ornament("Gold-Winged")
C.event("UI_SCALE_CHANGED")
C.event("PLAYER_TARGET_CHANGED")
check("BetterBlizzFrames-Player-big","-big")
print("BBF mirrored elite frames, reduced health bars and both Classic title alignments passed.")
