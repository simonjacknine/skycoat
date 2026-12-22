local C=dofile("tests/client.lua")
local A={}
assert(loadfile("Skycoat/Live.lua"))("Skycoat",A)
assert(loadfile("Skycoat/Model.lua"))("Skycoat",A)
assert(loadfile("Skycoat/ProfileGeometry.lua"))("Skycoat",A)
assert(loadfile("Skycoat/AddonModules.lua"))("Skycoat",A)
assert(loadfile("Skycoat/ProfileBindings.lua"))("Skycoat",A)
assert(loadfile("Skycoat/ProfileSkins.lua"))("Skycoat",A)
assert(loadfile("Skycoat/ProfileSkinSurfaces.lua"))("Skycoat",A)
assert(A.weatherTargets and A.weatherTargets.xp and A.registerWeatherProfile and A.resolveWeatherProfile,
    "XP must enter the prepared target registry even without a profile")

local changes={}
A.weatherProfileChanged=function(key) changes[#changes+1]=key end
local layout="UI-HUD-ExperienceBar-Frame"
local profile={}
assert(not A.resolveWeatherProfile("xp"))
A.registerWeatherProfile("xp",layout,profile)
assert(changes[1]=="xp" and not A.resolveWeatherProfile("xp"),"profile may load before its target")

-- Only the client's region methods and the adapter are fixtures. The same
-- production registry routes both an independently loaded target and native XP.
local parent=C.native(UIParent,"Frame",500,100,120,18)
local anchor=C.native(parent,"Texture",500,100,120,18)
local addonProfile={}
local function adapter() return "addon-rim",parent,anchor,120,18 end
A.registerWeatherTarget("chat",adapter)
assert(changes[2]=="chat" and not A.resolveWeatherProfile("chat"))
A.registerWeatherProfile("chat","addon-rim",addonProfile)
local p,a,s,w,h=A.resolveWeatherProfile("chat")
assert(changes[3]=="chat" and p==parent and a==anchor and s==addonProfile and w==120 and h==18)
A.registerWeatherProfile("chat","addon-rim",nil)
assert(changes[4]=="chat" and not A.resolveWeatherProfile("chat"),"removed artwork must retire immediately")
A.registerWeatherTarget("chat",nil)
assert(changes[5]=="chat" and not A.weatherTargets.chat)

-- Forever's Camelot constants and bottom-left track placement from
-- StatusTrackingBarContainerMixin:InitializeBars(). Atlas metadata is a fixture.
STATUS_BAR_CONTAINER_WIDTH,STATUS_BAR_CONTAINER_HEIGHT,STATUS_BAR_SIZE_ADJUSTMENT=1192,17,3
StatusTrackingBarInfo={BarsEnum={Experience=4}}
C_Texture.GetAtlasInfo=function(name)
    if name==layout then return {width=1020,height=13,file=8141489} end
end
local function xpContainer(y)
    local container=C.native(UIParent,"Frame",650,y,1192,17)
    local art=C.native(container,"Texture",650,y,1020,13,layout)
    function art:SetAtlas(name) self.atlas=name end
    function art:SetShown(show) self.visible=show end
    function art:SetAlpha(value) self.alpha=value end
    function art:GetVertexColor() return 1,1,1,self.vertexAlpha or 1 end
    function art:SetVertexColor(_,_,_,value) self.vertexAlpha=value end
    local track=C.native(container,"Frame",649.5,y+.5,1189,14)
    function track:SetPoint(point,relative,relativePoint,dx,dy)
        assert(point=="BOTTOMLEFT" and relativePoint=="BOTTOMLEFT")
        local x,y=relative:GetRect()
        self.x,self.y=x+dx+self.w/2,y+dy+self.h/2
    end
    track.isExpBar,track.barIndex=true,4
    container.bars={[4]=track}
    container.BarFrameTexture=art
    container.GetShownBar=function() return track end
    container.ApplyPendingBarToShow=function() end
    container.GetChildren=function() error("XP must use GetShownBar") end
    return container,track,art
end
local main,track,art=xpContainer(50)
local hooks,trackHooks={},{}
function hooksecurefunc(frame,method,callback)
    assert(type(frame[method])=="function")
    local original=frame[method]
    frame[method]=function(...)
        original(...)
        callback(...)
    end
end
main.HookScript=function(_,event,callback)
    assert(not hooks[event],"duplicate native XP script hook")
    hooks[event]=callback
end
track.HookScript=function(_,event,callback)
    assert(not trackHooks[event],"duplicate XP track script hook")
    trackHooks[event]=callback
end
MainStatusTrackingBarContainer=main
p,a,s,w,h=A.resolveWeatherProfile("xp")
assert(p==track and a==art and s==profile and w==1020 and h==13,
    "native XP must follow the shown track and the dimensions of its C60 atlas tile")
local before=#changes
A.resolveWeatherProfile("xp")
main:ApplyPendingBarToShow()
assert(#changes==before+1 and changes[#changes]=="xp","the stock bar switch must signal once")
before=#changes
hooks.OnSizeChanged(main)
hooks.OnShow(main)
hooks.OnHide(main)
assert(#changes==before+3,"native visibility and dimension changes must invalidate the binding")
before=#changes
assert(trackHooks.OnSizeChanged,"the track can resize independently of its container")
trackHooks.OnSizeChanged(track)
assert(#changes==before+1)
local secondary,otherTrack,otherArt=xpContainer(70)
SecondaryStatusTrackingBarContainer=secondary
track.isExpBar=false
p,a=A.resolveWeatherProfile("xp")
assert(p==otherTrack and a==otherArt,"only the secondary container shows XP now")
local getShown=main.GetShownBar
main.GetShownBar=function() error("restricted container") end
assert(A.resolveWeatherProfile("xp")==otherTrack,"a restricted primary must leave a verified secondary usable")
main.GetShownBar=getShown
SecondaryStatusTrackingBarContainer=nil
assert(not A.resolveWeatherProfile("xp"),"reputation must never reuse the XP profile")
track.isExpBar=true

local function rejectChange(obj,field,value)
    local old=obj[field]
    obj[field]=value
    assert(not A.resolveWeatherProfile("xp"),field.." did not retire an unsupported layout")
    obj[field]=old
    assert(A.resolveWeatherProfile("xp")==track)
end
rejectChange(main,"BarFrameTexture",nil)
rejectChange(art,"atlas","Replacement-Experience-Frame")
rejectChange(art,"w",900)
rejectChange(art,"x",600)
rejectChange(track,"w",900)
rejectChange(track,"parent",UIParent)
rejectChange(track,"barIndex",1)
rejectChange(main,"bars",{})
rejectChange(art,"visible",false)
rejectChange(track,"forbidden",true)
rejectChange(main,"Selection",C.native(main,"Frame",650,50,1192,17))
rejectChange(main,"GetShownBar",function() error("restricted field") end)
local secret={}
issecretvalue=function(value) return rawequal(value,secret) end
rejectChange(main,"Selection",secret)
rejectChange(track,"isExpBar",secret)
rejectChange(art,"GetRect",function() return secret,10,1192,17 end)
rejectChange(art,"GetAtlas",function() return secret end)

A.runtime={uiSnapshot={xp={provider="Example"}}}
assert(A.resolveWeatherProfile("xp")==track,"retired contour snapshots must not choose XP artwork")
A.registerWeatherTarget("xp",adapter)
assert(not A.resolveWeatherProfile("xp"),"a native profile cannot authorize replacement art")
before=#changes
main:ApplyPendingBarToShow()
assert(#changes==before,"inactive native hooks must ignore an adapter's bar")
A.registerWeatherProfile("xp","addon-rim",addonProfile)
assert(A.resolveWeatherProfile("xp")==parent)
issecrettable=function(object) return object==addonProfile end
assert(not A.resolveWeatherProfile("xp"),"an inaccessible profile must never reach playback")
issecrettable=nil
for _,invalid in ipairs({
    function() return "addon-rim",secret,anchor,120,18 end,
    function() return "addon-rim",parent,secret,120,18 end,
    function() return "addon-rim",parent,anchor,secret,18 end,
    function() return "addon-rim",parent,anchor,0,18 end,
    function() return secret,parent,anchor,120,18 end,
    function() error("adapter unavailable") end,
}) do
    A.registerWeatherTarget("xp",invalid)
    assert(not A.resolveWeatherProfile("xp"),"failed adapter must release its previous binding")
end
A.registerWeatherTarget("xp",adapter)
anchor.forbidden=true
assert(not A.resolveWeatherProfile("xp"))
anchor.forbidden=false
A.runtime.uiSnapshot.xp=nil
A.registerWeatherTarget("xp",nil)
assert(A.resolveWeatherProfile("xp")==track,"releasing an adapter must restore native routing")
A.addonModuleLoaded("DaylightUI")
A.addonModuleLoaded("DaylightUI_ActionBars")
DaylightUI=secret
assert(A.resolveWeatherProfile("xp")==track,"DaylightUI can affect the XP span but never owns its art")
DaylightUI=nil
FlareUI_XPBar=parent
assert(A.resolveWeatherProfile("xp")==track,"a global alone cannot take XP from Blizzard")
A.addonModuleLoaded("FlareUI")
assert(not A.resolveWeatherProfile("xp"),"native XP cannot take over FlareUI's replacement")
FlareUI_XPBar=nil
MainStatusTrackingBarContainer=secondary
assert(A.resolveWeatherProfile("xp")==otherTrack,"the named container may be replaced after login")

-- Unknown legacy owners suspend a built-in even with only XP enabled.
-- No inspector, collision snapshot or other target is needed to decide this.
assert(loadfile("Skycoat/UIAdapters.lua"))("Skycoat",A)
local calls=0
A.registerUIAdapter({id="LegacySkin",keys={"xp","minimap"},inspect=function()
    calls=calls+1
    error("inspected contours")
end})
assert(not A.resolveWeatherProfile("xp") and calls==0)
A.registerWeatherTarget("xp",adapter)
assert(A.resolveWeatherProfile("xp")==parent and calls==0)
A.registerWeatherTarget("xp",nil)
assert(not A.resolveWeatherProfile("xp") and calls==0)
A.registerWeatherProfile("xp",layout,nil)
assert(not A.resolveWeatherProfile("xp") and calls==0)
A.registerWeatherProfile("xp",layout,profile)
A.unregisterUIAdapter("LegacySkin")
assert(A.resolveWeatherProfile("xp")==otherTrack and calls==0)
A.registerWeatherProfile("xp",layout,nil)
before=#changes
secondary:ApplyPendingBarToShow()
assert(#changes==before,"unused Blizzard observers must remain asleep with only addon XP art installed")
print("Prepared target registration, native XP artwork and read restrictions passed")

-- Exercise the native resolver, real scheduler and real player together.
-- The two files supply test phases inside this process only.
SkycoatDB={minimap=false,tracker=false,player=false,target=false,actionbar=false,xp=true,next=false,nextbar=false}
main,track,art=xpContainer(50)
MainStatusTrackingBarContainer,SecondaryStatusTrackingBarContainer=main,nil
local native=C.load()
local base="Interface\\AddOns\\Skycoat\\Media\\"
local layers={{class="snow",point="TOP",relativePoint="TOP",x=5,y=2,width=36,height=10,
    phases={base.."OverBank1.tga",base.."OverBank2.tga"}}}
SkycoatWeatherProfiles.RegisterProfile("xp",layout,{width=1020,height=13,layers=layers})
C.command("test night snow heavy")
C.run(3,60)
local overlay
for _,frame in ipairs(C.frames) do
    if frame.parent==UIParent and frame.anchor==art and #frame.textures>0 then overlay=frame end
end
assert(overlay and overlay.textures[1].shown and native.runtime.edges==nil)
local deposit=overlay.textures[1]
-- The rim is a SimpleTexture. A skin can change it without a resize or
-- switching the active track, and texture visibility has no frame scripts.
art:SetAtlas("Replacement-Experience-Frame")
C.run(.2,60)
assert(not deposit.shown and not native.profileRenderer:isBound("xp"),"replacing the XP rim must retire the live binding")
art:SetAtlas(layout)
C.run(.2,60)
assert(deposit.shown)
art:SetShown(false)
C.run(.2,60)
assert(not deposit.shown,"hiding only the XP rim must retire its sibling overlay")
art:SetShown(true)
C.run(.2,60)
assert(deposit.shown)
art:SetAlpha(0)
C.run(.2,60)
assert(not deposit.shown,"a transparent XP rim must retire its sibling overlay")
art:SetAlpha(1)
C.run(.2,60)
assert(deposit.shown)
art:SetVertexColor(1,1,1,0)
C.run(.2,60)
assert(not deposit.shown,"a skin can hide the rim using its vertex opacity")
art:SetVertexColor(1,1,1,1)
C.run(.2,60)
assert(deposit.shown)
track:SetPoint("BOTTOMLEFT",main,"BOTTOMLEFT",4,2)
C.run(.2,60)
assert(not deposit.shown,"moving the XP track without resizing must revalidate its rim")
track:SetPoint("BOTTOMLEFT",main,"BOTTOMLEFT",1,2)
C.run(.2,60)
assert(deposit.shown)
for _,scale in ipairs({.75,1.25}) do
    UIParent.scale=scale
    C.layout("UI_SCALE_CHANGED")
    assert(overlay:GetEffectiveScale()==scale and deposit.w==36 and deposit.x==5,
        "an inherited UI scale must be applied exactly once")
end
local selected=track
main.GetShownBar=function() return selected end
selected=C.native(main,"Frame",649.5,50.5,1189,14)
main:ApplyPendingBarToShow()
C.run(.15,60)
assert(not deposit.shown and not native.profileRenderer:isBound("xp"),"reputation must release the stock XP overlay")
selected=track
main:ApplyPendingBarToShow()
C.run(.15,60)
assert(deposit.shown and overlay.parent==UIParent and overlay.anchor==art,"XP must resume using the existing weather")
C.event("PLAYER_LEAVING_WORLD")
assert(not deposit.shown)
C.event("PLAYER_ENTERING_WORLD")
C.run(.2,60)
assert(deposit.shown,"returning to the world must restore the bound profile")
FlareUI_XPBar=parent
C.event("ADDON_LOADED","FlareUI")
C.run(.2,60)
assert(not deposit.shown and not native.profileRenderer:isBound("xp"),
    "late FlareUI activation must release native XP even without a Blizzard layout event")
FlareUI_XPBar=nil
print("Native XP plays through the live driver across scale, reputation, world and addon changes.")
