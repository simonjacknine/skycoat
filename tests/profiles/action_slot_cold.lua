local C,A,_,fixture=dofile("tests/fixtures/action_winter_fixture.lua")(6257,false,false)
C.command("effect immersive")
C.command("test night snow heavy")
C.command("temperature cold")
C.run(110,30)
C.command("simulation 0")
C.command("speed 0")
local panel=assert(C.actionPanels().actionbar)
local mask,face
for _,m in ipairs(panel.masks) do
    if m.path=="ActionSlots" then mask=m end
end
for _,t in ipairs(panel.textures) do
    if t.shown and t.path:find("Buttons/RowFull",1,true) then face=t end
end
assert(mask and face and #face.masks==0,"start with a fully occupied unmasked row")

-- Only the mask is cold. Hold the shared texture poll until after the next
-- native change so a previous request can finish late.
local timer,cold,reads=nil,true,0
C_Timer={After=function(_,fn)
    assert(not timer,"mask loads should share one timer")
    timer=fn
end}
function mask:IsObjectLoaded()
    reads=reads+1
    return not cold
end
local function poll()
    local fn=assert(timer,"no pending mask check")
    timer=nil
    fn()
    C.advance(1/60)
end
local function slot(visible)
    fixture.buttons[6].visible=visible
    C.event("ACTIONBAR_SLOT_CHANGED",6)
    C.advance(1/60)
end
local function pending()
    cold=true
    slot(false)
    assert(timer and not face.shown,"a cold mask exposed the complete row over a gap")
end
local function restored()
    assert(face.shown and #face.masks==0,"the complete row should appear immediately")
    local before=reads
    cold=false
    poll()
    assert(reads==before and not timer,"retired mask still in the texture queue")
    assert(face.shown and #face.masks==0,"a late callback changed the unmasked row")
end

pending()
poll()
assert(not face.shown,"a retry exposed the row while the mask was still cold")
cold=false
poll()
assert(not timer and face.shown and #face.masks==1 and face.masks[1]==mask,
    "publishing a loaded mask must restore partial weather with both clocks paused")
slot(true)
pending()
slot(true)
restored()

-- Reuse the same panel before the pending poll. A later load from the old
-- binding must never reapply its partial visibility to the new binding.
pending()
C.command("module actionbar off")
assert(not face.shown and #face.masks==0,"unbinding must detach the old mask")
fixture.buttons[6].visible=true
C.command("module actionbar on")
C.run(.5,60)
assert(A.profileRenderer:isBound("actionbar"))
restored()
print("Cold action slot masks publish while paused and retire on full visibility or rebind.")
