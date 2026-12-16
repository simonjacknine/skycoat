local C=dofile("tests/client.lua")
local base="UI-HUD-ExperienceBar-Frame"
local left,right=base.."-Left",base.."-Right"
local bar2,bar3="PROXY_SHOW_ACTIONBAR_2","PROXY_SHOW_ACTIONBAR_3"
local values={[bar2]=false,[bar3]=false}
local callbacks={}
local timers={}
C_Timer={After=function(seconds,callback)
    timers[#timers+1]={at=GetTime()+seconds,callback=callback}
end}
Settings.GetValue=function(variable) return values[variable] end
Settings.SetOnValueChangedCallback=function(variable,callback)
    callbacks[variable]=callback
end
local function toggle(variable,enabled)
    values[variable]=enabled
    if callbacks[variable] then callbacks[variable](nil,nil,enabled) end
    C.run(.2,60)
end

STATUS_BAR_CONTAINER_WIDTH,STATUS_BAR_CONTAINER_HEIGHT,STATUS_BAR_SIZE_ADJUSTMENT=1192,17,3
StatusTrackingBarInfo={BarsEnum={Experience=4}}
local atlasInfo=C_Texture.GetAtlasInfo
C_Texture.GetAtlasInfo=function(name)
    if name==base then return {width=1020,height=13,file=8141489} end
    return atlasInfo(name)
end
local container=C.native(UIParent,"Frame",650,50,1192,17)
local art=C.native(container,"Texture",650,50,1020,13,base)
local track=C.native(container,"Frame",649.5,50.5,1189,14)
track.isExpBar,track.barIndex=true,4
container.bars={[4]=track}
container.BarFrameTexture=art
container.GetShownBar=function() return track end
MainStatusTrackingBarContainer=container
SkycoatDB={minimap=false,tracker=false,player=false,target=false,actionbar=false,xp=true,next=false,nextbar=false}
local A=C.load()
values[bar2],values[bar3]=true,true
assert(A.xpWeatherSpan and A.xpWeatherSpan()=="COVERED",
    "status can identify both bar owners before any artwork is installed")
values[bar2]=nil
assert(A.xpWeatherSpan()==nil,"unavailable settings must stay distinct from both bars owning the rim")
values[bar2],values[bar3]=false,false
assert(A.xpWeatherSpan()=="FULL" and not next(callbacks),"reading status must not install observers")
local function palette(width)
    return {width=width,height=13,layers={{class="snow",point="TOP",relativePoint="TOP",
        x=3,y=2,width=28,height=6,phases={"Interface\\AddOns\\Skycoat\\Media\\OverBank1.tga"}}}}
end
local register=SkycoatWeatherProfiles.RegisterProfile
register("xp",base,palette(1020))
register("xp",left,palette(510))
register("xp",right,palette(510))
C.command("test night snow heavy")
C.run(3,60)
local renderer=A.profileRenderer
assert(renderer:boundLayout("xp")==base)
assert(callbacks[bar2] and callbacks[bar3] and not callbacks.PROXY_SHOW_ACTIONBAR_4)
toggle("PROXY_SHOW_ACTIONBAR_4",true)
assert(renderer:boundLayout("xp")==base and A.xpWeatherSpan()=="FULL","vertical bar 4 must not reserve XP")
-- ActionBars.lua writes a toggle before its server mirror is updated. The
-- Settings callback already carries the committed value during that interval.
callbacks[bar3](nil,nil,true)
C.run(.2,60)
assert(renderer:boundLayout("xp")==left and A.xpWeatherSpan()=="LEFT",
    "bar 3 must claim its half even when GetActionBarToggles still reports the old mask")
callbacks[bar2](nil,nil,true)
C.run(.2,60)
assert(not renderer:isBound("xp") and A.xpWeatherSpan()=="COVERED",
    "both pending toggle values must survive a rapid change")
values[bar2],values[bar3]=true,true
assert(A.xpWeatherSpan()=="COVERED")
toggle(bar3,false)
toggle(bar2,false)
callbacks[bar3](nil,nil,true)
C.run(.2,60)
assert(renderer:boundLayout("xp")==left)
C.run(10,30)
for _,timer in ipairs(timers) do if timer.at<=GetTime() then timer.callback() end end
C.run(.2,60)
assert(renderer:boundLayout("xp")==base,"a superseded toggle must reconcile with the mirror after the stock cache interval")
toggle(bar3,true)
assert(renderer:boundLayout("xp")==left,
    "Bar 3 must leave weather on the left half, even with action-bar weather off")
local parent,anchor,_,width,height,_,side=A.resolveWeatherProfile("xp")
assert(parent==track and anchor==art and width==510 and height==13 and side=="LEFT")
local overlay
for _,frame in ipairs(C.frames) do
    if frame.parent==UIParent and frame.anchor==art and #frame.textures>0 then overlay=frame end
end
assert(overlay.anchor==art and overlay.point=="LEFT" and overlay.w==510 and overlay.h==13)
UIParent.scale=.75
C.layout("UI_SCALE_CHANGED")
assert(overlay:GetEffectiveScale()==.75 and overlay.textures[1].w==28 and overlay.textures[1].x==3,
    "split weather uses the track's local units once across UI scale changes")
toggle(bar2,true)
assert(not renderer:isBound("xp") and not overlay.textures[1].shown and SkycoatDB.xp==true,
    "both bars temporarily own the XP rim")
C.command("status")
assert(table.concat(C.messages,"\n"):find("Experience Bar covered (bars 2 + 3)",1,true))
toggle(bar3,false)
assert(renderer:boundLayout("xp")==right,"toggling Bar 3 must wake the suppressed XP profile")
local _,_,_,w,h,_,alignment=A.resolveWeatherProfile("xp")
assert(w==510 and h==13 and alignment=="RIGHT")
assert(overlay.anchor==art and overlay.point=="RIGHT" and overlay.relativePoint=="RIGHT")
toggle(bar2,false)
assert(renderer:boundLayout("xp")==base,"disabling both bars must restore the full rim")
-- Exercise the public palette pack and both native bar holders together with
-- the XP track. The game delivers visibility scripts alongside its setting change.
local function bareBar(index)
    local f=C.native(UIParent,"Frame",index*100,70,562,45)
    f.visible,f.isNormalBar,f.isHorizontal=false,true,true
    f.buttonTemplate="MultiBar"..(index-1).."ButtonTemplate"
    f.numButtons,f.numButtonsShowable,f.numRows,f.buttonPadding=12,12,1,2
    f.HookScript=function(self,event,fn) self[event]=fn end
    return f
end
MultiBarBottomLeft,MultiBarBottomRight=bareBar(2),bareBar(3)
local horizontal="Blizzard-ActionBar-Horizontal"
assert(SkycoatWeatherProfiles.RegisterActionBarPalette(horizontal,{{class="snow",
    top={depth=3,phases=palette(562).layers[1].phases}}}))
C.command("module actionbar on")
C.run(.2,60)
local function setBar(frame,setting,visible)
    frame.visible=visible
    frame[visible and "OnShow" or "OnHide"](frame)
    toggle(setting,visible)
end
setBar(MultiBarBottomRight,bar3,true)
assert(renderer:isBound("actionbar3") and not renderer:isBound("actionbar2"))
assert(overlay.textures[1].shown and overlay.point=="LEFT" and renderer:visibleRegionCount()==2)
setBar(MultiBarBottomLeft,bar2,true)
assert(renderer:isBound("actionbar3") and renderer:isBound("actionbar2"))
assert(not overlay.textures[1].shown and renderer:visibleRegionCount()==2)
setBar(MultiBarBottomRight,bar3,false)
assert(not renderer:isBound("actionbar3") and renderer:isBound("actionbar2"))
assert(overlay.textures[1].shown and overlay.point=="RIGHT" and renderer:visibleRegionCount()==2)
setBar(MultiBarBottomLeft,bar2,false)
assert(renderer:boundLayout("xp")==base and renderer:visibleRegionCount()==1)
-- A configured row can be hidden without changing its setting.
setBar(MultiBarBottomLeft,bar2,true)
assert(renderer:boundLayout("xp")==right)
MultiBarBottomLeft.visible=false
MultiBarBottomLeft:OnHide()
C.run(.2,60)
assert(renderer:boundLayout("xp")==base)
MultiBarBottomLeft.visible=true
MultiBarBottomLeft:OnShow()
C.run(.2,60)
assert(renderer:boundLayout("xp")==right)
setBar(MultiBarBottomLeft,bar2,false)
C.command("module actionbar off")
C.command("module xp off")
setBar(MultiBarBottomRight,bar3,true)
assert(not renderer:isBound("xp") and SkycoatDB.xp==false,"a bar toggle must preserve disabled XP weather")
C.command("module xp on")
C.run(.2,60)
assert(renderer:boundLayout("xp")==left)
register("xp",base,nil)
C.run(.2,60)
assert(renderer:boundLayout("xp")==left,"half palettes can ship independently of full artwork")
register("xp",left,nil)
C.run(.2,60)
assert(not renderer:isBound("xp"),"an unpainted half must stay bare")

MultiBarBottomLeft,MultiBarBottomRight=nil,nil
local calls=0
SkycoatWeatherProfiles.RegisterTarget("xp",function()
    calls=calls+1
    return "AddonXP",container,art,200,17
end)
register("xp","AddonXP",palette(200))
C.run(.2,60)
assert(not renderer:isBound("xp"),"a provider's full palette cannot take over an occupied half")
register("xp","AddonXP-Left",palette(100))
C.run(.2,60)
local _,_,_,addonWidth,_,addonLayout,addonSide=A.resolveWeatherProfile("xp")
assert(addonWidth==100 and addonLayout=="AddonXP-Left" and addonSide=="LEFT")
local before=calls
toggle(bar2,true)
assert(not renderer:isBound("xp") and calls==before,"both bars suppress addon XP before its resolver runs")
toggle(bar2,false)
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
toggle(bar2,true)
assert(not renderer:isBound("xp") and not overlay.textures[1].shown,"a change in combat must retire stale weather")
toggle(bar2,false)
assert(not renderer:isBound("xp"),"re-anchoring waits for combat to end")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.2,60)
assert(renderer:boundLayout("xp")=="AddonXP-Left")

