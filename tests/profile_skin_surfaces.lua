local C = dofile("tests/client.lua")
local A = {}
local loaded = {FlareUI=true, DaylightUI=true, DaylightUI_UnitFrames=true,
    DaylightUI_ActionBars=true, DaylightUI_Quests=true}
C_AddOns = {IsAddOnLoaded=function(name) return loaded[name] == true end}
for _, name in ipairs({"Live", "Model", "ProfileGeometry", "AddonModules", "ProfileBindings", "ProfileSkins", "ProfileSkinSurfaces"}) do
    assert(loadfile("Skycoat/"..name..".lua"))("Skycoat", A)
end
local changes, native = {}, {}
A.specialActionMode = function() return false end
A.weatherProfileChanged = function(k) changes[k] = (changes[k] or 0) + 1 end
A.hasUnmappedWeatherAdapter = function() return false end
A.inspectUI = function() error("contour inspector invoked") end
function hooksecurefunc(object, method, callback)
    local original=object[method]
    object[method]=function(...)
        local result=original(...)
        callback(...)
        return result
    end
end
local function frame(host, x, y, w, h, kind)
    local f = C.native(host, kind or "Frame", x,y,w,h)
    f.GetChildren = function() error("enumerated children") end
    f.SetAlpha = function(self,a) self.alpha=a end
    f.GetNumPoints = function() return 1 end
    f.GetPoint = function(self) return "CENTER",self.relative or self.parent end
    return f
end
local function art(host,x,y,w,h,file)
    local t = frame(host,x,y,w,h,"Texture")
    t.file = file
    t.GetNumMaskTextures = function(self) return self.masks or 0 end
    t.GetRotation = function() return 0 end
    t.GetVertexColor = function() return 1,1,1,1 end
    t.SetTexture = function(self,file) self.file=file end
    t.GetTextureFilePath = function(self) return self.file end
    t.GetTexture = function(self) return self.file end
    t.GetTexCoord = function(self) return unpack(self.uv or {0,0,0,1,1,0,1,1}) end
    return t
end
local versions = {FlareUI="7.2.7", DaylightUI="2.6.3"}
C_AddOns.GetAddOnMetadata = function(name) return versions[name] end
local noop = function() end
local function backdrop(f,file,size)
    f.bd = {edgeFile="Interface/AddOns/FlareUI/Media/Borders/"..file..".tga",edgeSize=size}
    f.GetBackdrop = function(self) return self.bd end
    f.GetBackdropBorderColor = function(self) return 1,1,1,self.paint or 1 end
    f.SetBackdropBorderColor = function(self,_,_,_,a) self.paint=a end
end
local function resolve(k,id,host,anchor,w,h)
    A.registerWeatherProfile(k,id,{})
    local p,a,_,aw,ah,layout = A.resolveWeatherProfile(k)
    assert(p==host and a==anchor and aw==w and ah==h and layout==id, id)
end
local function absent(k)
    assert(A.resolveSkinWeatherTarget(k)==true and not A.resolveWeatherProfile(k), "owned "..k.." must retire")
end
local function stock(k)
    native[k] = frame(UIParent,10,20,30,40)
    A.registerBuiltinWeatherTarget(k,function() return "stock",native[k],native[k],30,40 end)
    A.registerWeatherProfile(k,"stock",{})
end
stock("target"); stock("tracker")
for k in pairs(A.actionBarNames) do stock(k) end
UnitExists = function(u) return u=="target" end
local modules = {}
DaylightUI = {GetModule=function(_,k) return modules[k] end,Style={GetShell=function(f) return f.shell end}}
local dayTarget = frame(UIParent,100,100,187,43)
DaylightUIFrame_target,dayTarget.unitToken,dayTarget.portraitEdge = dayTarget,"target","RIGHT"
modules.UnitFrames = {enabled=true,db={target={enabled=true}},ns={frames={target=dayTarget}}}
local portrait = frame(dayTarget,150,100,60,60)
dayTarget.portrait = portrait
portrait.top = frame(portrait,150,100,60,60)
portrait.ringArt = art(portrait.top,150,100,100,100,"Interface\\AddOns\\DaylightUI\\Media\\portrait-band.png")
portrait.ringArt.relative = portrait
portrait.ring = portrait.ringArt
resolve("target","DaylightUI-2.6.3-Target-Portrait-Band",portrait.top,portrait.ring,100,100)
portrait.ring.masks=1
absent("target")
portrait.ring.masks=0

