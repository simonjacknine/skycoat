local matrix=dofile("tests/helpers/weather_visibility.lua")
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)
dofile("tests/fixtures/tracker_fixture.lua")(C,8268353)
dofile("tests/fixtures/minimap_controls_fixture.lua")(C)
C.command("module tracker on")
C.layout("UI_SCALE_CHANGED")
local hud={player="full",target="full",tracker="full",minimap="full",minimapHeader="rim",
    minimapTracking="snow ice rain",minimapCalendar="snow ice rain",minimapAddons="snow ice rain"}
matrix.check(C,A,hud)
-- Live weather with a blocked target foot. Keep the upper gust through
-- hide/show and a scale change, then clear it when rain takes over.
local zone="Tanaris"
function GetZoneText() return zone end
C.weather={type=Enum.WeatherType.Sandstorm,intensity=1}
C.command("live")
C.event("ZONE_CHANGED_NEW_AREA")
TargetFrame.TargetFrameContent.TargetFrameContentContextual.Auras:SetSize(87,18)
C.run(20,20)
local function exposed()
    assert(matrix.visible(A,"target","sand") and matrix.visible(A,"target","sandstorm"))
end
exposed()
TargetFrame:SetShown(false)
C.event("PLAYER_TARGET_CHANGED")
C.run(.5,20)
assert(not matrix.visible(A,"target","sandstorm"))
UIParent.scale=.75
C.layout("UI_SCALE_CHANGED")
TargetFrame:SetShown(true)
C.event("PLAYER_TARGET_CHANGED")
C.run(.5,20)
exposed()
zone="Elwynn Forest"
C.weather={type=Enum.WeatherType.Rain,intensity=1}
C.event("ZONE_CHANGED_NEW_AREA")
C.run(15,20)
assert(matrix.visible(A,"target","rain") and not matrix.visible(A,"target","sandstorm"))

C,A=dofile("tests/fixtures/primary_chat_fixture.lua")(6257)
matrix.check(C,A,{chat="full"})
