local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true)
local owners=dofile("tests/fixtures/minimap_controls_fixture.lua")(C)
local renderer=A.profileRenderer
C.command("test night snow heavy")
C.run(1,60)

local resolve=A.resolveWeatherProfile
local calls,seen={},{}
function A.resolveWeatherProfile(key,...)
    calls[#calls+1]=key
    seen[GetTime()]=(seen[GetTime()] or 0)+1
    return resolve(key,...)
end
local function refresh()
    calls,seen={},{}
    A.weatherProfileChanged("minimap")
    C.run(.3,60)
    assert(#calls==5 and calls[1]=="minimap" and calls[2]=="minimapHeader",table.concat(calls,", "))
    for _,count in pairs(seen) do assert(count<=3,"layout budget exceeded") end
end
refresh()
for key in pairs(owners) do assert(renderer:isBound(key)) end
MinimapCompassTexture.atlas="UI-HUD-Minimap-Frame-Pointer"
refresh()
assert(not renderer:isBound("minimap") and not renderer:isBound("minimapHeader"))
for key in pairs(owners) do assert(not renderer:isBound(key)) end
MinimapCompassTexture.atlas="UI-HUD-Minimap-Frame"
refresh()
MinimapZoneText.visible=false
assert(not A.resolveWeatherProfile("minimapCalendar"),"direct requests still validate the current header")
A.weatherProfileChanged("minimapHeader")
C.run(.3,60)
assert(renderer:isBound("minimap") and not renderer:isBound("minimapHeader"))
for key in pairs(owners) do assert(not renderer:isBound(key)) end
print("One resolution per minimap surface, with parent checks across driver frames.")