local f = frame(UIParent,100,100,220,40)
FlareUI,FlareUI_UF_Target,f.fuiUnit = {},f,"target"
FlareUI_UnitFramesAPI = {GetFrame=function(_,unit) if unit=="target" then return f end end}
local ring = frame(f,200,100,61.8,61.8)
f.RingFrame,ring.Centre = ring,frame(ring,201,98,61.8,61.8)
ring.Art=art(ring,201,98,128,128,"Interface\\AddOns\\FlareUI\\Media\\Frames\\Ring")
ring.Art.relative=ring.Centre
A.registerWeatherProfile("target","FlareUI-7.2.7-Target-Ring-Right",{})
absent("target") -- ambiguous owners
modules.UnitFrames.enabled=false
resolve("target","FlareUI-7.2.7-Target-Ring-Right",ring,ring.Art,128,128)
ring.Boss=art(ring,201,98,100,100,"dragon")
absent("target")
ring.Boss.visible=false
resolve("target","FlareUI-7.2.7-Target-Ring-Right",ring,ring.Art,128,128)
versions.FlareUI="7.2.8"
absent("target")
versions.FlareUI="7.2.7"
UnitExists=function() return false end
absent("target")
UnitExists=function() return true end

local xp=frame(UIParent,500,40,568,22)
FlareUI_XPBar,FlareUI.XPBar=xp,{GetFrame=function() return xp end,Refresh=noop}
xp.Border=frame(xp,500,40,568,22)
backdrop(xp.Border,"FlareUI-Thin",8)
xp.Left=frame(xp,500,40,560,14)
xp.Left.info={kind="xp"}
xp.Right=frame(xp,500,40,560,14)
xp.Pip=art(xp,500,40,4,20,"pip")
xp.Right.visible,xp.Pip.visible=false,false
local xpID="FlareUI-7.2.7-XP-Thin-568"
resolve("xp",xpID,xp.Border,xp.Border,568,22)
xp.Left.info.kind="rep"
absent("xp")
xp.Left.info.kind="xp"
xp.Right.visible=true
absent("xp")
xp.Right.visible=false
xp.Border.bd.edgeSize=9
absent("xp")
xp.Border.bd.edgeSize=8
A.registerWeatherProfile("xp",xpID.."-Left",{})
Settings={GetValue=function(k) return k=="PROXY_SHOW_ACTIONBAR_3" end}
resolve("xp",xpID.."-Left",xp.Border,xp.Border,284,22)
Settings=nil
local before=changes.xp
xp.Border:SetBackdropBorderColor(.5,0,0,.4)
assert(changes.xp==before,"visible border tint changed the layout")
xp.Border:SetBackdropBorderColor(.5,0,0,0)
assert(changes.xp==before+1)
absent("xp")
xp.Border:SetBackdropBorderColor(.5,0,0,1)
assert(changes.xp==before+2)
resolve("xp",xpID,xp.Border,xp.Border,568,22)
local retired=xp.Border
xp.Border=frame(xp,500,40,568,22)
backdrop(xp.Border,"FlareUI-Thin",8)
resolve("xp",xpID,xp.Border,xp.Border,568,22)
before=changes.xp
retired:SetBackdropBorderColor(1,1,1,0)
assert(changes.xp==before,"retired artwork must stay idle")
A.registerWeatherTarget("xp",function() return xpID,xp.Left,xp.Left,560,14 end)
before=changes.xp
xp.Border:SetBackdropBorderColor(1,1,1,0)
assert(changes.xp==before and A.resolveWeatherProfile("xp")==xp.Left,"registered provider owns the target")
A.registerWeatherTarget("xp",nil)
absent("xp")
xp.Border:SetBackdropBorderColor(1,1,1,1)
local blocked={}
canaccesstable=function(v) return not rawequal(v,blocked) end
local bd=xp.Border.bd
xp.Border.bd=blocked
absent("xp")
xp.Border.bd=bd
resolve("xp",xpID,xp.Border,xp.Border,568,22)
canaccesstable=nil

