-- The player saw the main bar, both bottom rows and XP disappear together.
-- In Forever, EditModeManager repositions this stack at each combat change.
local hooks={}
local function prepare(C)
    local caps=MainActionBar.EndCaps
    local container=MainStatusTrackingBarContainer
    UIParent.alpha,MainActionBar.alpha,caps.alpha,container.alpha=.8,.75,.5,.75
    for _,host in ipairs({MainActionBar,MultiBarBottomLeft,MultiBarBottomRight,MultiBarRight,
        caps,caps.LeftEndCap,caps.RightEndCap,container,container:GetShownBar()}) do
        host.hooks={}
        function host:IsProtected() return true end
        function host:HasScript(event)
            return event=="OnShow" or event=="OnHide" or event=="OnSizeChanged"
        end
        function host:HookScript(event,fn) self.hooks[event]=fn end
        local function protectedChange()
            assert(not C.combat,"Skycoat changed a protected bar in combat")
        end
        host.SetScale,host.SetParent,host.ClearAllPoints,host.SetPoint=protectedChange,protectedChange,protectedChange,protectedChange
        host.SetAlpha=protectedChange
    end
    function hooksecurefunc(region,method)
        if type(region)=="table" and region.IsProtected and region:IsProtected() then
            hooks[#hooks+1]=method
        end
    end
end
local C,A=dofile("tests/fixtures/action_winter_fixture.lua")(7921,true,true,prepare)
C.command("test 19:30 snow heavy")
C.run(90,30)
local driver=A.profileRenderer
local function check(key)
    local owner,anchor=A.resolveWeatherProfile(key)
    assert(owner and driver:visibleRegionCount(key)>0,key.." needs visible weather")
    for _,panel in ipairs(C.frames) do
        if panel.anchor==anchor and #panel.textures>0 then
            assert(panel.parent==UIParent and not panel.mouse and not panel.wheel,
                key.." placed a weather frame in the native bar hierarchy")
            assert(math.abs(panel:GetAlpha()*UIParent:GetEffectiveAlpha()-owner:GetEffectiveAlpha())<.0001,
                key.." lost its inherited opacity")
            return
        end
    end
    error("no overlay for "..key)
end
assert(#hooks==0,"installed native method hooks on protected layout frames: "..table.concat(hooks,", "))
for _,key in ipairs({"actionbar2","actionbar3","actioncapleft","actioncapright"}) do check(key) end
local xp=MainStatusTrackingBarContainer
assert(not driver:isBound("actionbar") and not driver:isBound("xp"))
-- Repositioning and visibility notifications must not require a rebind in combat.
for n=1,3 do
    C.combat=true
    C.event("PLAYER_REGEN_DISABLED")
    MainActionBar.hooks.OnSizeChanged(MainActionBar)
    C.event("UPDATE_BONUS_ACTIONBAR")
    C.run(.3,60)
    assert(driver:visibleRegionCount("actionbar")==0 and driver:isBound("actionbar2") and driver:isBound("actionbar3"))
    xp.visible=false
    xp.hooks.OnHide(xp)
    C.run(.3,60)
    assert(driver:visibleRegionCount("actionbar3")>0,"XP hiding must leave right row weather running")
    assert(driver:visibleRegionCount("actionbar")>0,"prepared main bar must resume without XP in combat")
    xp.visible=true
    xp.hooks.OnShow(xp)
    assert(driver:isBound("actionbar3") and not driver:isBound("actionbar"))
    assert(MultiBarBottomRight:IsVisible() and MainActionBar:IsVisible(),"native bars must stay visible")
    -- Simulate Blizzard changing visibility. Skycoat may only toggle its own layers.
    MainActionBar.visible=false
    MainActionBar.hooks.OnHide(MainActionBar)
    assert(not driver:isBound("actionbar") and not driver:isBound("actioncapleft")
        and not driver:isBound("actioncapright"))
    MainActionBar.visible=true
    MainActionBar.hooks.OnShow(MainActionBar)
    C.run(.3,60)
    assert(driver:visibleRegionCount("actionbar")==0 and driver:visibleRegionCount("actioncapleft")>0)
    C.combat=false
    C.event("PLAYER_REGEN_ENABLED")
    C.run(.4,60)
end
C.setActionBar(3,false)
C.run(.5,60)
check("xp")
xp.visible=false
xp.hooks.OnHide(xp)
C.run(.3,60)
check("actionbar")
xp.visible=true
xp.hooks.OnShow(xp)
C.run(.3,60)
assert(not driver:isBound("actionbar"))
check("xp")
assert(#hooks==0,"a later XP binding hooked protected methods")
C.event("ADDON_ACTION_BLOCKED","OtherAddon","OtherFrame:Hide()")
C.event("ADDON_ACTION_BLOCKED","Skycoat","MainActionBar:SetPoint()")
C.event("ADDON_ACTION_BLOCKED","Skycoat")
C.event("ADDON_ACTION_FORBIDDEN","Skycoat","MainActionBar:ClearAllPoints()")
C.command("status")
local report=table.concat(C.messages,"\n")
assert(report:find("Restricted actions this session · 3",1,true)
    and report:find("MainActionBar:SetPoint()",1,true) and report:find("MainActionBar:ClearAllPoints()",1,true)
    and not report:find("OtherFrame",1,true),"report only Skycoat's first and last restricted action")
print("Protected action bars retain their own methods and hierarchy across combat transitions.")
