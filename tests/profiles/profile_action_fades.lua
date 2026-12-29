local bar,other,caps
local hooks=0
local function prepare()
    bar,other,caps=MultiBarBottomLeft,MultiBarBottomRight,MainActionBar.EndCaps
    for _,r in ipairs({bar,other,MainActionBar,caps,caps.LeftEndCap,caps.RightEndCap}) do
        function r:IsProtected() return true end
        function r:SetAlpha(value) self.alpha=value end
    end
    function hooksecurefunc(obj,name,hook)
        if obj.IsProtected and obj:IsProtected() then hooks=hooks+1 end
        local original=obj[name]
        obj[name]=function(...) original(...); hook(...) end
    end
end
local C,A=dofile("tests/fixtures/action_winter_fixture.lua")(7921,true,true,prepare)
local renderer=A.profileRenderer
C.command("test night snow heavy")
C.run(90,30)
local panels=C.actionPanels()
local left,cap=panels.actionbar2,panels.actioncapleft
local reads,rects=0,0
local alpha,rect=bar.GetAlpha,bar.GetRect
function bar:GetAlpha() reads=reads+1; return alpha(self) end
function bar:GetRect() rects=rects+1; return rect(self) end
C.run(2,60)
assert(reads>=9 and reads<=11,"stable HUD alpha should sample at 5 Hz")
UIParent.alpha=.8
MainActionBar:SetAlpha(.4)
bar:SetAlpha(.6)
C.run(.22,60)
assert(math.abs(cap:GetAlpha()-.4)<.001 and left:GetAlpha()==.6)
bar:SetAlpha(.2)
C.run(.08,60)
assert(left:GetAlpha()==.2,"an active fade should track faster than a stable one")
C.command("simulation 0")
C.command("speed 0")
bar:SetAlpha(0)
C.run(.25,60)
assert(left:GetAlpha()==0 and renderer:visibleRegionCount("actionbar2")==0)
bar:SetAlpha(1)
C.run(.25,60)
assert(left:GetAlpha()==1 and renderer:visibleRegionCount("actionbar2")>0)
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
bar:SetAlpha(0)
C.event("UPDATE_BONUS_ACTIONBAR")
assert(not renderer:isBound("actionbar2"))
bar:SetAlpha(.5)
C.run(.3,60)
assert(renderer:isBound("actionbar2"),"an event between fade samples suppressed recovery")
local inVehicle=true
C_ActionBar={HasVehicleActionBar=function() return inVehicle end}
C.event("UPDATE_VEHICLE_ACTIONBAR")
assert(not renderer:isBound("actionbar2") and not renderer:isBound("actioncapleft"))
inVehicle=false
C.event("UPDATE_VEHICLE_ACTIONBAR")
C.run(.25,60)
assert(renderer:isBound("actionbar2") and renderer:isBound("actioncapleft"))
assert(rects==0,"a fade or vehicle event measured a bar")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.5,60)
bar:SetAlpha(0)
other:SetAlpha(0)
MainActionBar:SetAlpha(0)
C.run(.5,60)
assert(A.runtime.paused,"all detached HUD surfaces are transparent")
-- An intervening layout refresh must keep a validated, transparent panel
-- prepared. No visibility script will fire when only its alpha returns.
C.layout("UI_SCALE_CHANGED")
C.run(.5,60)
bar:SetAlpha(1)
MainActionBar:SetAlpha(.6)
C.run(.5,60)
assert(renderer:isBound("actionbar2") and not A.runtime.paused)
assert(renderer:isBound("actioncapleft") and math.abs(cap:GetAlpha()-.6)<.001)
local secret={}
function issecretvalue(value) return rawequal(value,secret) end
bar:SetAlpha(secret)
C.run(.3,60)
assert(left:GetAlpha()==0 and not renderer:isBound("actionbar2"))
bar:SetAlpha(.75)
C.run(.3,60)
assert(left:GetAlpha()==.75 and renderer:isBound("actionbar2"))
C.command("module actionbar off")
C.run(.5,60)
reads=0
C.run(1,60)
assert(reads==0,"disabled action bars should not wake the alpha observer")
assert(hooks==0,"method hook on protected bar")
print("Protected bar fades, inherited alpha, paused recovery and vehicle visibility checked.")
