-- Require actual paint across the five shared surfaces, including after
-- removing a previous owner. Existing geometry tests sweep the size ranges.
local matrix=dofile("tests/helpers/weather_visibility.lua")
local C=dofile("tests/client.lua")
dofile("tests/fixtures/native_flight_fixture.lua")()
SkycoatDB={effectSetupComplete=true,effekt=3,seed=6257,seedRandom=false,player=true}
local A=C.load()
C.loadAddon("Skycoat_Palettes")
for _,spec in ipairs({
    {"rect_3slice_pixelborder",240,40,"icicle"},{"rect_3slice_rounded",240,40,"icicle"},
    {"grid_slot_square",40,40,"icefringe"},{"circle_ring_standard",128,128,"ice icefringe"},{"rail_vertical",40,276,"ice icicle"},
}) do
    local host=C.native(UIParent,"Frame",275,716,spec[2],spec[3])
    local remove=assert(SkycoatWeatherProfiles.RegisterIntegration("Shared",{
        apiVersion=1,kind="generic",resolveSurfaces=function()
            return {{id="player",preset=spec[1],getFrame=function() return host end}}
        end,
    }))
    matrix.check(C,A,{player="snow snowfall rain sand sandstorm wind fog "..spec[4]})
    assert(A.profileRenderer:boundLayout("player")==spec[1])
    local previous=A.profileRenderer:boundPlayback("player").frame
    remove()
    C.run(.5,20)
    assert(not previous:IsVisible() and not A.profileRenderer:isBound("player"),"leftover fog after removal")
end