local t = {built=true,frames={}}
DaylightUI.questsOwnTracker,modules.Quests=true,{enabled=true,ns={Tracker=t}}
t.holder=frame(UIParent,200,200,226,160)
DaylightUIQuestTracker=t.holder
t.view=frame(t.holder,200,200,226,100)
t.content=frame(t.view,200,200,226,100)
t.box=frame(t.holder,200,202,242,116)
t.box.relative,t.box.visible=t.view,false
local header=frame(t.content,200,230,226,40)
t.frames["section:quests"]=header
local white="Interface\\Buttons\\WHITE8X8"
header.rule=art(header,200,226,226,2,white)
resolve("tracker","DaylightUI-2.6.3-Tracker-Quest-Rule",header,header.rule,226,2)
header.rule.y=500
absent("tracker")
header.rule.y=226
local function shell(back, radius)
    local sh=frame(back,back.x,back.y,back.w,back.h)
    sh.angled,sh.radius={},radius
    local x,y,w,h=sh.x,sh.y,sh.w,sh.h
    sh.border={TOP=art(sh,x,y+h/2-1,w-2*radius,2,white),
        LEFT=art(sh,x-w/2+1,y,2,h-2*radius,white), RIGHT=art(sh,x+w/2-1,y,2,h-2*radius,white)}
    back.shell=sh
    return sh
end
t.box.visible=true
local box=shell(t.box,4)
resolve("tracker","DaylightUI-2.6.3-Tracker-Box-Top",box,box.border.TOP,234,2)
box.border.TOP.file="modified"
absent("tracker")

local bars={built=true,holders={},backs={}}
modules.ActionBars={enabled=true,ns={Bars=bars}}
DaylightUI.Movers={Unlock=function() DaylightUI.Movers.unlocked=true end,
    Lock=function() DaylightUI.Movers.unlocked=false end}
local barKeys={"main","bar2","left","right","bar5","bar6","bar7","bar8"}
for n,bk in ipairs(barKeys) do
    local k=n==1 and "actionbar" or "actionbar"..n
    local w,h=n%2==1 and 562 or 45,n%2==1 and 45 or 562
    local holder=frame(UIParent,390,220,w,h)
    _G["DaylightUIBar"..n],bars.holders[bk]=holder,holder
    local back=frame(holder,390,220,w+8,h+8)
    bars.backs[bk]=back
    local sh=shell(back,0)
    local id="DaylightUI-2.6.3-ActionBar-Panel-"..(w>h and "Horizontal" or "Vertical")
    resolve(k,id,sh,sh,w+8,h+8)
    if n==1 then
        local before=changes[k]
        DaylightUI.Movers.Unlock()
        assert(changes[k]>before,"unlocking DaylightUI must retire the action bar palette")
        absent(k)
        before=changes[k]
        DaylightUI.Movers.Lock()
        assert(changes[k]>before,"locking DaylightUI must restore the action bar palette")
        resolve(k,id,sh,sh,w+8,h+8)
    end
    sh.border.TOP.masks=1
    absent(k)
end
print("Pinned skin target, XP, tracker and action-bar layouts checked")

-- FlareUI 7.2.7 lays out its title in three textures cropped from the
-- named 300x40 atlas, and uses the same sized tile on Camelot's sheet.
DaylightUI=nil
local holder=frame(UIParent,500,500,250,120)
local title=frame(holder,500,543.5,234,27)
FlareUI_ObjectiveTracker=holder
FlareUI.ObjectiveTracker={initialized=true, Pad={Parts=function() return {holder=holder,header=title} end}}
local info={file=5320671,width=300,height=40,leftTexCoord=.2,rightTexCoord=.8,topTexCoord=.1,bottomTexCoord=.3}
C_Texture.GetAtlasInfo=function() return info end
local function slice(x,w,l,r)
    local p=art(title,x,544,w,40,info.file)
    p.uv={l,.1,l,.3,r,.1,r,.3}
    return p
