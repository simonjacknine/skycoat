-- The native Kharanos reading used to stop both horizontal bars at Grow8.
C_Map={
    GetBestMapForUnit=function() return 1426 end,
    GetMapInfo=function(id) return {mapID=id,mapType=3,name="Dun Morogh"} end,
}
function GetSubZoneText() return "Kharanos" end
local C,A=dofile("tests/fixtures/action_winter_fixture.lua")(6257)
local l,s=A.runtime.live,A.runtime.real
local function snow(power)
    C.weather={type=2,intensity=power}
    C.event("WEATHER_CHANGED")
end
snow(.8)
C.run(20)
assert(l.source=="native" and l.power==.8 and l.thermal==-12)
local depth,seed=s.snow,s.coverSeed
assert(depth>0 and depth<.8 and s.fall==.8)
C.command("simulation 0")
C.run(10)
assert(s.snow==depth and s.coverSeed==seed)
C.command("simulation 100")
C.run(45)
assert(s.snow>11/12 and s.coverSeed==seed and s.fall==.8 and s.wind==.48)
local panels=C.actionPanels()
for _,key in ipairs({"actionbar2","actionbar3"}) do
    local full
    for _,t in ipairs(panels[key].textures) do
        if t.shown and t.path:find("GridS02Full",1,true) then full=t end
    end
    assert(full,key.." did not reach its final snow silhouette")
    function full:SetTexture() error("steady snow was reassigned on "..key) end
end
C.run(110)
assert(s.snow==1 and s.melt==0 and s.thawFilm==0 and s.fall==.8)
snow(0)
C.run(10)
assert(l.power==0 and s.fall==0 and s.snow==1 and s.coverSeed==seed)
print("Kharanos at 80% reaches stable full snow on both bars and preserves native precipitation.")
