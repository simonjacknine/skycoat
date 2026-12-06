local C=dofile("tests/client.lua")
local A=C.load()
C.command("demo"); C.run(1)
local function visible(parent)
    for _,f in ipairs(C.frames) do if f.parent==parent and f:IsVisible() and #f.textures>0 then return f end end
end
local map=assert(visible(MinimapBackdrop))
local tracker=assert(visible(ObjectiveTrackerFrame.Header))
assert(map.mouse==false and tracker.mouse==false and map.wheel==false)
assert(map:GetFrameLevel()==MinimapBackdrop:GetFrameLevel()+1 and tracker:GetFrameLevel()==ObjectiveTrackerFrame.Header:GetFrameLevel()+1)
assert(map.anchor==MinimapCompassTexture and tracker.anchor==ObjectiveTrackerFrame.Header.Background)
for _,f in ipairs({map,tracker}) do
    for _,r in ipairs(f.textures) do assert(#r.masks==2 and r.masks[1].owner==f and r.masks[2].owner==f) end
end
local count=#C.frames
C.playing=true; C.run(1)
assert(visible(ObjectiveTrackerFrame.Header),"a quest section animation must leave the main header alone")
C.playing=false; C.run(1); assert(visible(ObjectiveTrackerFrame.Header))
C.command("modul tracker aus"); assert(not visible(ObjectiveTrackerFrame.Header))
C.command("modul tracker an"); assert(visible(ObjectiveTrackerFrame.Header))
MinimapCompassTexture.atlas="OtherAddon-Square"; C.run(1); assert(not visible(MinimapBackdrop))
MinimapCompassTexture.atlas="UI-HUD-Minimap-Frame-Pointer"; MinimapCompassTextureUnderlay.visible=true
C.run(1); assert(visible(MinimapBackdrop).anchor==MinimapCompassTextureUnderlay)
local button=C.native(Minimap,"Button",187,322,25,25); button.level=4
C.run(1); assert(visible(MinimapBackdrop) and A.runtime.surfaces.minimap.openArcs<15)
local cover=C.native(Minimap,"Button",250,250,230,240); cover.level=4
C.run(1); assert(not visible(MinimapBackdrop))
cover.visible=false; button.visible=false; C.run(1); assert(visible(MinimapBackdrop))
C.combat=true; C.event("PLAYER_REGEN_DISABLED"); assert(map:IsVisible() and tracker:IsVisible())
C.combat=false; C.event("PLAYER_REGEN_ENABLED"); assert(map:IsVisible() and tracker:IsVisible())
C.layout("UI_SCALE_CHANGED"); C.run(.2); assert(#C.frames==count)
C.command("aus"); assert(not map:IsVisible() and not tracker:IsVisible())
C.command("an"); assert(map:IsVisible() and tracker:IsVisible())
-- The settings button is also an obstacle on the minimap. Drag it to the
-- first painted arc, then hide it through the same command as the checkbox.
local icon=assert(C.minimapButton)
local surface=A.runtime.surfaces.minimap
C.command("symbol aus"); C.run(.7)
local unobstructed=surface.openArcs
assert(unobstructed%2==1)
C.command("symbol an")
function GetCursorPosition()
    local x,y=Minimap:GetCenter()
    return x+70,y+70
end
icon.scripts.OnDragStart(icon); icon.scripts.OnDragStop(icon)
C.run(.7)
assert(surface.openArcs==unobstructed-1, "the button must reserve just its occupied arc")
C.command("symbol aus"); C.run(.7)
assert(surface.openArcs==unobstructed, "hiding the button must release that arc")
print("Native Flächen, Masken, Klickdurchlass, fremde Buttons, Modul-Aus, Skalierung und Kampf geprüft.")
