-- BetterBlizzFrames Forever 2.2.6, shared/classicMinimap.lua.
local fixture=dofile("tests/fixtures/player_winter_fixture.lua")
local C,A=fixture(6257,true,true)
local driver=A.profileRenderer
local container=MinimapCluster.MinimapContainer
local compass,underlay=MinimapCompassTexture,MinimapCompassTextureUnderlay
function compass:SetRotation(value) self.angle=value end
function compass:GetRotation() return self.angle or 0 end
local _,_,nativeRing=A.resolveWeatherProfile("minimap")
local controls=dofile("tests/fixtures/minimap_controls_fixture.lua")(C)
C.command("test night snow heavy")
C.run(1,60)
assert(driver:matchesAnchor("minimap","UI-HUD-Minimap-Frame",MinimapBackdrop,compass))

local reads=0
local function anchor(region,...)
    region.points={...}
    function region:GetNumPoints() return #self.points end
    function region:GetPoint(i)
        reads=reads+1
        return unpack(self.points[i or 1])
    end
    function region:SetShown(on) self.visible=on end
end
local function classic(C)
    local container,zone=MinimapCluster.MinimapContainer,MinimapCluster.ZoneTextButton
    local compass,underlay=MinimapCompassTexture,MinimapCompassTextureUnderlay
    local function border(parent,w,h,l,r,t,b)
        local region=C.native(parent,"Texture",parent.x,parent.y,w,h)
        region.file,region.uv=136468,{l,t,l,b,r,t,r,b}
        function region:GetTextureFileID() return self.file end
        function region:SetTexture(file) self.file=file end
        function region:GetTexCoord() return unpack(self.uv) end
        function region:GetNumMaskTextures() return self.mask and 1 or 0 end
        function region:GetVertexOffset() return 0,0 end
        return region
    end
    local skin=C.native(Minimap,"Frame",250,250,192,192)
    skin.scale=Minimap:GetWidth()/140
    anchor(skin,{"CENTER",Minimap,"CENTER",0,0})
    local ring=border(skin,192,192,.25,1,.125,.875)
    ring.x,ring.y=skin.x-8,skin.y-24
    anchor(ring,{"TOPLEFT",skin,"TOPLEFT",-8,-24},{"BOTTOMRIGHT",skin,"BOTTOMRIGHT",-8,-24})
    local moving=C.native(skin,"Frame",250,250,192,192)
    moving.visible=false
    compass.parent,underlay.parent=moving,C.native(UIParent,"Frame",0,0,1,1)
    compass.atlas=nil
    local title=C.native(container,"Frame",250,395,176,28)
    title.scale=skin.scale*.8
    anchor(title,{"BOTTOM",container,"CENTER",0,90})
    local header=border(title,176,28,.3125,1,0,.109375)
    anchor(header,{"BOTTOM",title,"BOTTOM",0,0})
    zone.parent,zone.w,zone.h=title,156,12
    zone.StateTexture.parent=underlay.parent
    anchor(zone,{"CENTER",header,"CENTER",0,0})
    MinimapZoneText.w=140
    anchor(MinimapZoneText,{"CENTER",zone,"CENTER",0,1})
    BBF={classicMinimapTextures={ring},classicMinimapHeader=header}
    function BBF.ClassicMinimap() BBF.classicMinimapTextures={ring} end
    return skin,ring,title,header,moving
end
local skin,ring,title,header,moving=classic(C)
A.weatherProfileChanged("minimap")
C.run(.4,60)
assert(not driver:isBound("minimap"),"unloaded BBF must not authorize foreign art")
C.event("ADDON_LOADED","BetterBlizzFrames")
C.run(.4,60)
local id="BetterBlizzFrames-Minimap-Classic"
assert(driver:matchesAnchor("minimap",id,skin,ring),"missing weather on BBF's stationary Classic ring")
assert(driver:matchesAnchor("minimapHeader",id.."-Header",title,header),"missing independently scaled Classic header")
assert(driver:visibleRegionCount("minimap")>0 and driver:visibleRegionCount("minimapHeader")>0)
for key in pairs(controls) do
    assert(not driver:isBound(key) and not A.resolveWeatherProfile(key),"Classic must not authorize the native "..key)
end
local function playback(key)
    local host,region,profile,w,h=A.resolveWeatherProfile(key)
    local p=A.newProfilePlayback()
    assert(p:bind(host,region,profile,w,h,nil,3))
    assert(not p.frame.mouse and not p.frame.wheel)
    return p
