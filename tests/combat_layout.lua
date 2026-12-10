local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
TargetFrame.visible=false
C.unitTargetExists=false
local A=C.load()
C.command("test day snow moderate")
local tracker=A.runtime.edges.tracker
assert(tracker.active)
assert(not A.runtime.edges.target.active)
local inspect,scans=A.inspectUI,0
A.inspectUI=function(...)
    scans=scans+1
    assert(not C.combat,"must not inspect protected layout in combat")
    return inspect(...)
end

C.combat=true
local edge=A.runtime.edges.target
local function lockedLayout() error("layout access during lockdown") end
local function guard(obj,methods)
    local restore={}
    for _,name in ipairs(methods) do restore[name]=obj[name]; obj[name]=lockedLayout end
    return function() for name,old in pairs(restore) do obj[name]=old end end
end
local restoreArt=guard(TargetFrame.TargetFrameContainer.FrameTexture,{"GetCenter","GetRect","GetSize","GetEffectiveScale"})
local restoreOwner=guard(TargetFrame,{"GetRect","GetSize","GetChildren","GetRegions"})
local restoreEdge=guard(edge.frame,{"SetScale","SetAllPoints","ClearAllPoints"})
local create=CreateFrame
CreateFrame=lockedLayout
C.event("PLAYER_REGEN_DISABLED")
TargetFrame.visible=true
C.unitTargetExists=true
C.event("PLAYER_TARGET_CHANGED")
C.run(.5)
assert(A.runtime.edges.target.active and A.runtime.edges.target.frame:IsVisible(),
    "a first target acquired during combat must gain weather")
TargetFrame.visible=false
C.unitTargetExists=false
C.event("PLAYER_TARGET_CHANGED")
assert(not A.runtime.edges.target.frame:IsVisible())
local before=tracker.pass
C.run(1)
assert(tracker.active and tracker.frame:IsVisible() and tracker.pass>before and scans==0)
C.command("module tracker off")
assert(not tracker.frame:IsVisible())
C.command("module tracker on")
assert(tracker.frame:IsVisible() and scans==0)
C.command("icon off")
assert(C.minimapButton:IsShown(),"minimap button changes must wait for combat to end")
C.combat=false
CreateFrame=create
restoreArt(); restoreOwner(); restoreEdge()
C.event("PLAYER_REGEN_ENABLED")
assert(scans==0 and not C.minimapButton:IsShown())
C.advance(1/60)
assert(scans==#A.edgeKeys,"combat release must schedule a fresh check of every source")

local editing=true
EditModeManagerFrame={IsEditModeActive=function() return editing end}
scans=0
local opened=#C.settings.opened
C.command("options")
C.command("icon on")
C.event("EDIT_MODE_LAYOUTS_UPDATED")
assert(scans==0,"layout event must return before binding")
C.run(.4)
assert(scans==0 and #C.settings.opened==opened and not C.minimapButton:IsShown())
editing=false
C.advance(0)
assert(scans==#A.edgeKeys and tracker.active,"refresh each source once after Edit Mode releases the layout")
assert(#C.settings.opened==opened+1 and C.minimapButton:IsShown())
