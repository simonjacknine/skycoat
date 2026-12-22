local C=dofile("tests/client.lua")
local installed=false
C_AddOns={GetAddOnMetadata=function(name,key)
    if installed and name=="QuestTargets" and key=="Version" then return "1.9.4" end
end, IsAddOnLoaded=function(name) return installed and name=="QuestTargets" end}
local nativeCreate=CreateFrame
function CreateFrame(kind,name,parent,template)
    if name=="QuestTargetsFrame" then
        local f=C.native(parent,kind,850,700,282,354)
        _G[name]=f
        return f
    end
    return nativeCreate(kind,name,parent,template)
end
function hooksecurefunc(owner,key,fn)
    if type(owner)=="string" then fn,key,owner=key,owner,_G end
    local prev=assert(owner[key])
    owner[key]=function(...)
        local out={prev(...)}
        fn(...)
        return unpack(out)
    end
end
SkycoatDB={effectSetupComplete=true}
local A=C.load()
local driver
for _,f in ipairs(C.frames) do if f.events.PLAYER_LOGIN then driver=f end end
local function run() C.run(.3) end
local function bound() return A.profileRenderer:boundLayout("next") end
local id="QuestTargets-Window-Metal-282x354"
local profile={width=282,height=354,detached=true,layers={{class="snow",point="BOTTOM",relativePoint="BOTTOM",x=0,y=-1,
    width=12,height=2,phases={"Interface\\AddOns\\Skycoat\\Media\\OverBank1.tga"}}}}
A.registerWeatherProfile("next",id,profile)
installed=true
C.event("ADDON_LOADED","QuestTargets")
run()
assert(not bound() and not driver.scripts.OnUpdate,"wait for deferred UI creation without polling")
local reads=0
local function component(parent,kind,x,y,w,h,atlas)
    local f=parent==UIParent and CreateFrame(kind,"QuestTargetsFrame",parent) or C.native(parent,kind,x,y,w,h,atlas)
    f.strata="MEDIUM"
    local getRect=f.GetRect
    function f:GetRect() reads=reads+1; return getRect(self) end
    function f:GetVertexOffset() return 0,0 end
    function f:GetRotation() return 0 end
    function f:GetNumMaskTextures() return 0 end
    function f:SetAtlas(a) self.atlas=a end
    function f:SetAlpha(a) self.alpha=a end
    function f:Show() self.visible=true end
    function f:Hide() self.visible=false end
    function f:GetChildren() error("enumerated Next secure controls") end
    function f:GetRegions() error("enumerated Next protected regions") end
    function f:SetAttribute() error("mutated secure attributes") end
    function f:RegisterForClicks() error("mutated native mouse input") end
    return f
end
local window,slice,_,row=dofile("tests/next_window_fixture.lua")(component)
run()
assert(bound()==id,"newly created QuestTargetsFrame should wake the renderer")
local overlay
for _,f in ipairs(C.frames) do if f.anchor==slice then overlay=f end end
assert(overlay and overlay.parent==UIParent and overlay.mouse==false and overlay.wheel==false)
window:SetAlpha(.4)
assert(overlay.alpha==.4,"detached overlay missed a partial tracker fade")
window:SetAlpha(1)
-- A native drag keeps the same anchor and requires no layout reads.
local function move(region)
    region.x,region.y=region.x+80,region.y-30
    for _,child in ipairs(region.children) do move(child) end
    for _,child in ipairs(region.regions) do move(child) end
end
move(window)
assert(overlay.anchor==slice and A.resolveWeatherProfile("next")==slice)
C.command("test night snow heavy")
run()
local oldReads=reads
C.run(3)
assert(reads==oldReads,"steady demo playback should not inspect Next or its secure rows")
slice:SetAlpha(0)
run()
assert(not bound() and row:IsVisible(),"transparent quest window keeps secure rows available")
slice:SetAlpha(1)
run()
assert(bound()==id)
window:Hide()
run()
assert(not bound())
window:Show()
run()
assert(bound()==id)
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
slice:SetAlpha(0)
assert(not bound())
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
run()
assert(not bound())
slice:SetAlpha(1)
run()
assert(bound()==id)
C.command("module next off")
assert(not bound() and SkycoatDB.next==false and SkycoatDB.nextbar==false)
C.command("module nextbar on")
run()
assert(not bound() and SkycoatDB.nextbar==true)
C.command("module next on")
run()
assert(bound()==id)
local replacement,newSlice=dofile("tests/next_window_fixture.lua")(component)
run()
assert(bound()==id and overlay.parent==UIParent and overlay.anchor==newSlice and replacement~=window)
A.registerWeatherProfile("next",id,nil)
run()
assert(not bound() and not driver.scripts.OnUpdate,"absent artwork restores idle behavior")
print("Next! deferred creation, window replacement, local signals, independent modules and input checked")
