local callbacks={}
EventRegistry={RegisterCallback=function(_,name,listener) callbacks[name]=listener end}
local C,A,_,fixture=dofile("tests/fixtures/action_winter_fixture.lua")(6257,true,false)
local bar,buttons=fixture.bar,fixture.buttons
local slots=assert(A.readActionSlots,"missing native slot reader")
assert(slots(MultiBarBottomLeft,12)==nil,"a bar without button data differs from an empty row")
assert(slots(bar,12)==4095)

-- An empty socket shown by the grid still has a surface even with no icon.
for _,button in ipairs(buttons) do button.visible=false end
assert(slots(bar,12)==0)
buttons[1].visible,buttons[1].icon.visible=true,false
buttons[3].visible,buttons[12].visible=true,true
assert(slots(bar,12)==1+4+2048 and slots(bar,6)==1+4,"preserve holes and stop at the configured count")
buttons[3].container.visible=false
buttons[12].container.alpha=0
assert(slots(bar,12)==1,"respect the holder's visibility and inherited alpha")
buttons[12].container.alpha=nil
fixture.layout()

-- A single unavailable slot must leave both its neighbors at their native indices.
local secret={}
function issecretvalue(value) return rawequal(value,secret) end
local forbiddenReads=0
local button=buttons[6]
local function checkRestricted()
    assert(slots(bar,12)==4095-32,"an unreadable button must lose only its own bit")
end
button.forbidden=true
function button:IsVisible() forbiddenReads=forbiddenReads+1; return true end
checkRestricted()
assert(forbiddenReads==0,"queried visibility on a forbidden button")
button.forbidden=false
function button:IsVisible() return secret end
checkRestricted()
function button:IsVisible() error("restricted visibility") end
checkRestricted()
button.IsVisible=nil
function button:GetEffectiveAlpha() return secret end
checkRestricted()
button.GetEffectiveAlpha=nil
buttons[6]=nil
checkRestricted()
buttons[6]=button
function canaccesstable(value) return not rawequal(value,buttons) end
assert(slots(bar,12)==0,"a restricted list must not fall back to a full row")
canaccesstable=nil
assert(slots(bar,12)==4095)

C.command("effect immersive")
C.command("test night snow heavy")
C.run(1,60)
local driver=A.profileRenderer
local refresh=assert(driver.refreshActionSlots,"missing driver slot refresh")
local visible=button.IsVisible
local refreshes,reads=0,0
function driver:refreshActionSlots(...)
    refreshes=refreshes+1
    return refresh(self,...)
end
function button:IsVisible() reads=reads+1; return visible(self) end
local calls=C.observeProfiles(A)
local function stable()
    local before,samples=refreshes,reads
    C.run(1,60)
    assert(refreshes==before and reads==samples,"stable playback polled native buttons")
end
local function burst(event,send)
    local before,samples=refreshes,reads
    for i=1,12 do send(event,i) end
    assert(refreshes==before and reads==samples,event.." scanned before Blizzard finished updating the bar")
    C.advance(1/60)
    assert(refreshes==before+1,event.." must schedule one slot refresh for the batch")
    assert(reads==samples+1,event.." must read the prepared row only once")
end
stable()
burst("ACTIONBAR_SLOT_CHANGED",C.event)
burst("ACTIONBAR_PAGE_CHANGED",C.event)
burst("UPDATE_SHAPESHIFT_FORMS",C.event)
burst("mixed action bar events",function(_,i)
    C.event("ACTIONBAR_SLOT_CHANGED",i)
    C.event("ACTIONBAR_PAGE_CHANGED")
    C.event(i%2==1 and "ACTIONBAR_SHOWGRID" or "ACTIONBAR_HIDEGRID")
end)
stable()

-- Visibility changes remain independent of both weather clocks and layout lockdown.
-- Leave any timer pending so the events have to wake a sleeping driver themselves.
C_Timer={NewTimer=function() return {Cancel=function() end} end}
C.command("simulation 0")
C.command("speed 0")
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
burst("ACTIONBAR_SHOWGRID",C.event)
burst("ACTIONBAR_HIDEGRID",C.event)
for _,name in ipairs({"PlayerSpellsFrame.OpenFrame","PlayerSpellsFrame.CloseFrame",
    "ProfessionsBookFrame.Show","ProfessionsBookFrame.Hide"}) do
    burst(name,assert(callbacks[name],name))
end
C_Timer=nil
burst("ACTIONBAR_SLOT_CHANGED",C.event)
stable()

-- A restricted native list can become readable at combat end without
-- another slot event. Restore the faces even with both clocks paused.
local shown=driver:visibleRegionCount("actionbar")
function canaccesstable(value) return not (C.combat and rawequal(value,buttons)) end
C.event("ACTIONBAR_SLOT_CHANGED",0)
C.advance(1/60)
assert(driver:visibleRegionCount("actionbar")<shown,"restricted buttons retained weather")
local previous,samples=refreshes,reads
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.advance(1/60)
canaccesstable=nil
assert(refreshes==previous+1 and reads==samples+1,"combat end must recheck the native list once")
assert(driver:visibleRegionCount("actionbar")==shown,"combat end left readable buttons hidden")
stable()
assert(calls.resolutions==0,"slot changes must not invalidate prepared layouts")
calls.stop()
C.command("module actionbar off")
C.run(.5,60)
local before=refreshes
C.event("ACTIONBAR_SLOT_CHANGED",6)
C.advance(1/60)
assert(refreshes==before,"disabled action bars should ignore slot notifications")
print("Native action slot visibility and batched refreshes checked during playback and paused combat.")
