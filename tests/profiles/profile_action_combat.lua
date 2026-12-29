local C,A,groups=dofile("tests/fixtures/action_winter_fixture.lua")(6257,true,false)
local driver=A.profileRenderer
C.verticalBars(true)
local combatOnly=MultiBar5
combatOnly.visibility="InCombat"
-- EditModeActionBarMixin:IsShownOverride returns isShownExternal, even
-- when the actual frame is hidden by the combat visibility rule.
combatOnly.isShownExternal=true
function combatOnly:IsShown() return self.isShownExternal end
combatOnly.isHorizontal,combatOnly.numRows,combatOnly.w,combatOnly.h=false,4,186,139
local key="actionbar6"
C.command("test night snow heavy")
C.command("temperature cold")
C.run(110,30)
local bar=MultiBarBottomLeft
function hooksecurefunc(obj,name,hook)
    local original=obj[name]
    obj[name]=function(...) original(...); hook(...) end
end
function bar:SetAlpha(value) self.alpha=value end
local panel=assert(C.actionPanels().actionbar2)
local function loops()
    local n=0
    for _,g in ipairs(groups) do if g.texture.owner==panel and g.playing and g.looping=="REPEAT" then n=n+1 end end
    return n
end
local before=loops()
assert(not driver:isBound(key) and not A.resolveWeatherProfile(key) and driver:visibleRegionCount(key)==0)
assert(before>0 and driver:visibleRegionCount("actionbar2")>0)
local sync=panel.SetScale
local writes=0
function panel:SetScale(scale) writes=writes+1; sync(self,scale) end
local reads=0
local rect=bar.GetRect
function bar:GetRect() reads=reads+1; return rect(self) end
A.weatherProfileChanged("actionbar2")
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
local hiddenRect=combatOnly.GetRect
combatOnly.GetRect=function() reads=reads+1; return hiddenRect(combatOnly) end
combatOnly:SetShown(true)
for i=1,10 do C.event("UPDATE_BONUS_ACTIONBAR"); C.event("UPDATE_SHAPESHIFT_FORM") end
C.run(1,60)
assert(driver:boundLayout(key)=="Blizzard-ActionBar-Vertical-4x3-P2" and driver:visibleRegionCount(key)>0,
    "combat-only bars need a prebound panel")
combatOnly:SetShown(false)
assert(not driver:isBound(key) and driver:visibleRegionCount(key)==0)
combatOnly.GetRect=hiddenRect
assert(loops()==before and driver:isBound("actionbar4") and driver:isBound("xp") and reads==0)
bar:SetShown(false)
assert(loops()==0 and driver:visibleRegionCount("actionbar2")==0 and not driver:isBound("actionbar2"))
bar:SetShown(true)
C.run(.25,60)
assert(loops()==before and reads==0 and driver:isBound("actionbar2"))
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.4,60)
assert(reads==1 and loops()==before,"one deferred check, no extra native animations")
assert(writes==0,"do not reset the scale of a panel that did not move")
bar:SetAlpha(.4)
assert(panel:GetAlpha()==.4,"a detached bar panel follows the visible host's alpha")
bar:SetAlpha(1)
assert(panel:GetAlpha()==1 and reads==1)
bar:SetShown(false)
C.run(.2,60)
assert(loops()==0 and driver:visibleRegionCount("actionbar2")==0)