-- A settings proxy can be unavailable while Blizzard is loading. Keep the
-- old full palette off until the client can identify both owners.
toggle(bar2,nil)
assert(not renderer:isBound("xp"))
local secret={}
issecretvalue=function(value) return rawequal(value,secret) end
toggle(bar2,secret)
assert(not renderer:isBound("xp"))
toggle(bar2,false)
assert(renderer:boundLayout("xp")=="AddonXP-Left")

-- Forever returns Bar 2 first and Bar 3 second. Neither of the vertical
-- holders has a claim on the XP rim, even when both are shown.
Settings.GetValue,Settings.SetOnValueChangedCallback=nil,nil
MultiBarRight,MultiBarLeft=bareBar(4),bareBar(5)
MultiBarRight.visible,MultiBarLeft.visible=true,true
local a,b
GetActionBarToggles=function() return a,b,true,true end
for _,case in ipairs({{false,false,"FULL"},{true,false,"RIGHT"},{false,true,"LEFT"},{true,true,"COVERED"}}) do
    a,b=case[1],case[2]
    assert(A.xpWeatherSpan()==case[3])
end
GetActionBarToggles=nil
MultiBarBottomLeft,MultiBarBottomRight=bareBar(2),bareBar(3)
C.layout("UI_SCALE_CHANGED")
C.run(.2,60)
assert(renderer:boundLayout("xp")=="AddonXP")
register("xp","AddonXP-Right",palette(100))
local function show(bar,enabled,span,layout)
    bar.visible=enabled
    bar[enabled and "OnShow" or "OnHide"](bar)
    C.run(.2,60)
    assert(A.xpWeatherSpan()==span and renderer:boundLayout("xp")==layout,span)
end
show(MultiBarBottomLeft,true,"RIGHT","AddonXP-Right")
show(MultiBarBottomRight,true,"COVERED",nil)
show(MultiBarBottomLeft,false,"LEFT","AddonXP-Left")
show(MultiBarBottomRight,false,"FULL","AddonXP")
print("XP weather follows Action Bars 2 and 3 through settings, toggle and visibility changes.")