end
local function near(a,b) return math.abs(a-b)<.001 end
-- File 136468. The metal bounds [96,240) x [33,177) on the sheet move
-- to [32,176) x [1,145) in the crop. Do not center on the padded square.
local p=playback("minimap")
local ice=p.classes.ice[1].texture
assert(near(ice.x+ice.w/2,104) and near(-ice.y+ice.h/2,73))
assert(near(ice.w,166.474) and near(ice.h,166.474),"contact radius must be 72")
local lip=p.classes.glaze[2]
assert(near(lip.flight.texture.x,lip.texture.x) and near(lip.flight.texture.y,lip.texture.y))
assert(near(lip.flight.texture.w,lip.texture.w),"detached ice must inherit the same scale")
p:bind(nil)
p=playback("minimapHeader")
local snow=p.classes.snow[1].texture
assert(near(snow.x,4) and near(snow.w,168) and near(snow.y,9.47826),"metal strip excludes the shadow")
p:bind(nil)
local before=reads
moving.visible=true
for step=1,60 do compass:SetRotation(step/10) end
compass:SetRotation(0)
C.run(2,60)
assert(reads==before,"compass rotation must not remeasure Classic artwork")
for _,scale in ipairs({.75,1}) do
    UIParent.scale=scale
    skin.scale=scale*198/140
    title.scale=skin.scale*1.25
    C.event("UI_SCALE_CHANGED")
    C.run(.4,60)
    assert(driver:matchesAnchor("minimap",id,skin,ring) and driver:isBound("minimapHeader"))
end
header:SetShown(false)
C.run(.4,60)
assert(driver:isBound("minimap") and not driver:isBound("minimapHeader"))
header:SetShown(true)
C.run(.4,60)
assert(driver:isBound("minimapHeader"))
title.points[1]={"TOP",container,"CENTER",0,-90}
assert(not A.resolveWeatherProfile("minimapHeader") and A.resolveWeatherProfile("minimap")==skin)
title.points[1]={"BOTTOM",container,"CENTER",0,90}
assert(A.resolveWeatherProfile("minimapHeader")==title)
-- BBF 2.2.5 forever/modules/classicMinimap.lua centers the 156-unit
-- button with a ten-unit left inset on the 176-unit title plate.
local zone=MinimapCluster.ZoneTextButton
zone.points[1]={"LEFT",header,"LEFT",10,0}
assert(A.resolveWeatherProfile("minimapHeader")==title,"missing 2.2.5 Classic title")
zone.points[1][4]=11
assert(not A.resolveWeatherProfile("minimapHeader"),"misaligned Classic title accepted")
zone.points[1]={"CENTER",header,"CENTER",0,0}
local function reject(obj,field,value)
    local old=obj[field]
    obj[field]=value
    assert(not A.resolveWeatherProfile("minimap"),"accepted a changed Classic "..field)
    assert(not A.resolveWeatherProfile("minimapHeader"))
    obj[field]=old
    assert(A.resolveWeatherProfile("minimap")==skin)
end
reject(ring,"mask",true)
reject(ring,"forbidden",true)
reject(ring,"file",136430)
reject(ring,"uv",{0,0,0,1,1,0,1,1})
reject(ring.points[2],4,-12)
reject(skin,"parent",UIParent)
reject(skin,"scale",1)
reject(_G,"GetMinimapShape",function() return "SQUARE" end)
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
before=reads
ring:SetTexture(136430)
assert(not driver:isBound("minimap") and not driver:isBound("minimapHeader"),"foreign border must retire during combat")
assert(reads==before)
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.4,60)
assert(not driver:isBound("minimap"))
ring:SetTexture(136468)
C.run(.4,60)
assert(driver:isBound("minimap") and driver:isBound("minimapHeader"))
BBF.classicMinimapTextures=nil
compass.parent,underlay.parent=MinimapBackdrop,MinimapBackdrop
compass.atlas="UI-HUD-Minimap-Frame"
A.weatherProfileChanged("minimap")
C.run(.4,60)
assert(driver:matchesAnchor("minimap","UI-HUD-Minimap-Frame",MinimapBackdrop,compass))
assert(select(3,A.resolveWeatherProfile("minimap"))==nativeRing)
compass.parent=moving
BBF.ClassicMinimap()
C.run(.4,60)
assert(driver:matchesAnchor("minimap",id,skin,ring),"applying the skin after login must wake the minimap")
C.command("test day rain heavy")
C.run(2,60)
assert(driver:matchesAnchor("minimap",id,skin,ring) and driver:visibleRegionCount("minimap")>0)

-- BBF may have already replaced the compass before Skycoat loads. The
-- Classic ring and title must both work even if LoadWith never fires.
local function beforeLoad(client)
    client.skipLoadWith=true
    skin,ring,title,header=classic(client)
    client.event("ADDON_LOADED","BetterBlizzFrames")
end
local early,core=fixture(6257,true,true,{beforeLoad=beforeLoad})
early.command("test night snow heavy")
early.run(1,60)
local renderer=core.profileRenderer
assert(renderer:matchesAnchor("minimap",id,skin,ring),"early BBF skin lost its Classic ring")
assert(renderer:matchesAnchor("minimapHeader",id.."-Header",title,header),"early BBF skin lost its title")
assert(renderer:visibleRegionCount("minimap")>0 and renderer:visibleRegionCount("minimapHeader")>0)
print("BBF Classic minimap and title follow their own metal edges, scaling, visibility and artwork changes.")
