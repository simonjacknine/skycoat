local C=dofile("tests/client.lua")
local fixed,circle="UI-HUD-Minimap-Frame","UI-HUD-Minimap-Frame-Circle"
local pointer="UI-HUD-Minimap-Frame-Pointer"
local atlasInfo=C_Texture.GetAtlasInfo
C_Texture.GetAtlasInfo=function(name)
    if name:lower():find("minimap") then return {width=253,height=253} end
    return atlasInfo(name)
end
for _,region in ipairs({MinimapCluster.MinimapContainer,MinimapBackdrop,MinimapCompassTexture,MinimapCompassTextureUnderlay}) do
    region.w,region.h=253,253
end
local A=C.load()
local function visible(parent)
    for _,f in ipairs(C.frames) do
        if f.parent==parent and f:IsVisible() then
            for _,r in ipairs(f.textures) do if r.shown then return f end end
        end
    end
end
C.command("test night snow heavy")
C.run(2)
assert(not visible(MinimapBackdrop) and not A.runtime.edges.minimap.active and not A.runtime.surfaces.minimap.active)
local function profile(asset)
    return {width=253,height=253,layers={{class="snowfall",point="TOP",relativePoint="TOP",
        x=0,y=-25,width=24,height=7,phases={"Interface\\AddOns\\Skycoat\\Media\\"..asset..".tga"}}}}
end
SkycoatWeatherProfiles.RegisterProfile("minimap",fixed,profile("OverBank1"))
SkycoatWeatherProfiles.RegisterProfile("minimap",circle,profile("OverBank2"))
C.run(.3)
local map=assert(visible(MinimapBackdrop))
local tracker=assert(visible(ObjectiveTrackerFrame.Header))
local snow=map.textures[1]
assert(map.mouse==false and tracker.mouse==false and map.wheel==false and tracker.wheel==false)
assert(tracker:GetFrameLevel()==ObjectiveTrackerFrame.Header:GetFrameLevel()+1)
assert(map.anchor==MinimapCompassTexture and snow.path=="OverBank1" and tracker.anchor==ObjectiveTrackerFrame.Header.Background)
for _,r in ipairs(tracker.textures) do assert(#r.masks==2 and r.masks[1].owner==tracker and r.masks[2].owner==tracker) end
local count=#C.frames
C.playing=true; C.run(1)
assert(visible(ObjectiveTrackerFrame.Header),"a quest section animation must leave the main header alone")
C.playing=false; C.run(1); assert(visible(ObjectiveTrackerFrame.Header))
C.command("modul tracker aus"); assert(not visible(ObjectiveTrackerFrame.Header))
C.command("modul tracker an"); assert(visible(ObjectiveTrackerFrame.Header))
MinimapCompassTexture.atlas="OtherAddon-Square"
C.layout("EDIT_MODE_LAYOUTS_UPDATED")
assert(not visible(MinimapBackdrop) and not A.profileRenderer:isBound("minimap"))
MinimapCompassTexture.atlas=pointer; MinimapCompassTextureUnderlay.visible=true
C.layout("EDIT_MODE_LAYOUTS_UPDATED"); C.run(.2)
local function circleVisible()
    return visible(MinimapBackdrop)==map and map.anchor==MinimapCompassTextureUnderlay
        and snow.shown and snow.path=="OverBank2" and snow.x==0 and snow.y==-25 and snow.w==24 and snow.h==7
end
assert(circleVisible(),"the rotating compass must use its stationary underlay profile")
local button=C.native(Minimap,"Button",187,322,25,25); button.level=4
C.run(1); assert(circleVisible())
local cover=C.native(Minimap,"Button",250,250,230,240); cover.level=4
C.run(1); assert(circleVisible())
cover.visible=false; button.visible=false; C.run(1); assert(circleVisible())
C.combat=true; C.event("PLAYER_REGEN_DISABLED"); assert(circleVisible() and tracker:IsVisible())
C.combat=false; C.event("PLAYER_REGEN_ENABLED"); C.run(.3); assert(circleVisible() and tracker:IsVisible())
C.layout("UI_SCALE_CHANGED"); C.run(.2); assert(#C.frames==count and circleVisible())
C.command("aus"); assert(not snow.shown and not tracker:IsVisible())
C.command("an"); C.run(.2); assert(circleVisible() and tracker:IsVisible())
-- Drag the settings button onto the compass, then hide it through the same command as the checkbox.
local icon=assert(C.minimapButton)
C.command("symbol aus"); C.run(.7); assert(circleVisible())
C.command("symbol an")
function GetCursorPosition()
    local x,y=Minimap:GetCenter()
    return x+70,y+70
end
icon.scripts.OnDragStart(icon); icon.scripts.OnDragStop(icon)
C.run(.7); assert(circleVisible(),"dragging the button moved the prepared art")
C.command("symbol aus"); C.run(.7); assert(circleVisible(),"hiding the button moved the prepared art")
print("Prepared minimap and masked tracker rendering, click-through, buttons, module toggles, scaling and combat checked.")
