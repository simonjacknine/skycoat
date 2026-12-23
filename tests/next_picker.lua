-- QuestTargets TargetPicker.lua. No enumeration of the protected
-- child buttons, target rows or macros is needed to identify the header.
local C=dofile("tests/client.lua")
dofile("tests/native_flight_fixture.lua")()
local version="1.9.19"
C_AddOns={IsAddOnLoaded=function(name) return name=="QuestTargets" end,
    GetAddOnMetadata=function(name,key)
        assert(name=="QuestTargets" and key=="Version")
        return version
    end}
SkycoatDB={effectSetupComplete=true,effekt=2}
local reads,wrappers=0,0
local function protected(parent,y,h)
    local f=C.native(parent,"Frame",500,y,268,h)
    local hooks={}
    function f:IsProtected() return true end
    function f:HookScript(script,handler)
        assert(not hooks[script] and not C.combat)
        hooks[script]=handler
    end
    function f:fire(script) assert(hooks[script])(self) end
    local getRect=f.GetRect
    function f:GetRect()
        reads=reads+1
        if not self.placed then return end
        return getRect(self)
    end
    local function forbidden() error("accessed secure controls") end
    f.GetChildren,f.GetRegions,f.SetAttribute,f.SetBindingClick=forbidden,forbidden,forbidden,forbidden
    f.SetPoint,f.SetScale,f.SetScript,f.EnableMouse=forbidden,forbidden,forbidden,forbidden
    return f
end
local nativeCreate=CreateFrame
function CreateFrame(kind,name,parent,...)
    if name=="QuestTargetsTargetPicker" then
        local panel=protected(parent,670,60)
        panel.strata,panel.visible="DIALOG",false
        _G[name]=panel
        return panel
    end
    return nativeCreate(kind,name,parent,...)
end
function hooksecurefunc(owner,key,fn)
    if type(owner)=="string" then fn,key,owner=key,owner,_G end
    if owner.IsProtected and owner:IsProtected() then wrappers=wrappers+1 end
    local prev=assert(owner[key])
    owner[key]=function(...)
        local out={prev(...)}
        fn(...)
        return unpack(out)
    end
end
local A=C.load()
C.loadAddon("Skycoat_Palettes")
local function run() C.run(.8) end
local function bound() return A.profileRenderer:boundLayout("nextpicker") end
local id="QuestTargets-Picker-Header-268x31"
C.command("test night snow heavy")
run()
assert(not bound())
local panel=CreateFrame("Frame","QuestTargetsTargetPicker",UIParent,"SecureHandlerStateTemplate")
local header=protected(panel,684.5,31)
function panel:GetNumPoints() return self.placed and 1 or 0 end
function header:GetNumPoints() return 1 end
function header:GetPoint() return "TOPLEFT",panel,"TOPLEFT",0,0 end
panel.title=C.native(header,"FontString",445,684.5,138,20)
panel.combatHint=C.native(header,"FontString",490,684.5,226,20)
local controls=C.native(panel,"Frame",500,670,268,60)
panel.controls=controls
local close=C.native(panel,"Button",618.5,684.5,23,23)
local function show(visible)
    if visible then panel.placed,header.placed=true,true end
    panel.visible=visible
    panel:fire(visible and "OnShow" or "OnHide")
    if not visible then assert(A.profileRenderer:visibleRegionCount("nextpicker")==0) end
    run()
    assert(bound()==(visible and id or nil))
end
run()
assert(not bound() and not A.resolveWeatherProfile("nextpicker"))
-- The first click can already be in combat. Only visibility may be read.
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
local firstReads=reads
show(true)
assert(reads==firstReads)
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
run()
local parent,anchor,profile,w,h=A.resolveWeatherProfile("nextpicker")
assert(parent==panel and anchor==header and w==268 and h==31 and profile.detached)
local classes={}
for _,row in ipairs(profile.layers) do
    assert(row.point=="TOPLEFT" and row.relativePoint=="TOPLEFT" and row.x>=6 and row.x+row.width<=230)
    assert(row.height-row.y<=2.75,"picker art must stop above the controls")
    classes[row.class]=true
end
assert(classes.rain and classes.snow and classes.ice and classes.sand and classes.wind)
local function overlay()
    local found
    for _,f in ipairs(C.frames) do
        if f.anchor==header then
            assert(not found,"duplicate picker overlay")
            found=f
        end
    end
    assert(found and found.parent==UIParent and found.mouse==false and found.wheel==false and not found.keyboard)
    assert(found.strata=="DIALOG" and found.level==panel:GetFrameLevel()+1)
    return found
end
local layer=overlay()
assert(A.profileRenderer:visibleRegionCount("nextpicker")>0)
for _,height in ipairs({87,111,316,60}) do
    panel.h,panel.y=height,700-height/2
    panel:fire("OnSizeChanged")
    run()
    assert(bound()==id and overlay()==layer)
end
panel.scale=.8
C.event("UI_SCALE_CHANGED")
run()
assert(bound()==id and overlay().scale==.8)
show(false)
local before=reads
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
panel.title.visible,controls.visible=false,false
panel.alpha=.6
show(true)
assert(overlay().alpha==.6)
show(false)
show(true)
assert(reads==before and wrappers==0 and overlay()==layer)
assert(close:IsMouseEnabled() and close:GetParent()==panel and controls:GetParent()==panel)
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
run()
assert(bound()==id)
C.command("module next off")
assert(not bound())
C.command("module nextbar on")
run()
assert(not bound())
C.command("module next on")
run()
assert(bound()==id)
for _,v in ipairs({"1.9.0","1.9.19-beta","1.9.20","2.0.0"}) do
    version=v
    assert(not A.resolveWeatherProfile("nextpicker"))
end
for _,v in ipairs({"1.9.17","1.9.18","1.9.19"}) do
    version=v
    local host,edge=A.resolveWeatherProfile("nextpicker")
    assert(host==panel and edge==header,"missing picker header on Next! "..v)
end
header.x=header.x+3
header:fire("OnSizeChanged")
run()
assert(not bound(),"unknown header geometry must stay clear")
header.x=header.x-3
header:fire("OnSizeChanged")
run()
assert(bound()==id and overlay()==layer)
panel.combatHint.parent=panel
assert(not A.resolveWeatherProfile("nextpicker"))
print("Next! picker load, input isolation, geometry, lockdown, visibility, scale and toggles passed.")