end
local l,r=slice(409,90,.2,.38),slice(597,90,.62,.8)
local m=slice(503,98,.497,.503)
title.ftStrip={L=l,R=r,M=m}
m.GetNumPoints=function() return 2 end
m.GetPoint=function(_,i) return i==1 and "LEFT" or "RIGHT",i==1 and l or r end
resolve("tracker","FlareUI-7.2.7-Tracker-Title-250",title,title,234,27)
info.file=8268356
for _,piece in pairs(title.ftStrip) do piece.file=info.file end
absent("tracker")
resolve("tracker","FlareUI-7.2.7-Tracker-Title-250-C60",title,title,234,27)
r.x=r.x+1
absent("tracker")
r.x=r.x-1
l.masks=1
absent("tracker")
l.masks=0

-- Binding once against the twelve installed borders yields one canvas.
-- Hidden buttons, a different border family or a displaced slot retire it.
for n=1,8 do
    local horizontal=n%2==1
    local k=n==1 and "actionbar" or "actionbar"..n
    local name=A.actionBarNames[k]
    local first=n==1 and "ActionButton1" or name.."Button1"
    local bar=frame(UIParent,500,400,horizontal and 562 or 45,horizontal and 45 or 562)
    _G[name]=bar
    bar.isNormalBar,bar.isHorizontal,bar.numButtonsShowable,bar.numRows,bar.buttonPadding=true,horizontal,12,1,2
    bar.actionButtons={}
    for i=1,12 do
        local d=(i-1)*47-258.5
        local x,y=500+(horizontal and d or 0),400+(horizontal and 0 or -d)
        local container=frame(bar,x,y,45,45)
        local button=frame(container,x,y,45,45,"Button")
        bar.actionButtons[i]=button
        button.container,button.FlareUI_ButtonHooked,button.FlareUI_Bordered=container,true,true
        button.icon=art(button,x,y,45,45,"icon")
        button.FlareUI_Border=frame(button,x,y,45,45)
        button.FlareUI_Border.relative=button.icon
        backdrop(button.FlareUI_Border,"FlareUI-Frames",16)
        if i==1 then _G[first]=button end
    end
    local id="FlareUI-7.2.7-ActionBar-Frames-"..(horizontal and "Horizontal" or "Vertical")
    resolve(k,id,bar,bar,bar.w,bar.h)
    local test=bar.actionButtons[9]
    test.FlareUI_Border.bd.edgeFile="replacement"
    absent(k)
    backdrop(test.FlareUI_Border,"FlareUI-Frames",16)
    test.visible=false
    absent(k)
    test.visible=true
    test.icon.x=test.icon.x+1
    absent(k)
end
print("FlareUI title atlas sheets and continuous borders on all eight bars checked")

-- Unboxed square backings at the suite's default 70% button size.
FlareUI=nil
DaylightUI={GetModule=function(_,k) return modules[k] end,Style={GetShell=function(f) return f.shell end}}
local skin={GetParts=function(f) return f.parts end, LookFor=function() return {back=false} end}
modules.ActionBars.ns.Skin=skin
bars.buttons={}
for n=1,2 do
    local horizontal=n==1
    local key=horizontal and "actionbar" or "actionbar2"
    local bk=barKeys[n]
    local h=bars.holders[bk]
    h.w,h.h=horizontal and 400 or 31.5,horizontal and 31.5 or 400
    bars.backs[bk].visible=false
    bars.buttons[bk]={}
    for i=1,12 do
        local d=(i-6.5)*33.5
        local x,y=(h.x+(horizontal and d or 0))/.7,(h.y+(horizontal and 0 or -d))/.7
        local b=frame(h,x,y,45,45,"Button")
        b.scale=.7
        b.parts={back=shell(b,0),L={borderStyle="daylight"}}
        bars.buttons[bk][i]=b
    end
    local id="DaylightUI-2.6.3-ActionBar-Square70-"..(horizontal and "Horizontal" or "Vertical")
    resolve(key,id,h,h,h.w,h.h)
    local ninth=bars.buttons[bk][9]
    ninth.parts.back.alpha=0
    absent(key)
    ninth.parts.back.alpha=1
    ninth.parts.shape="hex"
    absent(key)
    ninth.parts.shape=nil
    local bare=skin.LookFor
    skin.LookFor=function() return {back=true} end
    absent(key) -- panel grouped under a neighbouring holder
    skin.LookFor=bare
end
print("DaylightUI bare square bars use one scaled canvas")
